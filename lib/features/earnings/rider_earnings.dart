import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../../services/rider_services.dart';
import '../../shared/widgets/rider_page_header.dart';

import 'rider_delivery_log.dart';
import '../deliveries/rider_delivery_details.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = RiderColors.inkMuted;

class DailyEarning {
  const DailyEarning({required this.day, required this.amountPesewas, this.date, this.deliveries});
  final String day;
  final int amountPesewas;
  final DateTime? date;
  final int? deliveries;
}

class EarningsData {
  const EarningsData({
    required this.balancePesewas,
    required this.minimumWithdrawalPesewas,
    required this.hasPayoutMethod,
    required this.daily,
    required this.deliveries,
    this.currency = 'GHS',
    this.availablePesewas,
    this.waitingPesewas,
  });
  final int balancePesewas, minimumWithdrawalPesewas;
  final int? deliveries;
  final bool hasPayoutMethod;
  final List<DailyEarning> daily;
  final String currency;
  final int? availablePesewas, waitingPesewas;
  int get totalPesewas => daily.fold(0, (sum, day) => sum + day.amountPesewas);
}

const sampleEarnings = EarningsData(
  balancePesewas: 3115,
  minimumWithdrawalPesewas: 10000,
  hasPayoutMethod: false,
  deliveries: 15,
  daily: [
    DailyEarning(day: 'Tue', amountPesewas: 500),
    DailyEarning(day: 'Wed', amountPesewas: 850),
    DailyEarning(day: 'Thu', amountPesewas: 600),
    DailyEarning(day: 'Fri', amountPesewas: 900),
    DailyEarning(day: 'Sat', amountPesewas: 750),
    DailyEarning(day: 'Sun', amountPesewas: 1200),
    DailyEarning(day: 'Mon', amountPesewas: 1050),
  ],
);

String _money(int amount, String currency) =>
    '${riderCurrencySymbol(currency)}${NumberFormat.decimalPatternDigits(locale: 'en', decimalDigits: 2).format(amount / 100)}';

class RiderEarnings extends StatelessWidget {
  const RiderEarnings({
    super.key,
    required this.data,
    this.onSetupPayout,
    this.onWithdraw,
    this.onViewDeliveries,
    this.hasPayoutMethod,
    this.logEntries,
    this.onWeeklySummary,
    this.insights,
    this.session,
  });

  /// Streak, busy hours and goals; shown under the chart when given.
  final Widget? insights;
  final RiderSession? session;
  final EarningsData data;
  final bool? hasPayoutMethod;
  final VoidCallback? onSetupPayout, onWithdraw, onViewDeliveries;

  /// Opens the weekly summary; the link is hidden when null.
  final VoidCallback? onWeeklySummary;
  final List<DeliveryLogEntry>? logEntries;

  void _unavailable(BuildContext context, String action) => showRiderNotice(
    context,
    message: context.l10n.earningsWillBeAvailableWhenYour(action),
  );

