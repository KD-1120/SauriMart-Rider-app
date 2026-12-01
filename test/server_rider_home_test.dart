import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/features/deliveries/rider_deliveries.dart';

void main() {
  test(
    'maps live rider, wallet and delivery responses without sample data',
    () {
      final data = RiderHomeData.fromResponses([
        {
          'name': 'Ama Rider',
          'email': 'ama@example.com',
          'phone': '+233123456789',
          'country': 'GH',
          'kyc_status': 'APPROVED',
          'completed_deliveries': 4,
          'payout_method_type': 'MOBILE_MONEY',
          'payout_method_verified': true,
        },
        {
          'currency': 'NGN',
          'available': 23.45,
          'min_withdrawal': 10,
          'transactions': [
            {
              'type': 'DEBIT',
              'amount': 2.5,
              'description': 'Withdrawal',
              'created_at': '2026-01-01T12:00:00Z',
            },
          ],
        },
        {
          'earnings': [1, 2, 3, 4, 5, 6, 7],
        },
        {
          'data': [
            {
              'id': 'offer-1',
              'pickup_address': 'Pickup',
              'delivery_address': 'Dropoff',
              'pickup_latitude': 5.603,
              'pickup_longitude': -0.187,
              'delivery_latitude': 5.605,
              'delivery_longitude': -0.185,
            },
          ],
        },
        {
          'data': [
            {
              'id': 'delivery-1',
              'batch_id': 'batch-1',
              'order_number': 'A1',
              'status': 'DELIVERED',
              'pickup_address': 'Pickup',
              'delivery_address': 'Dropoff',
            },
          ],
        },
        {
          'data': [
            {
              'rating': 5,
              'comment': 'Great',
              'created_at': '2026-01-01T12:00:00Z',
            },
          ],
        },
      ]);
      expect(data.name, 'Ama Rider');
      expect(data.earnings.balancePesewas, 2345);
      expect(data.earnings.currency, 'NGN');
      expect(data.earnings.hasPayoutMethod, isTrue);
      expect(data.earnings.totalPesewas, 2800);
      expect(data.log.single.amountPesewas, -250);
      expect(data.requests.single.id, 'offer-1');
      expect(data.requests.single.pickupLatitude, 5.603);
      expect(data.requests.single.dropoffLongitude, -0.185);
      expect(data.requests.single.amount, '—');
      expect(data.deliveries.single.status, DeliveryStatus.completed);
      expect(data.deliveries.single.batchId, 'batch-1');
      expect(data.reviews.single.rating, 5);
      expect(data.identityVerified, isTrue);
    },
  );

  test('rejects a wallet response without a currency', () {
    expect(
      () => RiderHomeData.fromResponses([{}, {}, {}, {}, {}, {}]),
      throwsFormatException,
    );
  });
}
