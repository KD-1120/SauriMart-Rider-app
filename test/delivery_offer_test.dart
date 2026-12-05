import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_offer.dart';
import 'package:saurimart_rider/features/home/rider_dashboard.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class _Gateway implements DeliveryOfferGateway {
  final updates = StreamController<MatchUpdate>.broadcast();
  String? reason, note;
  @override
  Future<MatchUpdate> accept(DeliveryRequest request) async =>
      const MatchUpdate(status: MatchStatus.inRunning, ridersInterested: 3);
  @override
  Stream<MatchUpdate> watchMatch(DeliveryRequest request) => updates.stream;
  @override
  Future<void> decline(
    DeliveryRequest request, {
    String? reason,
    String? note,
  }) async {
    this.reason = reason;
    this.note = note;
  }
}

class _PolicyBlockedGateway extends _Gateway {
  @override
  Future<MatchUpdate> accept(DeliveryRequest request) async =>
      throw RiderApiException(
        'blocked',
        statusCode: 403,
        code: 'POLICY_ACCEPTANCE_REQUIRED',
      );
}

void main() {
  testWidgets('policy-blocked offer opens policy review without accepting', (
    tester,
  ) async {
    final gateway = _PolicyBlockedGateway();
    addTearDown(gateway.updates.close);
    var reviews = 0;
    var accepted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderDeliveryOffer(
          request: sampleHomeRequests.first,
          gateway: gateway,
          onAccepted: () => accepted = true,
          onPolicyRequired: () async {
            reviews++;
          },
        ),
      ),
    );
    await tester.tap(find.text('Accept delivery'));
    await tester.pump();
    expect(reviews, 1);
    expect(accepted, isFalse);
    expect(find.textContaining('Review the required policies'), findsOneWidget);
  });
  testWidgets('matching can report that another rider was selected', (
    tester,
  ) async {
    final gateway = _Gateway();
    addTearDown(gateway.updates.close);
    await tester.pumpWidget(
      MaterialApp(
        home: RiderDeliveryOffer(
          request: sampleHomeRequests.first,
          gateway: gateway,
        ),
      ),
    );
    await tester.tap(find.text('Accept delivery'));
    await tester.pump();
    gateway.updates.add(const MatchUpdate(status: MatchStatus.unavailable));
    await tester.pump();
    expect(find.text('Delivery no longer available'), findsOneWidget);
  });
  testWidgets(
    'acceptance waits for service updates and shows the assigned outcome',
    (tester) async {
      final gateway = _Gateway();
      addTearDown(gateway.updates.close);
      await tester.pumpWidget(
        MaterialApp(
          home: RiderDeliveryOffer(
            request: sampleHomeRequests.first,
            gateway: gateway,
          ),
        ),
      );
      expect(find.text('New delivery request'), findsOneWidget);
      await tester.tap(find.text('Accept delivery'));
      await tester.pump();
      expect(find.text('You’re in the running'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      gateway.updates.add(const MatchUpdate(status: MatchStatus.assigned));
      await tester.pump();
      expect(find.text('Delivery assigned to you'), findsOneWidget);
      expect(find.text('View delivery'), findsOneWidget);
    },
  );

  testWidgets('decline sends reason and optional note to the gateway', (
    tester,
  ) async {
    final gateway = _Gateway();
    addTearDown(gateway.updates.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => RiderDeliveryOffer(
                    request: sampleHomeRequests.first,
                    gateway: gateway,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Too far'));
    await tester.enterText(find.byType(TextField), 'Long distance');
    await tester.pump();
    await tester.ensureVisible(find.text('Submit decline'));
    await tester.tap(find.text('Submit decline'));
    await tester.pumpAndSettle();
    expect(gateway.reason, 'Too far');
    expect(gateway.note, 'Long distance');
  });

  testWidgets('expired offers cannot be accepted', (tester) async {
    final request = DeliveryRequest(
      merchant: 'Shop',
      pickup: 'A',
      dropoff: 'B',
      pickupDistance: '1 km',
      dropoffDistance: '2 km',
      duration: '10 min',
      distance: '3 km',
      amount: '10',
      icon: Icons.store,
      expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
    );
    await tester.pumpWidget(
      MaterialApp(home: RiderDeliveryOffer(request: request)),
    );
    expect(find.text('This offer has ended'), findsOneWidget);
    expect(find.text('Accept delivery'), findsNothing);
  });
}