  void _details(BuildContext context) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => RiderDeliveryLog(
        entries: logEntries ?? const [],
        currency: data.currency,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final payoutConfigured = hasPayoutMethod ?? data.hasPayoutMethod;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.earningsEarnings,
          style: TextStyle(
            color: _navy,
            fontSize: 30,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          context.l10n.earningsTrackYourBalanceAndDelivery,
          style: TextStyle(color: _navy, fontSize: 15),
        ),
        const SizedBox(height: 22),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: CustomPaint(
            painter: const _BalancePainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 26),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final details = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFF294461),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              data.availablePesewas == null ? context.l10n.earningsCurrentBalance : 'Available balance',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _money(data.balancePesewas, data.currency),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontFamily: 'Boing',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final button = payoutConfigured
                      ? Text(
                          'Payout method set up',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        )
                      : FilledButton.icon(
                          onPressed:
                              onSetupPayout ??
                              () => _unavailable(context, 'Payout setup'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _orange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                          icon: const Icon(Icons.add_card_rounded, size: 18),
                          label: Text(
                            context.l10n.earningsSetUpPayoutMethod,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontFamily: 'Boing',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                  if (constraints.maxWidth < 360) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [details, const SizedBox(height: 12), button],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 8),
                      button,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        if (data.waitingPesewas != null && data.waitingPesewas! > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Waiting for customer: ${_money(data.waitingPesewas!, data.currency)}', style: const TextStyle(color: _muted, fontSize: 13)),
            ]),
          ),
        if (session != null) _LatestPayout(session: session!),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: RiderColors.tintGrey2,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: RiderColors.surfaceWarm,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.info_outline, color: _orange),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.l10n.earningsMinimumWithdrawal(_money(data.minimumWithdrawalPesewas, data.currency)),
                  style: const TextStyle(color: _navy, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                context.l10n.earningsLast7Days,
                style: TextStyle(
                  color: _navy,
                  fontSize: 22,
                  fontFamily: 'Boing',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _money(data.totalPesewas, data.currency),
                  textAlign: TextAlign.right,
                  softWrap: true,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 21,
                    fontFamily: 'Boing',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  context.l10n.earningsTotalEarnings,
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            )),
          ],
        ),
        if (data.daily.isNotEmpty && data.daily.first.date != null && data.daily.last.date != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${DateFormat('d MMM').format(data.daily.first.date!)} – ${DateFormat('d MMM yyyy').format(data.daily.last.date!)} · UTC',
                style: const TextStyle(color: _muted, fontSize: 12)),
          ),
        if (onWeeklySummary != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onWeeklySummary,
              style: TextButton.styleFrom(foregroundColor: riderAccentText),
              icon: const Icon(Icons.insights_outlined, size: 18),
              label: Text(context.l10n.commonWeeklySummary),
            ),
          ),
        if (session != null)
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
              builder: (_) => _EarningsPeriods(session: session!, currency: data.currency),
            )),
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: const Text('Explore earnings'),
          )),
        const SizedBox(height: 18),
        _DailyChart(days: data.daily, currency: data.currency, session: session),
        if (insights != null) ...[const SizedBox(height: 22), insights!],
        const SizedBox(height: 22),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: RiderColors.borderBlueGrey),
            borderRadius: BorderRadius.circular(16),
          ),
          child: ListTile(
            onTap:
                onViewDeliveries ??
                () => _unavailable(context, 'Delivery history'),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: RiderColors.surfaceWarm,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delivery_dining_rounded, color: _orange),
            ),
            title: Text(
              context.l10n.earningsDeliveriesLast7Days,
              style: TextStyle(color: _navy, fontSize: 14),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    data.deliveries == null ? '—' : '${data.deliveries}',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 21,
                    fontFamily: 'Boing',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: _navy),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => _details(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            foregroundColor: _navy,
            backgroundColor: Colors.white,
            side: const BorderSide(color: riderBorder),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: RiderColors.accentSoft3,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  color: riderAccent,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.l10n.earningsSeeDetails,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, size: 20),
            ],
          ),
        ),
      ],
    );
  }
}

class _LatestPayout extends StatefulWidget {
  const _LatestPayout({required this.session});
  final RiderSession session;

  @override
  State<_LatestPayout> createState() => _LatestPayoutState();
}

class _LatestPayoutState extends State<_LatestPayout> {
  late Future<dynamic> _request = widget.session.get('/rider/wallet/withdrawals?page=1&limit=1');

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: _request,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() { _request = widget.session.get('/rider/wallet/withdrawals?page=1&limit=1')..ignore(); }),
          child: const Text('Could not load payout status · Retry'),
        );
      }
      final body = snapshot.data;
      final rows = body is Map ? body['withdrawals'] : null;
      if (rows is! List || rows.isEmpty || rows.first is! Map) return const SizedBox.shrink();
      final payout = rows.first as Map;
      final status = switch (payout['status']) {
        'PENDING' => 'Pending',
        'PROCESSING' => 'Processing',
        'COMPLETED' => 'Completed',
        'FAILED' => 'Failed',
        'REVERSED' => 'Reversed',
        _ => 'Status unavailable',
      };
      final amount = payout['amount'];
      final currency = payout['currency'];
      final date = DateTime.tryParse('${payout['requested_at']}')?.toLocal();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          'Latest payout: $status${amount is num && currency is String ? ' · ${_money((amount * 100).round(), currency)}' : ''}${date == null ? '' : ' · requested ${DateFormat('d MMM yyyy').format(date)}'}',
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
      );
    },
  );
}

