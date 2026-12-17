import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/earnings/rider_earnings.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class _ReportingSession extends RiderSession {
  final requests = <String>[];
  @override
  Future<dynamic> get(String path) async {
    requests.add(path);
    if (path.contains('/withdrawals')) return {'withdrawals': [{'status': 'PROCESSING', 'amount': 25, 'currency': 'GHS'}]};
    if (path.contains('/deliveries?')) return {'data': [{'order_number': 'ORDER-1', 'delivered_at': '2026-12-15T12:00:00Z'}], 'has_more': false};
    return {
      'days': [{'date': '2026-12-15', 'earnings': 100.0, 'deliveries': 1}],
      'breakdown': [
        {'type': 'CREDIT', 'reason': 'DELIVERY_EARNINGS', 'amount': 100},
        {'type': 'DEBIT', 'reason': 'DELIVERY_EARNINGS_ADJUSTMENT', 'amount': 5},
      ],
    };
  }
}

class _FailingPeriodSession extends _ReportingSession {
  @override
  Future<dynamic> get(String path) async {
    if (path.contains('/stats/earnings?')) {
      requests.add(path);
      throw RiderApiException('Service request failed (404).', statusCode: 404);
    }
    return super.get(path);
  }
}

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
    expect(find.text('Payout method set up'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
    await tester.pumpWidget(
      screen(
        data(payout: true, balance: 10000),
        withdraw: () => withdrawn = true,
      ),
    );
    expect(find.text('Payout method set up'), findsOneWidget);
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

  testWidgets('large daily amounts fit the chart and expose exact values', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final earnings = EarningsData(
      balancePesewas: 0,
      minimumWithdrawalPesewas: 10000,
      hasPayoutMethod: true,
      deliveries: 7,
      daily: [for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
        DailyEarning(day: day, amountPesewas: 123456789)],
    );
    await tester.pumpWidget(screen(earnings));
    await tester.scrollUntilVisible(find.text('Last 7 Days'), 200);
    expect(find.bySemanticsLabel('Mon: GH₵1,234,567.89'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Mon: GH₵1,234,567.89'));
    await tester.pump();
    expect(find.text('GH₵1,234,567.89'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('period reporting shows a breakdown and opens a day delivery list', (tester) async {
    final session = _ReportingSession();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: RiderEarnings(data: data(payout: true, balance: 10000), session: session),
    ))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Explore earnings'), 200);
    await tester.tap(find.text('Explore earnings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(session.requests, contains('/rider/me/stats/earnings?period=month'));
    await tester.tap(find.byTooltip('Previous period'));
    await tester.pumpAndSettle();
    expect(session.requests, contains('/rider/me/stats/earnings?period=month&date=2026-11-01'));
    expect(find.text('Expenses: GH₵5.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Tue: GH₵100.00'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View deliveries'));
    await tester.tap(find.text('View deliveries'));
    await tester.pumpAndSettle();
    expect(find.text('ORDER-1'), findsOneWidget);
  });

  testWidgets('period retry handles repeated service errors', (tester) async {
    final session = _FailingPeriodSession();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: RiderEarnings(data: data(payout: true, balance: 10000), session: session),
    ))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Explore earnings'), 200,
      scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Explore earnings'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load earnings for this period.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(session.requests.where((path) => path.contains('/stats/earnings?')).length, 2);
    expect(find.text('Could not load earnings for this period.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
