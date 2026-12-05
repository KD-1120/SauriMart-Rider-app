import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/rider_money.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526581);

/// Monday 00:00 UTC of the week containing [date]; delivery-service weeks run
/// Monday to Sunday in UTC.
DateTime weekStartUtc(DateTime date) {
  final utc = date.toUtc();
  final day = DateTime.utc(utc.year, utc.month, utc.day);
  return day.subtract(Duration(days: (day.weekday + 6) % 7));
}

/// One week from `GET /rider/notifications/weekly-summary`.
class WeeklySummary {
  const WeeklySummary({
    required this.weekStart,
    required this.currency,
    required this.deliveries,
    required this.earnings,
    required this.previousEarnings,
    this.changePct,
    this.referralBonus = 0,
    this.bestDay,
    this.bestDayEarnings,
    this.rating,
    this.ratingCount = 0,
  });

  static WeeklySummary fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid weekly summary');
    final start = DateTime.tryParse('${json['week_start']}T00:00:00Z');
    if (start == null) throw const FormatException('Invalid week_start');
    double money(Object? value) => (value as num?)?.toDouble() ?? 0;
    final best = json['best_day'];
    final rating = json['rating'];
    return WeeklySummary(
      weekStart: start,
      currency: json['currency'] is String ? json['currency'] as String : 'GHS',
      deliveries: (json['deliveries'] as num?)?.toInt() ?? 0,
      earnings: money(json['earnings']),
      previousEarnings: money(json['previous_earnings']),
      changePct: (json['earnings_change_pct'] as num?)?.toInt(),
      referralBonus: money(json['referral_bonus']),
      bestDay: best is Map ? DateTime.tryParse('${best['date']}T00:00:00Z') : null,
      bestDayEarnings: best is Map ? money(best['earnings']) : null,
      rating: rating is Map ? (rating['average'] as num?)?.toDouble() : null,
      ratingCount: rating is Map ? (rating['count'] as num?)?.toInt() ?? 0 : 0,
    );
  }

  final DateTime weekStart;
  final String currency;
  final int deliveries;
  final double earnings, previousEarnings, referralBonus;
  final int? changePct;
  final DateTime? bestDay;
  final double? bestDayEarnings;
  final double? rating;
  final int ratingCount;

  bool get empty => deliveries == 0 && earnings == 0 && referralBonus == 0;
}

typedef WeeklySummaryLoader = Future<WeeklySummary> Function(DateTime weekStart);

/// Loads summaries from delivery-service.
WeeklySummaryLoader serverWeeklySummaryLoader(RiderSession session) =>
    (weekStart) async {
      final date = weekStart.toIso8601String().substring(0, 10);
      return WeeklySummary.fromJson(
        await session.get('/rider/notifications/weekly-summary?week_start=$date'),
      );
    };

/// The rider's earnings and activity for one week, with navigation to
/// earlier weeks. Opened from the weekly summary notification and Earnings.
class RiderWeeklySummary extends StatefulWidget {
  const RiderWeeklySummary({
    super.key,
    required this.load,
    this.initialWeek,
    this.now,
  });
  final WeeklySummaryLoader load;

  /// Week to open; defaults to the last complete week.
  final DateTime? initialWeek;

  /// Fixed clock for tests.
  final DateTime? now;

  @override
  State<RiderWeeklySummary> createState() => _RiderWeeklySummaryState();
}

class _RiderWeeklySummaryState extends State<RiderWeeklySummary> {
  late final DateTime _currentWeek = weekStartUtc(widget.now ?? DateTime.now());
  late final DateTime _oldestWeek = _currentWeek.subtract(
    const Duration(days: 7 * 52),
  );
  late DateTime _week = _clamp(
    widget.initialWeek == null
        ? _currentWeek.subtract(const Duration(days: 7))
        : weekStartUtc(widget.initialWeek!),
  );
  late Future<WeeklySummary> _summary = widget.load(_week);

  DateTime _clamp(DateTime week) => week.isAfter(_currentWeek)
      ? _currentWeek
      : week.isBefore(_oldestWeek)
      ? _oldestWeek
      : week;

  void _go(int weeks) {
    final next = _clamp(_week.add(Duration(days: 7 * weeks)));
    if (next == _week) return;
    setState(() {
      _week = next;
      _summary = widget.load(next);
    });
  }