class _DailyChart extends StatefulWidget {
  const _DailyChart({required this.days, required this.currency, this.session});
  final List<DailyEarning> days;
  final String currency;
  final RiderSession? session;

  @override
  State<_DailyChart> createState() => _DailyChartState();
}

class _DailyChartState extends State<_DailyChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant _DailyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected != null && _selected! >= widget.days.length) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.days.isEmpty || widget.days.every((day) => day.amountPesewas == 0 && (day.deliveries ?? 0) == 0)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('No earnings in this period.', style: TextStyle(color: _muted)),
      );
    }
    final max = widget.days.fold<int>(0, (value, day) => math.max(value, day.amountPesewas));
    final selected = _selected == null ? null : widget.days[_selected!];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Tap a day to see details', style: TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
        width: math.max(constraints.maxWidth, widget.days.length * 42.0),
        height: 115 + 25 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < widget.days.length; i++)
            Expanded(child: Semantics(
              button: true,
              selected: _selected == i,
              label: '${widget.days[i].day}: ${_money(widget.days[i].amountPesewas, widget.currency)}',
              child: InkWell(
                onTap: () => setState(() => _selected = i),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: max == 0 ? 0 : (widget.days[i].amountPesewas / max * 100).clamp(0, 100).toDouble(),
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: _selected == i ? riderAccent : const Color(0xFFE6B18A),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ),
                  Container(height: 1, color: const Color(0xFFCAD5E2)),
                  const SizedBox(height: 6),
                  Text(widget.days[i].day, style: const TextStyle(color: _navy, fontSize: 11)),
                ]),
              ),
            )),
        ]),
      ))),
      if (selected != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: RiderColors.tintGrey2, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(selected.date == null ? selected.day : DateFormat('EEE, d MMM yyyy').format(selected.date!),
                style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(_money(selected.amountPesewas, widget.currency),
                style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
            if (selected.deliveries != null)
              Text('${selected.deliveries} ${selected.deliveries == 1 ? 'delivery' : 'deliveries'}',
                  style: const TextStyle(color: _muted, fontSize: 12)),
            if (selected.date != null && widget.session != null && (selected.deliveries ?? 0) > 0)
              TextButton(
                onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                  builder: (_) => _DayDeliveries(session: widget.session!, date: selected.date!),
                )),
                child: const Text('View deliveries'),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _EarningsPeriods extends StatefulWidget {
  const _EarningsPeriods({required this.session, required this.currency});
  final RiderSession session;
  final String currency;

  @override
  State<_EarningsPeriods> createState() => _EarningsPeriodsState();
}

class _EarningsPeriodsState extends State<_EarningsPeriods> {
  String _period = 'week';
  DateTime? _anchor;
  late Future<dynamic> _request = _load();

  Future<dynamic> _load() => widget.session.get('/rider/me/stats/earnings?period=$_period${_anchor == null ? '' : '&date=${DateFormat('yyyy-MM-dd').format(_anchor!)}'}');

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
      RiderPageHeader(title: 'Earnings', subtitle: 'Review your earnings and activity.', onBack: () => Navigator.maybePop(context)),
      const SizedBox(height: 20),
      Wrap(spacing: 8, children: [
        for (final entry in const [('day', 'Day'), ('week', 'Week'), ('month', 'Month')])
          ChoiceChip(label: Text(entry.$2), selected: _period == entry.$1, onSelected: (_) {
            setState(() { _period = entry.$1; _anchor = null; _request = _load()..ignore(); });
          }),
      ]),
      const SizedBox(height: 16),
      FutureBuilder<dynamic>(future: _request, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final body = snapshot.data;
        if (snapshot.hasError || body is! Map || body['days'] is! List || body['breakdown'] is! List) {
          return Column(children: [
            const Text('Could not load earnings for this period.'),
            TextButton(onPressed: () => setState(() { _request = _load()..ignore(); }), child: const Text('Try again')),
          ]);
        }
        final days = <DailyEarning>[];
        for (final raw in body['days'] as List) {
          if (raw is! Map || raw['earnings'] is! num || raw['deliveries'] is! num) continue;
          final date = DateTime.tryParse('${raw['date']}T00:00:00Z');
          if (date == null) continue;
          days.add(DailyEarning(day: DateFormat('EEE').format(date), date: date,
            amountPesewas: ((raw['earnings'] as num) * 100).round(), deliveries: (raw['deliveries'] as num).toInt()));
        }
        if (days.isEmpty) return const Text('No period data available.');
        final totals = <String, int>{};
        for (final raw in body['breakdown'] as List) {
          if (raw is! Map || raw['amount'] is! num || (raw['type'] != 'CREDIT' && raw['type'] != 'DEBIT')) continue;
          final type = raw['type'] as String;
          final reason = raw['reason'] is String ? raw['reason'] as String : null;
          final key = '$type|${walletReasonLabel(reason)}';
          totals[key] = (totals[key] ?? 0) + ((raw['amount'] as num) * 100).round();
        }
        final total = days.fold<int>(0, (sum, d) => sum + d.amountPesewas);
        final expenseTotal = totals.entries.where((entry) => entry.key.startsWith('DEBIT|'))
            .fold<int>(0, (sum, entry) => sum + entry.value);
        final first = days.first.date!;
        final previous = _period == 'month'
            ? DateTime.utc(first.year, first.month - 1, 1)
            : first.subtract(Duration(days: _period == 'week' ? 7 : 1));
        final next = _period == 'month'
            ? DateTime.utc(first.year, first.month + 1, 1)
            : first.add(Duration(days: _period == 'week' ? 7 : 1));
        final now = DateTime.now().toUtc();
        final today = DateTime.utc(now.year, now.month, now.day);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconButton(tooltip: 'Previous period', onPressed: () => setState(() { _anchor = previous; _request = _load()..ignore(); }),
              icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text('${DateFormat('d MMM').format(first)} – ${DateFormat('d MMM yyyy').format(days.last.date!)} · UTC',
              textAlign: TextAlign.center, style: const TextStyle(color: _muted))),
            IconButton(tooltip: 'Next period', onPressed: next.isAfter(today) ? null : () => setState(() { _anchor = next; _request = _load()..ignore(); }),
              icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: 6),
          Text(_money(total, widget.currency), style: const TextStyle(fontFamily: 'Boing', fontSize: 28, color: _navy)),
          const Text('Earnings credited', style: TextStyle(color: _muted)),
          const SizedBox(height: 18),
          _DailyChart(days: days, currency: widget.currency, session: widget.session),
          const SizedBox(height: 24),
          const Text('Earnings & expenses', style: TextStyle(fontFamily: 'Boing', fontSize: 20, color: _navy)),
          const SizedBox(height: 8),
          Text('Expenses: ${_money(expenseTotal, widget.currency)}', style: const TextStyle(color: _muted)),
          if (totals.isEmpty) const Text('No transactions in this period.', style: TextStyle(color: _muted)),
          for (final entry in totals.entries)
            ListTile(contentPadding: EdgeInsets.zero,
              title: Text(entry.key.split('|')[1]),
              subtitle: Text(entry.key.startsWith('CREDIT|') ? 'Credit' : 'Expense'),
              trailing: Text('${entry.key.startsWith('DEBIT|') ? '−' : '+'}${_money(entry.value, widget.currency)}',
                style: const TextStyle(color: _navy, fontWeight: FontWeight.w600))),
          const Text('Withdrawals and their refunds are excluded from earnings and expenses.',
            style: TextStyle(color: _muted, fontSize: 12)),
        ]);
      }),
    ])),
  );
}

