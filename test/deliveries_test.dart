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
    await tester.tap(find.text('Canceled'));
    await tester.pumpAndSettle();
    expect(find.text('No canceled deliveries'), findsOneWidget);
    expect(find.text('Delivery #123'), findsNothing);
  });
}
