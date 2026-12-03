import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_flow_gateway.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_job.dart';
import 'package:saurimart_rider/services/rider_services.dart';

String token(String rider) => 'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': rider}))).replaceAll('=', '')}.signature';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('recovery is scoped to the rider and removed on logout', () async {
    FlutterSecureStorage.setMockInitialValues({
      'rider_session': jsonEncode({'access': token('one'), 'refresh': 'refresh'}),
    });
    final first = RiderSession();
    expect(await first.restore(), isTrue);
    await first.saveDeliveryRecovery({'stops': [{'id': 'delivery'}]});
    expect(await first.readDeliveryRecovery(), isNotNull);
    const storage = FlutterSecureStorage();
    await storage.write(key: 'rider_session', value: jsonEncode({'access': token('two'), 'refresh': 'refresh'}));
    final second = RiderSession();
    expect(await second.restore(), isTrue);
    expect(await second.readDeliveryRecovery(), isNull);
    await first.clear();
    expect(await storage.read(key: 'rider_delivery_recovery'), isNull);
  });

  test('recovery preserves confirmed stages and excludes handover codes', () async {
    FlutterSecureStorage.setMockInitialValues({
      'rider_session': jsonEncode({'access': token('one'), 'refresh': 'refresh'}),
    });
    final session = RiderSession();
    await session.restore();
    final stop = DeliveryStop.fromJson({
      'id': 'delivery', 'status': 'IN_TRANSIT', 'pickup_address': 'Shop',
      'delivery_address': 'Home', 'arrived_dropoff_at': '2026-01-01T12:00:00Z',
      'pin': '1234',
    });
    await session.saveDeliveryRecovery({
      'confirmed_at': '2026-01-01T12:01:00Z', 'stops': [stop.toRecoveryJson()],
    });
    final cached = await ServerDeliveryFlowGateway(session).recovery();
    expect(cached?.job.current?.stage, DeliveryStage.atDropoff);
    expect(jsonEncode(await session.readDeliveryRecovery()), isNot(contains('1234')));
    await const FlutterSecureStorage().write(key: 'rider_delivery_recovery', value: '{broken');
    expect(await session.readDeliveryRecovery(), isNull);
  });

  test('support contact is scoped to the rider and invalid addresses are unavailable', () async {
    FlutterSecureStorage.setMockInitialValues({
      'rider_session': jsonEncode({'access': token('one'), 'refresh': 'refresh'}),
    });
    final session = RiderSession();
    await session.restore();
    await session.saveSupportEmail('team@example.com');
    expect(await session.readSupportEmail(), 'team@example.com');
    await session.saveSupportEmail('invalid\naddress@example.com');
    expect(await session.readSupportEmail(), isNull);
    await session.saveSupportEmail('');
    expect(await session.readSupportEmail(), isNull);
    await session.clear();
    expect(await const FlutterSecureStorage().read(key: 'rider_support_email'), isNull);
  });
}
