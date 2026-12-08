import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_details.dart';
import 'package:saurimart_rider/features/earnings/earnings_insights.dart';
import 'package:saurimart_rider/features/earnings/rider_delivery_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements EarningsInsightsGateway {
  _Gateway(this.json);
  final Map<String, dynamic> json;
  @override
  Future<EarningsInsights> load() async => EarningsInsights.fromJson(json);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the per-trip breakdown lists fee, deductions and trip facts', () {
    final lines = deliveryEarningsBreakdown({
      'breakdown': {'customer_fee': 25, 'platform_fee': 5, 'rider_share': 20, 'commission_rate': 0.1, 'commission': 2, 'rider_earning': 18},
      'trip': {'distance_m': 4200, 'duration_s': 1260},
    }, 'GHS');
    expect(lines, [
      ('Delivery fee', 'GH₵25.00'),
      ('Platform fee', '−GH₵5.00'),
      ('SauriMart commission (10%)', '−GH₵2.00'),
      ('Distance', '4.2 km'),
      ('Pickup to drop-off', '21 min'),
    ]);
    expect(deliveryEarningsBreakdown({'breakdown': null, 'trip': {'distance_m': null}}, 'GHS'), isEmpty);
  });

  testWidgets('shows the streak, busy hours, quests, and a weekly goal the rider sets', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: RiderEarningsInsights(gateway: _Gateway({
      'streak': {'days': 3, 'at_risk': true},
      'delivered_this_week': 6,
      'peak_hours': {'top': [{'hour': 12, 'level': 1}, {'hour': 18, 'level': 0.6}], 'now_level': 0.8},
      'quests': [{'id': 'q', 'title': 'Lunch rush', 'target': 5, 'progress': 2, 'period': 'DAY', 'reward_minor': 1000, 'currency': 'GHS'}],
    }))))));
    await tester.pumpAndSettle();
    expect(find.text('3-day streak'), findsOneWidget);
    expect(find.text('Deliver today to keep it going.'), findsOneWidget);
    expect(find.text('Busiest today: 12pm, 6pm'), findsOneWidget);
    expect(find.text('Right now is usually busy.'), findsOneWidget);
    expect(find.text('2 of 5 today · GH₵10.00 bonus'), findsOneWidget);

    await tester.tap(find.text('Set a weekly goal'));
    await tester.pumpAndSettle();
    expect(find.text('Your weekly goal'), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('6 of 20 deliveries'), findsOneWidget);
    expect(await WeeklyGoal.load(), 20);
  });

  testWidgets('a completed paid quest says the bonus was credited', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: RiderEarningsInsights(gateway: _Gateway({
      'quests': [
        {'id': 'a', 'title': 'Five today', 'target': 5, 'progress': 5, 'completed': true, 'awarded': true, 'period': 'DAY', 'reward_minor': 1500, 'currency': 'GHS'},
        {'id': 'b', 'title': 'Ten this week', 'target': 10, 'progress': 10, 'completed': true, 'period': 'WEEK', 'reward_minor': 2000, 'currency': 'GHS'},
      ],
    }))))));
    await tester.pumpAndSettle();
    expect(find.text('Completed · Bonus credited: GH₵15.00'), findsOneWidget);
    expect(find.text('Completed · GH₵20.00 bonus'), findsOneWidget);
  });

  test('wallet reasons have readable labels', () {
    expect(walletReasonLabel('QUEST_BONUS'), 'Quest bonus');
    expect(walletReasonLabel(null), 'Wallet transaction');
  });
}
