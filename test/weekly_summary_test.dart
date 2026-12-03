import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/earnings/rider_weekly_summary.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification.dart';

void main() {
  final now = DateTime.utc(2026, 12, 3, 10); // Thursday; current week starts 30 Nov.

  WeeklySummary week(DateTime start, {double earnings = 240.5}) =>
      WeeklySummary.fromJson({
        'week_start': start.toIso8601String().substring(0, 10),
        'week_end': start.add(const Duration(days: 7)).toIso8601String().substring(0, 10),
        'currency': 'GHS',
        'deliveries': earnings == 0 ? 0 : 12,
        'earnings': earnings,
        'previous_earnings': 200,
        'earnings_change_pct': earnings == 0 ? -100 : 20,
        'referral_bonus': earnings == 0 ? 0 : 5,
        'best_day': earnings == 0 ? null : {'date': '2026-11-27', 'earnings': 80},
        'rating': {'average': 4.8, 'count': 6},
      });

  test('weeks start on Monday UTC', () {
    expect(weekStartUtc(now), DateTime.utc(2026, 11, 30));
    expect(weekStartUtc(DateTime.utc(2026, 11, 30)), DateTime.utc(2026, 11, 30));
  });

  test('the notification opens the weekly summary quietly', () {
    final n = SauriNotification.fromPush(
      data: {'type': 'weekly_summary', 'notification_id': 'w', 'week_start': '2026-11-23'},
    );
    expect(n.destination, SauriNotificationDestination.weeklySummary);
    expect(n.priority, SauriNotificationPriority.low);
  });

  testWidgets('shows last week and navigates between weeks', (tester) async {
    final requested = <DateTime>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RiderWeeklySummary(
          now: now,
          load: (start) async {
            requested.add(start);
            return week(start, earnings: start == DateTime.utc(2026, 11, 16) ? 0 : 240.5);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requested.single, DateTime.utc(2026, 11, 23));
    expect(find.text('23 – 29 Nov'), findsOneWidget);
    expect(find.text('GH₵240.50'), findsOneWidget);
    expect(find.textContaining('▲ 20%'), findsOneWidget);
    expect(find.text('Friday'), findsOneWidget);
    expect(find.text('4.8 ★'), findsOneWidget);

    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('This week so far'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right_rounded)).onPressed,
      isNull,
      reason: 'no future weeks',
    );

    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('No deliveries this week'), findsOneWidget);
  });

  testWidgets('opens the week from the notification and retries errors', (
    tester,
  ) async {
    var fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderWeeklySummary(
          now: now,
          initialWeek: DateTime.utc(2026, 11, 18), // any day in the week of 16 Nov
          load: (start) async {
            if (fail) throw Exception('offline');
            return week(start);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('16 – 22 Nov'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('GH₵240.50'), findsOneWidget);
  });
}
