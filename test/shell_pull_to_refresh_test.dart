import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';

void main() {
  testWidgets('pulling down refreshes each data-backed shell page', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderHome(
          onRefresh: () async {
            refreshes++;
          },
        ),
      ),
    );
    for (final tab in ['Home', 'Earnings', 'Deliveries', 'Account']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(
        refreshes,
        ['Home', 'Earnings', 'Deliveries', 'Account'].indexOf(tab) + 1,
        reason: tab,
      );
    }
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshIndicator), findsNothing);
  });

  testWidgets('a failed refresh shows an app notice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderHome(
          onRefresh: () async {
            throw StateError('offline');
          },
        ),
      ),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Could not refresh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
