import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../deliveries/rider_delivery_details.dart';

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
      appBar: AppBar(
        title: Text(withdrawal ? 'Withdrawal Details' : 'Transaction Details'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F4F8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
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
                              title: 'Delivery Log',
                              subtitle: 'A record of your deliveries and transactions.',
                              horizontalInset: 18,
                              onBack: () => Navigator.maybePop(context),
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Expanded(
                                  child: _Filter<_ActivityFilter>(
                                    label: 'Activity filter',
                                    icon: Icons.filter_list_rounded,
                                    value: _activity,
                                    items: const [
                                      RiderDropdownOption(
                                        value: _ActivityFilter.all,
                                        label: 'All Activities',
                                      ),
                                      RiderDropdownOption(
                                        value: _ActivityFilter.delivery,
                                        label: 'Delivery',
                                      ),
                                      RiderDropdownOption(
                                        value: _ActivityFilter.wallet,
                                        label: 'Wallet',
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
                                    label: 'Date filter',
                                    icon: Icons.calendar_today_outlined,
                                    value: _period,
                                    items: const [
                                      RiderDropdownOption(
                                        value: _LogPeriod.thisMonth,
                                        label: 'This Month',
                                      ),
                                      RiderDropdownOption(
                                        value: _LogPeriod.lastMonth,
                                        label: 'Last Month',
                                      ),
                                      RiderDropdownOption(
                                        value: _LogPeriod.allTime,
                                        label: 'All Time',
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
                                  const Text(
                                    'No activity for these filters.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: riderInk,
                                      fontFamily: 'Boing',
                                      fontSize: 23,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'We couldn’t find any deliveries or transactions for the selected filters.',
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
                                    label: const Text('Reset Filters'),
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
                                    label: const Text('View This Month'),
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
