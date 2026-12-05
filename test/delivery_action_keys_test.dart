import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_flow_gateway.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_job.dart';
import 'package:saurimart_rider/services/rider_services.dart';

/// Records the Idempotency-Key of every lifecycle request and fails the
/// first [failures] of them with [error].
class _KeySession extends RiderSession {
  _KeySession({this.failures = 0, Object? error})
    : error = error ?? TimeoutException('slow network');
  int failures;
  final Object error;
  final calls = <(String, String?)>[];

  @override
  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    calls.add((path, headers?['Idempotency-Key']));
    if (failures > 0) {
      failures--;
      throw error;
    }
    return {'ok': true};
  }
}

final _stop = DeliveryStop.fromJson({
  'id': 'delivery-1', 'status': 'IN_TRANSIT', 'pickup_address': 'Shop',
  'delivery_address': 'Home',
});

ServerDeliveryFlowGateway _gateway(RiderSession session) =>
    ServerDeliveryFlowGateway(session, fix: () async => const RiderFix(5.6, -0.18));

void main() {
  setUp(ServerDeliveryFlowGateway.resetPendingKeys);

  test('a retry after a timeout reuses the same key', () async {
    final session = _KeySession(failures: 1);
    final gateway = _gateway(session);
    await expectLater(gateway.complete(_stop, '1234'), throwsA(isA<TimeoutException>()));
    await gateway.complete(_stop, '1234');
    expect(session.calls, hasLength(2));
    expect(session.calls[0].$2, isNotNull);
    expect(session.calls[1].$2, session.calls[0].$2);
  });

  test('a retry after a 5xx reuses the key; a new action after success gets a new one', () async {
    final session = _KeySession(failures: 1, error: RiderApiException('down', statusCode: 503));
    final gateway = _gateway(session);
    await expectLater(gateway.recordContact(_stop, 'call'), throwsA(anything));
    await gateway.recordContact(_stop, 'call');
    await gateway.recordContact(_stop, 'call');
    expect(session.calls[1].$2, session.calls[0].$2);
    expect(session.calls[2].$2, isNot(session.calls[1].$2));
  });

  test('a definite refusal (wrong code) releases the key', () async {
    final session = _KeySession(
      failures: 1,
      error: RiderApiException('bad code', statusCode: 400, code: 'INVALID_PIN'),
    );
    final gateway = _gateway(session);
    await expectLater(gateway.complete(_stop, '0000'), throwsA(anything));
    await gateway.complete(_stop, '1234');
    expect(session.calls[1].$2, isNot(session.calls[0].$2));
  });

  test('different actions and failure reasons use separate keys', () async {
    final session = _KeySession(failures: 2);
    final gateway = _gateway(session);
    await expectLater(gateway.fail(_stop, 'No answer', 'CUSTOMER_UNREACHABLE'), throwsA(anything));
    await expectLater(gateway.fail(_stop, 'Broke down', 'VEHICLE_BREAKDOWN'), throwsA(anything));
    await gateway.arrivedAtDropoff(_stop);
    final keys = session.calls.map((c) => c.$2).toSet();
    expect(keys, hasLength(3));
  });
}
