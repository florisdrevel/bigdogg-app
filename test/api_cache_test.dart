import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bigdogg_app/services/api_cache.dart';

String _jwt({int expiresInSec = 3600}) {
  String b64(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresInSec;
  return '${b64({'alg': 'HS256'})}.${b64({'exp': exp})}.sig';
}

void main() {
  setUp(() {
    OfflineState.instance.setOffline(false);
  });

  test('a successful fetch is stored and returned', () async {
    SharedPreferences.setMockInitialValues({'access_token': _jwt()});
    final result = await ApiCache.read(
      key: 'clients_list',
      fetcher: () async => {'success': true, 'data': [1, 2]},
    );
    expect(result['success'], true);
    expect(result['from_cache'], isNull);
    expect(OfflineState.instance.offline, false);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('cache:clients_list')!)['data'], [1, 2]);
    expect(prefs.getInt('cache:clients_list:ts'), isNotNull);
  });

  test('a cache write failure keeps the fresh result and stays online',
      () async {
    SharedPreferences.setMockInitialValues({
      'access_token': _jwt(),
      'cache:clients_list': jsonEncode({'success': true, 'data': ['old']}),
    });
    final fresh = {
      'success': true,
      'data': ['new'],
      'unencodable': Object(),
    };
    final result = await ApiCache.read(
      key: 'clients_list',
      fetcher: () async => fresh,
    );
    expect(identical(result, fresh), true);
    expect(result['from_cache'], isNull);
    expect(OfflineState.instance.offline, false);
  });

  test('a failed fetch still serves the cached copy and goes offline',
      () async {
    SharedPreferences.setMockInitialValues({
      'access_token': _jwt(),
      'cache:clients_list': jsonEncode({'success': true, 'data': ['old']}),
    });
    final result = await ApiCache.read(
      key: 'clients_list',
      fetcher: () async => throw Exception('network'),
    );
    expect(result['from_cache'], true);
    expect(result['data'], ['old']);
    expect(OfflineState.instance.offline, true);
  });
}
