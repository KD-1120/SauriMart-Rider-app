import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/maintenance/rider_maintenance.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

void main() {
  testWidgets('shows maintenance and only available actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderMaintenance(
          expectedEnd: DateTime(2026, 12, 3, 15),
          onContactSupport: () {},
        ),
      ),
    );
    expect(find.text('Scheduled maintenance'), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Contact support'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Contact support'), findsOneWidget);
    expect(find.text('View active delivery'), findsNothing);
  });
  testWidgets('shows the active delivery action when supplied', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(home: RiderMaintenance(onViewDelivery: () => opened = true)),
    );
    await tester.scrollUntilVisible(find.text('View active delivery'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('View active delivery'));
    expect(opened, isTrue);
  });
}