  void _retry() {
    final next = widget.load(_week);
    setState(() {
      _summary = next;
    });
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "23 – 29 Nov", or "28 Dec – 3 Jan" across months.
  static String _range(DateTime start) {
    final end = start.add(const Duration(days: 6));
    final first = start.month == end.month
        ? '${start.day}'
        : '${start.day} ${_months[start.month - 1]}';
    return '$first – ${end.day} ${_months[end.month - 1]}';
  }

  String _money(String currency, double amount) =>
      '${riderCurrencySymbol(currency)}${amount.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final current = _week == _currentWeek;
    return Scaffold(
      backgroundColor: riderSurface,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: RefreshIndicator(
              color: riderAccent,
              onRefresh: () async {
                _retry();
                await _summary.catchError((_) => WeeklySummary(
                  weekStart: _week,
                  currency: 'GHS',
                  deliveries: 0,
                  earnings: 0,
                  previousEarnings: 0,
                ));
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  RiderPageHeader(
                    horizontalInset: 18,
                    title: context.l10n.commonWeeklySummary,
                    subtitle: context.l10n.weeklySummaryYourEarningsAndDeliveriesMonday,
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: context.l10n.weeklySummaryPreviousWeek,
                        onPressed: _week.isAfter(_oldestWeek) ? () => _go(-1) : null,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _range(_week),
                              style: const TextStyle(
                                fontFamily: 'Boing',
                                fontSize: 17,
                                color: riderInk,
                              ),
                            ),
                            Text(
                              current ? 'This week so far' : 'Week ${_weekNumber(_week)}',
                              style: const TextStyle(fontSize: 12, color: _muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: context.l10n.weeklySummaryNextWeek,
                        onPressed: current ? null : () => _go(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FutureBuilder<WeeklySummary>(
                    future: _summary,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 60),
                          child: Center(
                            child: CircularProgressIndicator(color: riderAccent),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Column(
                          children: [
                            const SizedBox(height: 30),
                            RiderInlineNotice(
                              message: riderErrorMessage(
                                snapshot.error!,
                                fallback:
                                    'We couldn’t load this week’s summary. Please try again.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _retry,
                              style: FilledButton.styleFrom(
                                backgroundColor: riderAccent,
                              ),
                              child: Text(context.l10n.commonTryAgain),
                            ),
                          ],
                        );
                      }
                      return _content(snapshot.requireData, current);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static int _weekNumber(DateTime monday) {
    // ISO week: the week containing the year's first Thursday is week 1.
    final thursday = monday.add(const Duration(days: 3));
    final firstThursday = DateTime.utc(thursday.year, 1, 4);
    final firstMonday = weekStartUtc(firstThursday);
    return thursday.difference(firstMonday).inDays ~/ 7 + 1;
  }

  Widget _content(WeeklySummary s, bool current) {
    final change = s.changePct;
    final up = change != null && change > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF102E50),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                current ? 'Earned so far' : 'Earnings',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                _money(s.currency, s.earnings),
                style: const TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 34,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              if (change != null && change != 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (up ? const Color(0xFF2BB673) : const Color(0xFFE5483B))
                        .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${up ? '▲' : '▼'} ${change.abs()}% vs ${_money(s.currency, s.previousEarnings)} the week before',
                    style: TextStyle(
                      fontSize: 12,
                      color: up ? const Color(0xFF7BE0AE) : const Color(0xFFFFA59C),
                    ),
                  ),
                )
              else if (s.previousEarnings == 0 && s.earnings > 0)
                Text(
                  context.l10n.weeklySummaryYourFirstEarningWeekIn,
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (s.empty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            child: Column(
              children: [
                const Icon(Icons.event_busy_outlined, size: 44, color: riderAccent),
                const SizedBox(height: 10),
                Text(
                  current ? 'No deliveries yet this week' : 'No deliveries this week',
                  style: const TextStyle(fontFamily: 'Boing', fontSize: 18, color: riderInk),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.weeklySummaryGoOnlineToReceiveDelivery,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            ),
          )
        else ...[
          Row(
            children: [
              _Tile(
                icon: Icons.inventory_2_outlined,
                label: context.l10n.commonDeliveries,
                value: '${s.deliveries}',
              ),
              const SizedBox(width: 10),
              _Tile(
                icon: Icons.emoji_events_outlined,
                label: context.l10n.weeklySummaryBestDay,
                value: s.bestDay == null ? '—' : _weekday(s.bestDay!),
                detail: s.bestDayEarnings == null
                    ? null
                    : _money(s.currency, s.bestDayEarnings!),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Tile(
                icon: Icons.card_giftcard_outlined,
                label: context.l10n.weeklySummaryReferralBonuses,
                value: _money(s.currency, s.referralBonus),
              ),
              const SizedBox(width: 10),
              _Tile(
                icon: Icons.star_outline_rounded,
                label: context.l10n.weeklySummaryRating,
                value: s.rating == null ? '—' : '${s.rating!.toStringAsFixed(1)} ★',
                detail: s.rating == null
                    ? 'No new reviews'
                    : '${s.ratingCount} review${s.ratingCount == 1 ? '' : 's'}',
              ),
            ],
          ),
        ],
      ],
    );
  }

  static String _weekday(DateTime day) => const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][day.weekday - 1];
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
  });
  final IconData icon;
  final String label, value;
  final String? detail;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: riderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: riderAccent, size: 22),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: 'Boing', fontSize: 18, color: riderInk),
          ),
          if (detail != null)
            Text(detail!, style: const TextStyle(fontSize: 12, color: _muted)),
        ],
      ),
    ),
  );
}