class _DayDeliveries extends StatefulWidget {
  const _DayDeliveries({required this.session, required this.date});
  final RiderSession session;
  final DateTime date;
  @override
  State<_DayDeliveries> createState() => _DayDeliveriesState();
}

class _DayDeliveriesState extends State<_DayDeliveries> {
  final _rows = <Map>[];
  int _page = 0;
  bool _more = true, _loading = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (_loading || !_more) return;
    setState(() { _loading = true; _error = null; });
    try {
      final date = DateFormat('yyyy-MM-dd').format(widget.date);
      final result = await widget.session.get('/rider/me/stats/earnings/deliveries?date=$date&page=${_page + 1}');
      if (result is! Map || result['data'] is! List || result['has_more'] is! bool) throw const FormatException('Invalid delivery response');
      if (!mounted) return;
      setState(() {
        _rows.addAll((result['data'] as List).whereType<Map>());
        _page++;
        _more = result['has_more'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load deliveries.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _time(Object? value) {
    final delivered = DateTime.tryParse('$value');
    return delivered == null ? 'Completion time unavailable' : '${DateFormat('HH:mm').format(delivered.toUtc())} UTC';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
      RiderPageHeader(title: 'Deliveries', subtitle: '${DateFormat('EEEE, d MMM yyyy').format(widget.date)} · UTC',
        onBack: () => Navigator.maybePop(context)),
      const SizedBox(height: 20),
      for (final row in _rows)
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.local_shipping_outlined)),
          title: Text(row['order_number']?.toString() ?? 'Delivery'),
          subtitle: Text(_time(row['delivered_at'])),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: row['id'] is String ? () => Navigator.push<void>(context, MaterialPageRoute<void>(
            builder: (_) => _EarningsDeliveryDetails(session: widget.session, id: row['id'] as String),
          )) : null,
        ),
      if (!_loading && _error == null && _rows.isEmpty) const Text('No completed deliveries on this day.'),
      if (_loading) const Center(child: CircularProgressIndicator()),
      if (_error != null) Text(_error!, style: const TextStyle(color: _muted)),
      if (!_loading && (_more || _error != null)) TextButton(onPressed: _load, child: Text(_error != null ? 'Try again' : 'Load more')),
    ])),
  );
}

