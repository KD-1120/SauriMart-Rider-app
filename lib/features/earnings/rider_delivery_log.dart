import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../deliveries/rider_delivery_details.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _muted = Color(0xFF526077);

enum LogActivity { delivery, wallet }

enum _LogPeriod { thisMonth, lastMonth, allTime }

enum _ActivityFilter { all, delivery, wallet }

class DeliveryLogEntry {
  const DeliveryLogEntry({
    required this.title,
    required this.activity,
    required this.occurredAt,
    required this.amountPesewas,
    this.deliveryDetails,
    this.transactionId,
    this.withdrawalId,
    this.reason,
  });
  final String title;
  final LogActivity activity;
  final DateTime occurredAt;

  /// Signed amount: positive for earnings, negative for withdrawals.
  final int amountPesewas;
  final DeliveryDetails? deliveryDetails;
  final String? transactionId, withdrawalId, reason;
}

/// Readable name for a wallet transaction reason, used when the server sends
/// no description.
String walletReasonLabel(String? reason) => switch (reason?.toUpperCase()) {
  'DELIVERY_EARNINGS' => 'Delivery earnings',
  'DELIVERY_EARNINGS_ADJUSTMENT' => 'Earnings adjustment',
  'REFERRAL_BONUS' => 'Referral bonus',
  'QUEST_BONUS' => 'Quest bonus',
  'WITHDRAWAL' => 'Withdrawal',
  'WITHDRAWAL_REFUND' => 'Withdrawal refund',
  _ => 'Wallet transaction',
};

List<DeliveryLogEntry> sampleDeliveryLog(DateTime now) {
  final day = now.day;
  final previousDay = day > 1 ? day - 1 : 1;
  DateTime date(int d, int hour, int minute) =>
      DateTime(now.year, now.month, d, hour, minute);
  return [
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(day, 17, 30),
      amountPesewas: 1446,
      deliveryDetails: DeliveryDetails(
        status: 'Delivery Completed',
        date: _date(date(day, 17, 30)),
        orderId: 'MOCK-SM-5345',
        pickup: 'SauriMart – Accra Mall',
        dropoff: 'East Legon, Accra',
        deliveryTime: '5:08 PM – 5:30 PM (22 mins)',
        earnings: 'GH₵14.46',
        totalEarned: '+GH₵14.46',
        itemCount: 3,
      ),
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(day, 13, 29),
      amountPesewas: 1669,
    ),
    DeliveryLogEntry(
      title: 'Withdrawal Request',
      activity: LogActivity.wallet,
      occurredAt: date(day, 13, 4),
      amountPesewas: -12219,
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(day, 13, 3),
      amountPesewas: 2634,
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(previousDay, 17, 51),
      amountPesewas: 2523,
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(previousDay, 15, 23),
      amountPesewas: 2258,
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(previousDay, 14, 51),
      amountPesewas: 2689,
    ),
    DeliveryLogEntry(
      title: 'Delivery Completed',
      activity: LogActivity.delivery,
      occurredAt: date(previousDay, 7, 15),
      amountPesewas: 2115,
    ),
  ];
}

String _date(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '${months[date.month - 1]} ${date.day}, $hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
}

String _amount(int value, String currency) =>
    '${value < 0 ? '-' : '+'}${riderCurrencySymbol(currency)}${(value.abs() / 100).toStringAsFixed(2)}';

class RiderDeliveryLog extends StatefulWidget {
  const RiderDeliveryLog({
    super.key,
    required this.entries,
    this.now,
    this.onEntryTap,
    this.currency = 'GHS',
  });
  final List<DeliveryLogEntry> entries;
  final DateTime? now;
  final ValueChanged<DeliveryLogEntry>? onEntryTap;
  final String currency;
  @override
  State<RiderDeliveryLog> createState() => _RiderDeliveryLogState();
}

