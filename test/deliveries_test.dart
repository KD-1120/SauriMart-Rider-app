import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_deliveries.dart';

void main() {
  testWidgets('delivery tabs show matching records and empty states', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RiderDeliveries(
              deliveries: const [
                DeliveryItem(
                  id: '123',
                  pickup: 'Osu',
                  dropoff: 'Labone',
                  status: DeliveryStatus.completed,
                  amount: 'GH₵ 28.00',
                ),
              ],
              onRefresh: () async {
                refreshes++;
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('No active deliveries'), findsOneWidget);
    await tester.ensureVisible(find.text('Refresh'));
    await tester.tap(find.text('Refresh'));
    await tester.pump();
    expect(refreshes, 1);
    await tester.ensureVisible(find.text('Completed'));
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery #123'), findsOneWidget);
    expect(find.text('Osu'), findsOneWidget);
    expect(find.text('Labone'), findsOneWidget);
    await tester.tap(find.text('Cancelled'));
    await tester.pumpAndSettle();
    expect(find.text('No cancelled deliveries'), findsOneWidget);
    expect(find.text('Delivery #123'), findsNothing);
  });

  testWidgets(
    'delivery cards show concise identifiers, local dates and status colours',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RiderDeliveries(
                deliveries: [
                  DeliveryItem(
                    id: '7f11c96e-5ff4-4371-8958-5fe3938b2626',
                    pickup: 'Pickup',
                    dropoff: 'Drop-off',
                    status: DeliveryStatus.completed,
                    date: '2026-08-13T17:25:32.062Z',
                  ),
                  DeliveryItem(
                    id: 'another-id-123',
                    pickup: 'Pickup',
                    dropoff: 'Drop-off',
                    status: DeliveryStatus.canceled,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Delivery #7f11c96e…'), findsOneWidget);
      final local = DateTime.parse('2026-08-13T17:25:32.062Z').toLocal();
      final context = tester.element(find.text('Delivery #7f11c96e…'));
      final labels = MaterialLocalizations.of(context);
      final date = labels.formatMediumDate(local);
      final time = labels.formatTimeOfDay(
        TimeOfDay.fromDateTime(local),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
      expect(find.text('$date · $time'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Completed').last).style?.color,
        const Color(0xFF13833D),
      );
      await tester.tap(find.text('Cancelled'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Cancelled').last).style?.color,
        const Color(0xFFD32F2F),
      );
    },
  );
}