class _EarningsDeliveryDetails extends StatefulWidget {
  const _EarningsDeliveryDetails({required this.session, required this.id});
  final RiderSession session;
  final String id;
  @override
  State<_EarningsDeliveryDetails> createState() => _EarningsDeliveryDetailsState();
}

class _EarningsDeliveryDetailsState extends State<_EarningsDeliveryDetails> {
  late Future<List<dynamic>> _request = _load();
  Future<List<dynamic>> _load() => Future.wait([
    widget.session.get('/rider/deliveries/${Uri.encodeComponent(widget.id)}'),
    widget.session.get('/rider/wallet/earnings/${Uri.encodeComponent(widget.id)}'),
  ]);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: _request,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      if (snapshot.hasError || snapshot.data?[0] is! Map || snapshot.data?[1] is! Map) {
        return Scaffold(appBar: RiderHeaderBar(), body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Could not load delivery details.'),
          TextButton(onPressed: () => setState(() { _request = _load()..ignore(); }), child: const Text('Try again')),
        ])));
      }
      final delivery = snapshot.data![0] as Map;
      final earning = snapshot.data![1] as Map;
      final amount = earning['credited_earnings'];
      final currency = earning['currency'];
      final credited = ['CREDITED', 'CREDITED_UNVERIFIED', 'DIFFERENT'].contains(earning['credit_status']);
      final value = credited && amount is num && currency is String ? _money((amount * 100).round(), currency) : null;
      final time = DateTime.tryParse('${delivery['delivered_at']}')?.toLocal();
      return RiderDeliveryDetails(details: DeliveryDetails(
        status: 'Delivery Completed',
        orderId: delivery['order_number']?.toString(),
        date: time == null ? null : DateFormat('d MMM yyyy, HH:mm').format(time),
        pickup: delivery['pickup_address']?.toString(),
        dropoff: delivery['delivery_address']?.toString(),
        earnings: value,
        totalEarned: value,
      ));
    },
  );
}
class _BalancePainter extends CustomPainter {
  const _BalancePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF061F3E), Color(0xFF102F52)],
        ).createShader(rect),
    );
    final wave = Path()
      ..moveTo(size.width * .52, size.height)
      ..cubicTo(
        size.width * .68,
        size.height * .75,
        size.width * .83,
        size.height * 1.06,
        size.width,
        size.height * .67,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(wave, Paint()..color = _orange);
  }

  @override
  bool shouldRepaint(_BalancePainter oldDelegate) => false;
}
