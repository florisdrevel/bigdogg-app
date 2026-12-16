import 'package:flutter_test/flutter_test.dart';
import 'package:bigdogg_app/services/push_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('callers wait for Firebase init and then no-op when it failed',
      () async {
    final init = PushService.initFirebase();
    expect(identical(PushService.initFirebase(), init), true);
    await PushService.registerWithBackend()
        .timeout(const Duration(seconds: 5));
    await PushService.listen().timeout(const Duration(seconds: 5));
    await PushService.unregisterFromBackend()
        .timeout(const Duration(seconds: 5));
    await init;
  });
}
