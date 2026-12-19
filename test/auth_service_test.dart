import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bigdogg_app/services/auth_service.dart';
import 'package:bigdogg_app/services/offline_queue.dart';
import 'package:bigdogg_app/services/pdf_opener.dart';
import 'package:bigdogg_app/services/web_io_types.dart';

String _jwt({int expiresInSec = 3600}) {
  String b64(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresInSec;
  return '${b64({'alg': 'HS256'})}.${b64({'exp': exp})}.sig';
}

http.Response _loginResponse(String userId) => http.Response(
      jsonEncode({
        'access_token': _jwt(),
        'refresh_token': 'r-$userId',
        'user': {'id': userId, 'full_name': 'Test', 'email': '$userId@x.nl'},
      }),
      200,
    );

void main() {
  late List<http.Request> requests;

  Future<T> withMock<T>(
    Future<T> Function() body,
    http.Response Function(http.Request) handler,
  ) {
    return http.runWithClient(
      body,
      () => MockClient((req) async {
        requests.add(req);
        return handler(req);
      }),
    );
  }

  setUp(() {
    requests = [];
  });

  group('login', () {
    test('clears the previous account\'s caches and offline queue', () async {
      SharedPreferences.setMockInitialValues({
        'user_id': 'user-a',
        'access_token': 'old',
        'cache:invoices_list': '{"data":[1]}',
        'theme': 'dark',
      });
      await OfflineQueue.enqueue(
        method: 'POST',
        url: 'https://example.com/api/v1/expenses/',
        label: 'Kosten',
        headers: const {},
        body: const {'amount': 1},
      );

      final result = await withMock(
        () => AuthService.login('b@x.nl', 'pw'),
        (_) => _loginResponse('user-b'),
      );

      expect(result['success'], true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_id'), 'user-b');
      expect(prefs.getString('cache:invoices_list'), isNull);
      expect(await OfflineQueue.count(), 0);
      expect(prefs.getString('theme'), 'dark');
    });

    test('keeps caches when the same account logs in again', () async {
      SharedPreferences.setMockInitialValues({
        'user_id': 'user-a',
        'cache:invoices_list': '{"data":[1]}',
      });
      await OfflineQueue.enqueue(
        method: 'POST',
        url: 'https://example.com/api/v1/expenses/',
        label: 'Kosten',
        headers: const {},
        body: const {'amount': 1},
      );

      await withMock(
        () => AuthService.login('a@x.nl', 'pw'),
        (_) => _loginResponse('user-a'),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cache:invoices_list'), isNotNull);
      expect(await OfflineQueue.count(), 1);
    });
  });

  group('changePassword', () {
    test('sends the current and the new password', () async {
      SharedPreferences.setMockInitialValues({'access_token': _jwt()});
      final result = await withMock(
        () => AuthService.changePassword('Old12345', 'New12345'),
        (_) => http.Response('{"message":"ok"}', 200),
      );
      expect(result['success'], true);
      final req = requests.single;
      expect(req.url.path, '/api/v1/auth/change-password');
      expect(jsonDecode(req.body), {
        'current_password': 'Old12345',
        'new_password': 'New12345',
      });
    });

    test('maps a wrong current password to a readable message', () async {
      SharedPreferences.setMockInitialValues({'access_token': _jwt()});
      final nl = await withMock(
        () => AuthService.changePassword('bad', 'New12345'),
        (_) => http.Response(
            '{"detail":"Current password is incorrect"}', 401),
      );
      expect(nl['message'], 'Huidig wachtwoord is onjuist');
      final en = await withMock(
        () => AuthService.changePassword('bad', 'New12345', isNl: false),
        (_) => http.Response(
            '{"detail":"Current password is incorrect"}', 401),
      );
      expect(en['message'], 'Current password is incorrect');
    });

    test('never returns a non-string validation detail', () async {
      SharedPreferences.setMockInitialValues({'access_token': _jwt()});
      final result = await withMock(
        () => AuthService.changePassword('x', 'New12345'),
        (_) => http.Response(
            '{"detail":[{"loc":["body","current_password"],"msg":"Field required"}]}',
            422),
      );
      expect(result['success'], false);
      expect(result['message'], isA<String>());
      expect(result['message'], 'Wachtwoord wijzigen mislukt');
    });
  });

  group('deleteAccount', () {
    test('sends the current password in a DELETE body and logs out',
        () async {
      SharedPreferences.setMockInitialValues({
        'access_token': _jwt(),
        'user_id': 'user-a',
        'cache:invoices_list': '{}',
        'language': 'nl',
      });
      final result = await withMock(
        () => AuthService.deleteAccount('Secret123'),
        (_) => http.Response('{"message":"deleted"}', 200),
      );
      expect(result['success'], true);
      final del = requests.firstWhere((r) => r.method == 'DELETE');
      expect(del.url.path, '/api/v1/auth/delete-account');
      expect(jsonDecode(del.body), {'current_password': 'Secret123'});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('access_token'), isNull);
      expect(prefs.getString('cache:invoices_list'), isNull);
      expect(prefs.getString('language'), 'nl');
    });

    test('keeps the session when the password is wrong', () async {
      SharedPreferences.setMockInitialValues({'access_token': _jwt()});
      final result = await withMock(
        () => AuthService.deleteAccount('bad'),
        (_) => http.Response(
            '{"detail":"Current password is incorrect"}', 401),
      );
      expect(result['success'], false);
      expect(result['message'], 'Huidig wachtwoord is onjuist');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('access_token'), isNotNull);
    });
  });

  group('logout', () {
    test('revokes the server session best-effort, clears local state even offline, keeps device prefs', () async {
      final token = _jwt();
      SharedPreferences.setMockInitialValues({
        'access_token': token,
        'user_id': 'user-a',
        'cache:invoices_list': '{}',
        'theme': 'dark',
      });
      await withMock(
        () => AuthService.logout(),
        (_) => throw http.ClientException('offline'),
      );
      final revokes =
          requests.where((r) => r.url.path == '/api/v1/auth/logout').toList();
      expect(revokes, hasLength(1));
      expect(revokes.single.headers['Authorization'], 'Bearer $token');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('access_token'), isNull);
      expect(prefs.getString('user_id'), isNull);
      expect(prefs.getString('cache:invoices_list'), isNull);
      expect(prefs.getString('theme'), 'dark');
    });
  });

  group('download URLs', () {
    test('withQueryParam appends to existing params', () {
      expect(
        withQueryParam(
            'https://api.x/api/v1/reports/annual/pdf?year=2025&lang=nl',
            'dt',
            'abc.def'),
        'https://api.x/api/v1/reports/annual/pdf?year=2025&lang=nl&dt=abc.def',
      );
      expect(withQueryParam('https://api.x/api/v1/pdf/1', 'dt', 't'),
          'https://api.x/api/v1/pdf/1?dt=t');
    });

    test('removeUrlQueryParam strips the token from a hash route', () {
      expect(
        removeUrlQueryParam(
            'https://www.bigdogg.nl/#/admin/churn?token=s3cret&since=2026-01-01',
            'token'),
        'https://www.bigdogg.nl/#/admin/churn?since=2026-01-01',
      );
      expect(
        removeUrlQueryParam(
            'https://www.bigdogg.nl/#/admin/churn?token=s3cret', 'token'),
        'https://www.bigdogg.nl/#/admin/churn',
      );
      expect(
        removeUrlQueryParam('https://x.nl/a?token=1&b=2#/c', 'token'),
        'https://x.nl/a?b=2#/c',
      );
      const untouched = 'https://www.bigdogg.nl/#/admin/churn?since=2026';
      expect(removeUrlQueryParam(untouched, 'token'), untouched);
    });
  });
}
