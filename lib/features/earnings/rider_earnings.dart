import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';

import 'rider_delivery_log.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = Color(0xFF526581);

class DailyEarning {
  const DailyEarning({required this.day, required this.amountPesewas});
  final String day;
  final int amountPesewas;
}

class EarningsData {
  const EarningsData({
    required this.balancePesewas,
    required this.minimumWithdrawalPesewas,
    required this.hasPayoutMethod,
    required this.daily,
    required this.deliveries,
    this.currency = 'GHS',
  });
  final int balancePesewas, minimumWithdrawalPesewas, deliveries;
  final bool hasPayoutMethod;
  final List<DailyEarning> daily;
  final String currency;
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
    '${riderCurrencySymbol(currency)}${(amount / 100).toStringAsFixed(2)}';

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
  });

  /// Streak, busy hours and goals; shown under the chart when given.
  final Widget? insights;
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
    final maxEarning = data.daily.fold<int>(
      0,
      (value, day) => math.max(value, day.amountPesewas),
    );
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
                              context.l10n.earningsCurrentBalance,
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
                          context.l10n.earningsAutomaticPayout,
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
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F4F7),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F3EF),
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _money(data.totalPesewas, data.currency),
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
            ),
          ],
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
        const SizedBox(height: 18),
        if (data.daily.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 35),
            child: Center(
              child: Text(context.l10n.earningsNoEarningsYet, style: TextStyle(color: _muted)),
            ),
          )
        else
          SizedBox(
            height: 155,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in data.daily)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _money(day.amountPesewas, data.currency),
                              style: const TextStyle(
                                color: _navy,
                                fontWeight: FontWeight.w500,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: maxEarning == 0
                                ? 0
                                : (day.amountPesewas / maxEarning * 95)
                                      .clamp(0, 95)
                                      .toDouble(),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFFCB7136), Color(0xFFEAC8AD)],
                              ),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                          Container(height: 1, color: const Color(0xFFCAD5E2)),
                          const SizedBox(height: 6),
                          Text(
                            day.day,
                            style: const TextStyle(color: _navy, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (insights != null) ...[const SizedBox(height: 22), insights!],
        const SizedBox(height: 22),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFE0E8F1)),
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
                color: const Color(0xFFF8F3EF),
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
                  '${data.deliveries}',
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
                  color: const Color(0xFFFFF0E4),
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
