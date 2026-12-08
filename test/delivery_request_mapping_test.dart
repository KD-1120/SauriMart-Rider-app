import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_offer.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';

void main() {
  final row = <String, dynamic>{
    'id': 'del-1',
    'merchant_name': 'Kass Kitchen',
    'pickup_address': 'Kass Towers, Airport West',
    'delivery_address': 'Mirage Residence',
    'pickup_latitude': 5.6107,
    'pickup_longitude': -0.1775,
    'delivery_latitude': 5.6124,
    'delivery_longitude': -0.1769,
    'pickup_distance_m': 523,
    'trip_distance_m': 2400,
    'trip_duration_s': 540,
    'rider_earning': 10.01,
    'quoted_currency': 'GHS',
  };

  test('a request carries the store, distances, time and pay the service sent', () {
    final request = deliveryRequestFromRow(row, 'GHS');
    expect(request.merchant, 'Kass Kitchen');
    expect(request.pickupDistance, '523 m');
    expect(request.distance, '2.4 km');
    expect(request.dropoffDistance, '2.4 km');
    expect(request.duration, '9 min');
    expect(request.amount, '10.01');
  });

  test('an unrouted trip falls back to an approximate straight-line distance', () {
    final request = deliveryRequestFromRow({...row}..remove('trip_distance_m')..remove('trip_duration_s'), 'GHS');
    expect(request.distance, startsWith('~'));
    expect(request.duration, isEmpty);
  });

  test('nothing says "Unavailable" when the service sent no details', () {
    final request = deliveryRequestFromRow({'id': 'x', 'pickup_address': 'A', 'delivery_address': 'B'}, 'GHS');
    for (final value in [request.pickupDistance, request.dropoffDistance, request.duration, request.distance]) {
      expect(value, isNot('Unavailable'));
    }
    expect(request.amount, '—');
  });

  testWidgets('the bid-won screen shows the real locations and distances', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: RiderDeliveryOffer(
        request: deliveryRequestFromRow(row, 'GHS'),
        initialMatch: const MatchUpdate(status: MatchStatus.assigned),
      ),
    ));
    await tester.pump();
    expect(find.text('Delivery assigned to you'), findsOneWidget);
    expect(find.textContaining('Kass Towers, Airport West'), findsOneWidget);
    expect(find.textContaining('523 m'), findsOneWidget);
    expect(find.textContaining('Mirage Residence'), findsOneWidget);
    expect(find.textContaining('Unavailable'), findsNothing);
  });
}
