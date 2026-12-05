import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/services/rider_services.dart';

import '../integration_test/support/stub_delivery_server.dart';

/// Session flow over real loopback HTTP against the stub delivery-service:
/// sign-in, authorised requests, refresh on expiry, and restore after restart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The test binding fakes every HttpClient; this suite needs real sockets.
  HttpOverrides.global = null;
  late StubDeliveryServer server;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    server = await StubDeliveryServer.start();
  });
  tearDown(() => server.close());

  test('signs in, sends the bearer token, refreshes once on 401 and restores', () async {
    final client = RedirectingClient(server.uri);
    final session = RiderSession(client: client);

    final challenge = await session.loginChallenge('ama@example.com', 'secret-pass');
    expect(challenge.authenticator, isFalse);
    await expectLater(session.verify(challenge.token, '000000'), throwsA(isA<RiderApiException>()));
    await session.verify(challenge.token, '123456');
    expect(session.signedIn, isTrue);
    expect(session.riderId, 'rider-smoke');

    final me = await session.get('/rider/me') as Map;
    expect(me['name'], 'Ama Mensah');
    expect(server.requests.last.auth, 'Bearer ${server.currentAccess}');

    server.expireNextAccess = true;
    final wallet = await session.get('/rider/wallet') as Map;
    expect(wallet['currency'], 'GHS');
    final paths = server.requests.map((r) => r.path).toList();
    expect(paths.sublist(paths.length - 3), ['/rider/wallet', '/rider/auth/refresh', '/rider/wallet']);

    final restarted = RiderSession(client: client);
    expect(await restarted.restore(), isTrue);
    expect(((await restarted.get('/rider/me')) as Map)['id'], 'rider-smoke');

    await expectLater(session.get('/rider/unknown'), throwsA(isA<RiderApiException>().having((e) => e.statusCode, 'status', 404)));
    client.close();
  });
}
