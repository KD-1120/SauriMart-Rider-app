import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/earnings/rider_earnings.dart';

void main() {
  EarningsData data({required bool payout, required int balance}) =>
      EarningsData(
        balancePesewas: balance,
        minimumWithdrawalPesewas: 10000,
        hasPayoutMethod: payout,
        deliveries: 1,
        daily: const [DailyEarning(day: 'Mon', amountPesewas: 500)],
      );
  Widget screen(
    EarningsData value, {
    VoidCallback? setup,
    VoidCallback? withdraw,
  }) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: RiderEarnings(
          data: value,
          onSetupPayout: setup,
          onWithdraw: withdraw,
        ),
      ),
    ),
  );
  testWidgets('setup takes priority over insufficient balance', (tester) async {
    var called = false;
    await tester.pumpWidget(
      screen(data(payout: false, balance: 3115), setup: () => called = true),
    );
    final button = find.widgetWithText(FilledButton, 'Set up payout method');
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    expect(called, isTrue);
    expect(find.text('GH₵31.15'), findsOneWidget);
    expect(find.text('Minimum withdrawal: GH₵100.00.'), findsOneWidget);
  });
  testWidgets('configured payout is automatic at and below the minimum', (
    tester,
  ) async {
    var withdrawn = false;
    await tester.pumpWidget(
      screen(
        data(payout: true, balance: 9999),
        withdraw: () => withdrawn = true,
      ),
    );
    expect(find.text('Automatic payout'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
    await tester.pumpWidget(
      screen(
        data(payout: true, balance: 10000),
        withdraw: () => withdrawn = true,
      ),
    );
    expect(find.text('Automatic payout'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
    expect(withdrawn, isFalse);
  });
  testWidgets('earnings details open delivery log', (tester) async {
    await tester.pumpWidget(screen(data(payout: true, balance: 10000)));
    await tester.scrollUntilVisible(
      find.text('See Details'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(find.text('See Details'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery Log'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('All Activities'), findsOneWidget);
  });
}
