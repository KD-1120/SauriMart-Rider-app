import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/rider_feedback.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({
    'rider_access': 'access',
    'rider_refresh': 'refresh',
  }));

  test('a maintenance refusal is recognised and announced to the home screen', () async {
    final client = MockClient((request) async => http.Response(
      jsonEncode({'statusCode': 503, 'code': 'MAINTENANCE', 'message': 'Upgrading payments', 'ends_at': '2026-12-06T12:00:00Z'}),
      503,
    ));
    final session = RiderSession(client: client);
    await session.restore();
    var signals = 0;
    final subscription = RiderSession.maintenanceSignals.stream.listen((_) => signals++);
    addTearDown(subscription.cancel);

    final error = await session.post('/rider/deliveries/d1/accept', {}).then<Object?>((_) => null, onError: (Object e) => e);
    await Future<void>.delayed(Duration.zero);

    expect(error, isA<RiderApiException>());
    expect((error as RiderApiException).isMaintenance, isTrue);
    expect(signals, 1);
    expect(riderErrorMessage(error), contains('under maintenance'));
  });

  test('other server errors are not treated as maintenance', () async {
    final client = MockClient((request) async => http.Response(jsonEncode({'message': 'down'}), 503));
    final session = RiderSession(client: client);
    await session.restore();
    var signals = 0;
    final subscription = RiderSession.maintenanceSignals.stream.listen((_) => signals++);
    addTearDown(subscription.cancel);

    final error = await session.get('/rider/me').then<Object?>((_) => null, onError: (Object e) => e);
    await Future<void>.delayed(Duration.zero);
    expect((error as RiderApiException).isMaintenance, isFalse);
    expect(signals, 0);
  });
}