class _WalletTransactionDetails extends StatelessWidget {
  const _WalletTransactionDetails({
    required this.entry,
    required this.currency,
  });
  final DeliveryLogEntry entry;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final withdrawal =
        entry.withdrawalId != null ||
        (entry.reason?.toUpperCase().contains('WITHDRAWAL') ?? false) ||
        entry.title.toLowerCase().contains('withdrawal');
    final reference = entry.withdrawalId ?? entry.transactionId;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          children: [
            RiderPageHeader(
              title: withdrawal ? 'Withdrawal Details' : 'Transaction Details',
              subtitle: withdrawal
                  ? 'Review your withdrawal information.'
                  : 'Review your transaction information.',
              horizontalInset: 18,
              onBack: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F4F8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    entry.reason?.toUpperCase() == 'QUEST_BONUS'
                        ? Icons.emoji_events_outlined
                        : Icons.account_balance_wallet_outlined,
                    color: riderInk,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: const TextStyle(
                            color: riderInk,
                            fontFamily: 'Boing',
                            fontSize: 20,
                          ),
                        ),
                        Text(
                          _date(entry.occurredAt.toLocal()),
                          style: const TextStyle(color: _muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _amount(entry.amountPesewas, currency),
                    style: const TextStyle(
                      color: riderInk,
                      fontFamily: 'Boing',
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFDCE3EB)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    withdrawal
                        ? 'Withdrawal Information'
                        : 'Transaction Information',
                    style: const TextStyle(
                      color: riderInk,
                      fontFamily: 'Boing',
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _transactionRow(
                    Icons.calendar_today_outlined,
                    'Date',
                    _date(entry.occurredAt.toLocal()),
                  ),
                  const Divider(),
                  _transactionRow(
                    Icons.payments_outlined,
                    'Amount',
                    _amount(entry.amountPesewas, currency),
                  ),
                  if (reference != null && reference.isNotEmpty) ...[
                    const Divider(),
                    _transactionRow(
                      Icons.tag,
                      withdrawal
                          ? 'Withdrawal reference'
                          : 'Transaction reference',
                      reference,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transactionRow(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: riderInk),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _muted)),
              Text(value, style: const TextStyle(color: riderInk)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RiderDeliveryLogState extends State<RiderDeliveryLog> {
  _ActivityFilter _activity = _ActivityFilter.all;
  _LogPeriod _period = _LogPeriod.thisMonth;

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final start = _period == _LogPeriod.thisMonth
        ? DateTime(now.year, now.month)
        : DateTime(now.year, now.month - 1);
    final end = _period == _LogPeriod.thisMonth
        ? DateTime(now.year, now.month + 1)
        : DateTime(now.year, now.month);
    final entries =
        widget.entries
            .where(
              (entry) =>
                  (_activity == _ActivityFilter.all ||
                      entry.activity.name == _activity.name) &&
                  (_period == _LogPeriod.allTime ||
                      (!entry.occurredAt.isBefore(start) &&
                          entry.occurredAt.isBefore(end))),
            )
            .toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFD),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RiderPageHeader(
                              title: context.l10n.deliveryLogDeliveryLog,
                              subtitle: context.l10n.deliveryLogARecordOfYourDeliveries,
                              horizontalInset: 18,
                              onBack: () => Navigator.maybePop(context),
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Expanded(
                                  child: _Filter<_ActivityFilter>(
                                    label: context.l10n.deliveryLogActivityFilter,
                                    icon: Icons.filter_list_rounded,
                                    value: _activity,
                                    items: [
                                      RiderDropdownOption(
                                        value: _ActivityFilter.all,
                                        label: context.l10n.deliveryLogAllActivities,
                                      ),
                                      RiderDropdownOption(
                                        value: _ActivityFilter.delivery,
                                        label: context.l10n.deliveryLogDelivery,
                                      ),
                                      RiderDropdownOption(
                                        value: _ActivityFilter.wallet,
                                        label: context.l10n.deliveryLogWallet,
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() => _activity = value);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _Filter<_LogPeriod>(
                                    label: context.l10n.deliveryLogDateFilter,
                                    icon: Icons.calendar_today_outlined,
                                    value: _period,
                                    items: [
                                      RiderDropdownOption(
                                        value: _LogPeriod.thisMonth,
                                        label: context.l10n.deliveryLogThisMonth,
                                      ),
                                      RiderDropdownOption(
                                        value: _LogPeriod.lastMonth,
                                        label: context.l10n.deliveryLogLastMonth,
                                      ),
                                      RiderDropdownOption(
                                        value: _LogPeriod.allTime,
                                        label: context.l10n.deliveryLogAllTime,
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() => _period = value);
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                      Expanded(
                        child: entries.isEmpty
                            ? ListView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 20,
                                ),
                                children: [
                                  Image.asset(
                                    'assets/brand/delivery-log-empty.webp',
                                    height: 190,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    context.l10n.deliveryLogNoActivityForTheseFilters,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: riderInk,
                                      fontFamily: 'Boing',
                                      fontSize: 23,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    context.l10n.deliveryLogWeCouldnTFindAny,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: _muted),
                                  ),
                                  const SizedBox(height: 24),
                                  FilledButton.icon(
                                    onPressed: () => setState(() {
                                      _activity = _ActivityFilter.all;
                                      _period = _LogPeriod.allTime;
                                    }),
                                    icon: const Icon(Icons.refresh),
                                    label: Text(context.l10n.deliveryLogResetFilters),
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    onPressed: () => setState(() {
                                      _activity = _ActivityFilter.all;
                                      _period = _LogPeriod.thisMonth;
                                    }),
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                    ),
                                    label: Text(context.l10n.deliveryLogViewThisMonth),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  0,
                                  18,
                                  24,
                                ),
                                itemCount: entries.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) => _LogCard(
                                  currency: widget.currency,
                                  entry: entries[index],
                                  onTap: () {
                                    final callback = widget.onEntryTap;
                                    if (callback != null) {
                                      callback(entries[index]);
                                      return;
                                    }
                                    if (entries[index].activity ==
                                        LogActivity.delivery) {
                                      final entry = entries[index];
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute<void>(
                                          builder: (_) => RiderDeliveryDetails(
                                            details:
                                                entry.deliveryDetails ??
                                                DeliveryDetails(
                                                  status: entry.title,
                                                  date: _date(entry.occurredAt),
                                                  earnings:
                                                      '${widget.currency} ${(entry.amountPesewas.abs() / 100).toStringAsFixed(2)}',
                                                  totalEarned: _amount(
                                                    entry.amountPesewas,
                                                    widget.currency,
                                                  ),
                                                ),
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            _WalletTransactionDetails(
                                              entry: entries[index],
                                              currency: widget.currency,
                                            ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Filter<T> extends StatelessWidget {
  const _Filter({
    required this.label,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });
  final String label;
  final IconData icon;
  final T value;
  final List<RiderDropdownOption<T>> items;
  final ValueChanged<T?> onChanged;
  @override
  Widget build(BuildContext context) => RiderDropdown<T>(
    label: label,
    icon: icon,
    value: value,
    options: items,
    onChanged: onChanged,
  );
}

class _LogCard extends StatelessWidget {
  const _LogCard({
    required this.entry,
    required this.onTap,
    required this.currency,
  });
  final DeliveryLogEntry entry;
  final String currency;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final credit = entry.amountPesewas >= 0;
    final color = credit ? const Color(0xFF00943B) : const Color(0xFFDC2836);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFDCE4ED)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: credit
                      ? const Color(0xFFE5F6E9)
                      : const Color(0xFFFFE8EA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  credit ? Icons.south_rounded : Icons.north_rounded,
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          color: _muted,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _date(entry.occurredAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: entry.activity == LogActivity.delivery
                      ? const Color(0xFFE0ECF7)
                      : const Color(0xFFFFE8D8),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  entry.activity == LogActivity.delivery
                      ? 'Delivery'
                      : 'Wallet',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _amount(entry.amountPesewas, currency),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(Icons.chevron_right_rounded, color: _muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
