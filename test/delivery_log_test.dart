import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/earnings/rider_delivery_log.dart';
import 'package:saurimart_rider/shared/widgets/rider_page_header.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

void main() {
  testWidgets('filters activity and date and opens details', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderDeliveryLog(
          now: DateTime(2026, 11, 30),
          entries: [
            DeliveryLogEntry(
              title: 'Delivery Completed',
              activity: LogActivity.delivery,
              occurredAt: DateTime(2026, 11, 20, 17, 30),
              amountPesewas: 1446,
            ),
            DeliveryLogEntry(
              title: 'Withdrawal Request',
              activity: LogActivity.wallet,
              occurredAt: DateTime(2026, 11, 19, 13),
              amountPesewas: -12219,
            ),
            DeliveryLogEntry(
              title: 'Earlier delivery',
              activity: LogActivity.delivery,
              occurredAt: DateTime(2026, 10, 15),
              amountPesewas: 500,
            ),
          ],
        ),
      ),
    );
    expect(find.text('All Activities'), findsOneWidget);
    expect(find.text('+GH₵14.46'), findsOneWidget);
    expect(find.text('-GH₵122.19'), findsOneWidget);
    expect(find.text('Earlier delivery'), findsNothing);
    await tester.tap(find.text('All Activities'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Wallet'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delivery Completed'), findsNothing);
    expect(find.text('Withdrawal Request'), findsOneWidget);
    await tester.tap(find.text('Withdrawal Request'));
    await tester.pumpAndSettle();
    expect(find.text('Withdrawal Details'), findsOneWidget);
    expect(find.textContaining('-GH₵122.19'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallet').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('All Activities'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('This Month'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Last Month'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Earlier delivery'), findsOneWidget);
    expect(find.text('Withdrawal Request'), findsNothing);
  });
  testWidgets('empty filters show an empty state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderDeliveryLog(entries: [])),
    );
    expect(find.byType(RiderPageHeader), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('No activity for these filters.'), findsOneWidget);
  });
}
