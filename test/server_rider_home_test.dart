import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/features/deliveries/rider_deliveries.dart';

void main() {
  test('uses server dates and period delivery counts, never the lifetime total', () {
    final data = RiderHomeData.fromResponses([
      {'country': 'GH', 'completed_deliveries': 999},
      {'currency': 'GHS', 'balance': 0, 'min_withdrawal': 100, 'transactions': []},
      {'earnings': [12.5, 0], 'days': [
        {'date': '2026-12-09', 'earnings': 12.5, 'deliveries': 2},
        {'date': '2026-12-10', 'earnings': 0, 'deliveries': 1},
      ]},
      {'data': []}, {'data': []}, {'data': []},
    ]);
    expect(data.earnings.deliveries, 3);
    expect(data.earnings.daily.first.day, 'Wed');
    expect(data.earnings.daily.first.amountPesewas, 1250);
  });

  test('matches credited delivery earnings by delivery id', () {
    final data = RiderHomeData.fromResponses([
      {'country': 'GH'},
      {
        'currency': 'GHS',
        'balance': 0,
        'min_withdrawal': 100,
        'transactions': [
          {
            'id': 'tx-1',
            'type': 'CREDIT',
            'reason': 'DELIVERY_EARNINGS',
            'delivery_id': 'delivery-1',
            'amount': 16.69,
            'created_at': '2026-01-01T12:00:00Z',
          },
          {
            'id': 'tx-2',
            'type': 'CREDIT',
            'reason': 'DELIVERY_EARNINGS',
            'delivery_id': 'other',
            'amount': 20,
            'created_at': '2026-01-01T12:00:00Z',
          },
        ],
      },
      {
        'earnings': [0, 0, 0, 0, 0, 0, 0],
      },
      {'data': []},
      {
        'data': [
          {
            'id': 'delivery-1',
            'status': 'DELIVERED',
            'order_items': [
              {'name': 'Rice', 'quantity': 2},
              {'name': 'Water', 'quantity': 1},
            ],
          },
        ],
      },
      {'data': []},
    ]);
    expect(data.deliveries.single.details!.earnings, 'GH₵16.69');
    expect(data.deliveries.single.details!.totalEarned, 'GH₵16.69');
    expect(data.deliveries.single.details!.itemCount, 3);
    expect(data.deliveries.single.details!.items, ['2 × Rice', '1 × Water']);
  });
  test('uses the balance when available is absent', () {
    final data = RiderHomeData.fromResponses([
      {'country': 'GH'},
      {
        'currency': 'GHS',
        'balance': '31.15',
        'min_withdrawal': 100,
        'transactions': [],
      },
      {
        'earnings': [0, 0, 0, 0, 0, 0, 0],
      },
      {'data': []},
      {'data': []},
      {'data': []},
    ]);
    expect(data.earnings.balancePesewas, 3115);
  });
  test('does not replace an invalid available balance with balance', () {
    expect(
      () => RiderHomeData.fromResponses([
        {'country': 'GH'},
        {
          'currency': 'GHS',
          'available': null,
          'balance': 31,
          'min_withdrawal': 100,
          'transactions': [],
        },
        {
          'earnings': [0, 0, 0, 0, 0, 0, 0],
        },
        {'data': []},
        {'data': []},
        {'data': []},
      ]),
      throwsFormatException,
    );
  });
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
          'id_type': 'NATIONAL_ID',
          'id_number': 'GHA-123456789-1',
          'id_image_url': 'https://example.test/document',
          'profile_photo_url': 'https://example.test/selfie',
          'kyc_submitted_at': '2026-08-10T12:00:00Z',
          'kyc_reviewed_at': '2026-08-11T12:00:00Z',
          'vehicle_type': 'MOTORCYCLE',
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
      expect(data.profilePhotoUrl, 'https://example.test/selfie');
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
      expect(data.vehicleAdded, isTrue);
      expect(data.verifiedIdentityDetails?.idNumber, 'GHA-123456789-1');
      expect(
        data.verifiedIdentityDetails?.verifiedAt,
        DateTime.utc(2026, 8, 11, 12),
      );
    },
  );

  test('rejects a wallet response without a currency', () {
    expect(
      () => RiderHomeData.fromResponses([{}, {}, {}, {}, {}, {}]),
      throwsFormatException,
    );
  });
}
