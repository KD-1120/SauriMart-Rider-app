import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_offer.dart';
import 'package:saurimart_rider/features/home/rider_dashboard.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification.dart';
import 'package:saurimart_rider/services/rider_services.dart';

/// Serves auction-status answers in order and records every path asked for.
class _AuctionSession extends RiderSession {
  _AuctionSession(this.statuses);
  final List<Map<String, dynamic>> statuses;
  final List<String> asked = [];
  @override
  Future<dynamic> get(String path) async {
    asked.add(path);
    if (path.endsWith('/auction-status')) {
      return statuses.length > 1 ? statuses.removeAt(0) : statuses.first;
    }
    return {'data': <Map<String, dynamic>>[]};
  }
}

const _request = DeliveryRequest(
  id: 'del-1',
  merchant: 'Kass Kitchen',
  pickup: 'Kass Towers',
  dropoff: 'Mirage Residence',
  pickupDistance: '500 m',
  dropoffDistance: '2 km',
  duration: '9 min',
  distance: '2.4 km',
  amount: '10.01',
  icon: Icons.delivery_dining,
  currency: 'GHS',
);

void main() {
  group('when to ask for the match result', () {
    final now = DateTime(2026, 12, 7, 12);

    test('every 5 seconds while bidding has a while to run', () {
      expect(
        ServerOfferGateway.nextMatchPoll(
          now.add(const Duration(seconds: 20)),
          now,
        ),
        const Duration(seconds: 5),
      );
      expect(
        ServerOfferGateway.nextMatchPoll(null, now),
        const Duration(seconds: 5),
      );
    });

    test('right after the window closes instead of up to 5 seconds later', () {
      expect(
        ServerOfferGateway.nextMatchPoll(
          now.add(const Duration(seconds: 2)),
          now,
        ),
        const Duration(milliseconds: 3300),
      );
    });

    test('every second once the window has closed', () {
      expect(
        ServerOfferGateway.nextMatchPoll(
          now.subtract(const Duration(seconds: 2)),
          now,
        ),
        const Duration(seconds: 1),
      );
      // Just after expiry it waits only until the server's decision (~1.3 s after).
      expect(
        ServerOfferGateway.nextMatchPoll(
          now.subtract(const Duration(seconds: 1)),
          now,
        ),
        const Duration(milliseconds: 300),
      );
    });
  });

  test('shows the result from the auction status alone and does not wait for the home refresh', () async {
    final session = _AuctionSession([
      {'status': 'ASSIGNED', 'won': true},
    ]);
    final refresh = Completer<void>(); // never completes during the test
    final gateway = ServerOfferGateway(session, () => refresh.future);

    final updates = await gateway.watchMatch(_request).toList();

    expect(updates.single.status, MatchStatus.assigned);
    expect(session.asked.where((p) => p == '/rider/me/deliveries'), isEmpty);
  });

  test('a losing rider learns at once too', () async {
    final gateway = ServerOfferGateway(
      _AuctionSession([
        {'status': 'ASSIGNED', 'won': false},
      ]),
      () async {},
    );
    expect(
      (await gateway.watchMatch(_request).toList()).single.status,
      MatchStatus.unavailable,
    );
  });

  test('older services without "won" still get the answer from the rider\'s deliveries', () async {
    final session = _AuctionSession([
      {'status': 'ASSIGNED'},
    ]);
    final gateway = ServerOfferGateway(session, () async {});
    expect(
      (await gateway.watchMatch(_request).toList()).single.status,
      MatchStatus.unavailable,
    );
    expect(session.asked, contains('/rider/me/deliveries'));
  });

  test('the "delivery assigned" push ends the wait without waiting for the next poll', () async {
    final far = DateTime.now()
        .add(const Duration(seconds: 25))
        .millisecondsSinceEpoch;
    final session = _AuctionSession([
      {'status': 'AUCTIONING', 'bidder_count': 2, 'offer_expires_at': far},
      {'status': 'ASSIGNED', 'won': true},
    ]);
    final pushes = StreamController<SauriNotification>.broadcast();
    final gateway = ServerOfferGateway(
      session,
      () async {},
      notifications: pushes.stream,
    );

    final updates = <MatchUpdate>[];
    final done = gateway.watchMatch(_request).forEach(updates.add);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(updates.single.status, MatchStatus.inRunning);

    pushes.add(
      SauriNotification.fromPush(
        data: {
          'type': 'delivery_assigned',
          'notification_id': 'n1',
          'delivery_id': 'del-1',
        },
        title: 'Delivery assigned',
        body: 'You won',
      ),
    );
    await done.timeout(
      const Duration(seconds: 1),
    ); // would take 5 s without the push
    expect(updates.last.status, MatchStatus.assigned);
    await pushes.close();
  });

  testWidgets('says a rider is being selected when the countdown reaches 0', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderDeliveryOffer(
          request: _request,
          initialMatch: MatchUpdate(
            status: MatchStatus.inRunning,
            endsAt: DateTime.now().subtract(const Duration(milliseconds: 10)),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Selecting a rider…'), findsOneWidget);
    expect(find.text('00:00'), findsNothing);
  });
}
