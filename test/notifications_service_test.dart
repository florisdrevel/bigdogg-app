import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bigdogg_app/services/notifications_service.dart';

String _jwt({int expiresInSec = 3600}) {
  String b64(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresInSec;
  return '${b64({'alg': 'HS256'})}.${b64({'exp': exp})}.sig';
}

Future<int?> _unreadWith(Future<http.Response> Function(http.Request) h) =>
    http.runWithClient(NotificationsService.unreadCount, () => MockClient(h));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'access_token': _jwt()});
  });

  test('returns the count on success', () async {
    final n = await _unreadWith(
        (_) async => http.Response(jsonEncode({'count': 3}), 200));
    expect(n, 3);
  });

  test('returns null on a server error instead of 0', () async {
    final n = await _unreadWith((_) async => http.Response('boom', 500));
    expect(n, isNull);
  });

  test('returns null when the request fails', () async {
    final n = await _unreadWith((_) async => throw Exception('offline'));
    expect(n, isNull);
  });
}
