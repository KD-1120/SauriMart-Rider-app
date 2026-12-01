import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_details.dart';

void main() {
  testWidgets('completion requires the customer PIN and forwards it', (
    tester,
  ) async {
    String? received;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderDeliveryDetails(
          details: const DeliveryDetails(status: 'IN TRANSIT'),
          progressAction: 'complete',
          onProgress: (action, pin) async {
            expect(action, 'complete');
            received = pin;
          },
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Complete delivery'), 250);
    await tester.ensureVisible(find.text('Complete delivery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete delivery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the customer PIN.'), findsOneWidget);
    expect(received, isNull);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(received, '123456');
  });
}
