import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/services/rider_services.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({
    'rider_access': 'access',
    'rider_refresh': 'refresh',
  }));
  tearDown(() => RiderSession.appVersion = null);

  test('requests carry the app version and device language for acceptance evidence', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    late http.BaseRequest seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('{}', 200);
    });
    RiderSession.appVersion = '1.4.0+12';
    final session = RiderSession(client: client);
    await session.restore();

    await session.post('/rider/policies/p1/accept', {});

    expect(seen.headers['X-App-Version'], '1.4.0+12');
    expect(seen.headers['Accept-Language'], isNotEmpty);
    expect(seen.headers['Accept-Language'], RiderSession.deviceLanguageTag());
  });

  test('no version header is sent before the version is known', () async {
    late http.BaseRequest seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('{}', 200);
    });
    final session = RiderSession(client: client);
    await session.restore();

    await session.get('/rider/policies');

    expect(seen.headers.containsKey('X-App-Version'), isFalse);
  });
}
