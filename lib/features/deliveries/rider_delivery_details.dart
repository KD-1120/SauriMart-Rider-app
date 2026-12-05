import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/rider_money.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526581);

/// What a completed delivery paid the rider, and how that was reached.
class DeliveryEarnings {
  const DeliveryEarnings(this.amount, {this.breakdown = const []});
  final String amount;

  /// Label and value lines, e.g. ('Platform fee', '−₵1.00').
  final List<(String, String)> breakdown;
}

class DeliveryDetails {
  const DeliveryDetails({
    required this.status,
    this.date,
    this.orderId,
    this.pickup,
    this.dropoff,
    this.deliveryTime,
    this.earnings,
    this.totalEarned,
    this.itemCount,
    this.items = const [],
    this.earningsBreakdown = const [],
  });
  final String status;
  final List<(String, String)> earningsBreakdown;
  final String? date,
      orderId,
      pickup,
      dropoff,
      deliveryTime,
      earnings,
      totalEarned;
  final int? itemCount;
  final List<String> items;

  DeliveryDetails withEarnings(String? value, {List<(String, String)> breakdown = const []}) => DeliveryDetails(
    status: status,
    date: date,
    orderId: orderId,
    pickup: pickup,
    dropoff: dropoff,
    deliveryTime: deliveryTime,
    earnings: value,
    totalEarned: value,
    itemCount: itemCount,
    items: items,
    earningsBreakdown: breakdown,
  );
}

class RiderDeliveryDetails extends StatelessWidget {
  const RiderDeliveryDetails({
    super.key,
    required this.details,
    this.onPickupNavigation,
    this.onDropoffNavigation,
    this.onBatchNavigation,
    this.onGetHelp,
    this.progressAction,
    this.onProgress,
    this.batchPickup = false,
  });
  final DeliveryDetails details;
  final VoidCallback? onPickupNavigation, onDropoffNavigation, onGetHelp;

  /// Multi-stop guidance through every remaining stop of the batch.
  final VoidCallback? onBatchNavigation;
  final String? progressAction;
  final Future<void> Function(String action, String? pin)? onProgress;
  final bool batchPickup;

  Future<void> _advance(BuildContext context) async {
    final action = progressAction;
    final update = onProgress;
    if (action == null || update == null) return;
    var pin = '';
    final success = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool busy = false;
        String? error;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(
              action == 'pickup'
                  ? 'Confirm pickup'
                  : action == 'transit'
                  ? 'Start delivery'
                  : 'Complete delivery',
            ),
            content: action == 'complete'
                ? TextField(
                    onChanged: (value) => pin = value,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    enabled: !busy,
                    decoration: InputDecoration(
                      labelText: context.l10n.deliveryDetailsCustomerPin,
                      errorText: error,
                    ),
                  )
                : Text(
                    error ??
                        (action == 'pickup'
                            ? (batchPickup
                                  ? 'Confirm that you have collected all orders in this batch.'
                                  : 'Confirm that you have collected the order.')
                            : 'Confirm that you are on your way to the customer.'),
                  ),
            actions: [
              TextButton(
                onPressed: busy
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                child: Text(context.l10n.commonCancel),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (action == 'complete' && pin.trim().isEmpty) {
                          setDialogState(
                            () => error = 'Enter the customer PIN.',
                          );
                          return;
                        }
                        setDialogState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await update(
                            action,
                            action == 'complete' ? pin.trim() : null,
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext, true);
                          }
                        } catch (_) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              busy = false;
                              error = 'Could not update the delivery. Check the details and try again.';
                            });
                          }
                        }
                      },
                child: Text(busy ? 'Updating…' : 'Confirm'),
              ),
            ],
          ),
        );
      },
    );
    if (success == true && context.mounted) Navigator.of(context).maybePop();
  }

  void _help(BuildContext context) {
    if (onGetHelp != null) {
      onGetHelp!();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deliveryDetailsGetHelp),
        content: Text(
          context.l10n.deliveryDetailsSupportWillBeAvailableWhen,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final completed = details.status.toLowerCase().contains('complet');
    final canceled = details.status.toLowerCase().contains('cancel');
    final statusColor = completed
        ? const Color(0xFF168541)
        : canceled
        ? const Color(0xFFB5363E)
        : const Color(0xFF23649A);
    final statusBackground = completed
        ? const Color(0xFFE8F5EB)
        : canceled
        ? const Color(0xFFFFEAEB)
        : const Color(0xFFEAF2F8);
    final hasId = details.orderId?.trim().isNotEmpty ?? false;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: riderSurface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  RiderPageHeader(
                    title: context.l10n.deliveryDetailsDeliveryDetails,
                    subtitle: context.l10n.deliveryDetailsReviewYourDeliveryInformation,
                    horizontalInset: 18,
                    onBack: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: statusBackground,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: statusColor,
                          child: Icon(
                            completed
                                ? Icons.check_rounded
                                : canceled
                                ? Icons.close_rounded
                                : Icons.local_shipping_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                details.status,
                                style: const TextStyle(
                                  color: riderInk,
                                  fontFamily: 'Boing',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 17,
                                ),
                              ),
                              if (details.date != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  details.date!,
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (details.totalEarned != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              details.totalEarned!,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: statusColor,
                                fontFamily: 'Boing',
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Panel(
                    child: Row(
                      children: [
                        const _IconTile(
                          icon: Icons.inventory_2_outlined,
                          orange: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            hasId
                                ? 'Order #${details.orderId}'
                                : 'Order number unavailable',
                            style: const TextStyle(
                              color: riderInk,
                              fontFamily: 'Boing',
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        if (hasId)
                          IconButton(
                            tooltip: context.l10n.deliveryDetailsCopyOrderNumber,
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: details.orderId!),
                              );
                              if (context.mounted) {
                                showRiderNotice(
                                  context,
                                  type: RiderNoticeType.success,
                                  title: context.l10n.deliveryDetailsCopied,
                                  message: context.l10n.deliveryDetailsOrderNumberCopied,
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.copy_rounded,
                              color: riderInk,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle('Delivery Information'),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: Icons.storefront_outlined,
                          label: context.l10n.deliveryDetailsPickupLocation,
                          value: details.pickup,
                          onNavigate: details.pickup == null
                              ? null
                              : onPickupNavigation,
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          icon: Icons.location_on_outlined,
                          label: context.l10n.deliveryDetailsDropOffLocation,
                          value: details.dropoff,
                          orange: true,
                          onNavigate: details.dropoff == null
                              ? null
                              : onDropoffNavigation,
                        ),
                        const Divider(height: 1),
                        _InfoRow(
                          icon: Icons.access_time_rounded,
                          label: context.l10n.deliveryDetailsDeliveryTime,
                          value: details.deliveryTime,
                        ),
                        if (onBatchNavigation != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: onBatchNavigation,
                              icon: const Icon(Icons.alt_route),
                              label: Text(
                                context.l10n.deliveryDetailsNavigateAllStopsInThis,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle('Earnings'),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.paid_outlined, color: riderInk),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                context.l10n.deliveryDetailsDeliveryEarnings,
                                style: TextStyle(color: riderInk),
                              ),
                            ),
                            Text(
                              details.earnings ?? 'Not available',
                              style: const TextStyle(
                                color: riderInk,
                                fontFamily: 'Boing',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        for (final (label, value) in details.earningsBreakdown)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 38),
                            child: Row(
                              children: [
                                Expanded(child: Text(label, style: const TextStyle(color: _muted, fontSize: 13))),
                                Text(value, style: const TextStyle(color: _muted, fontSize: 13)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9F4F0),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                color: riderAccent,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  context.l10n.deliveryDetailsTotalEarned,
                                  style: TextStyle(
                                    color: riderInk,
                                    fontFamily: 'Boing',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  details.totalEarned ?? 'Not available',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    color: riderAccentText,
                                    fontFamily: 'Boing',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle('Order Summary'),
                        const SizedBox(height: 10),
                        if (details.items.isNotEmpty)
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const _IconTile(
                              icon: Icons.shopping_bag_outlined,
                            ),
                            title: Text(
                              '${details.itemCount ?? details.items.length} ${(details.itemCount ?? details.items.length) == 1 ? 'item' : 'items'}',
                              style: const TextStyle(color: riderInk),
                            ),
                            children: [
                              for (final item in details.items)
                                ListTile(title: Text(item)),
                            ],
                          )
                        else
                          Row(
                            children: [
                              const _IconTile(
                                icon: Icons.shopping_bag_outlined,
                              ),
                              const SizedBox(width: 14),
                              Text(
                                details.itemCount == null
                                    ? 'Item details unavailable'
                                    : '${details.itemCount} ${details.itemCount == 1 ? 'item' : 'items'}',
                                style: const TextStyle(color: riderInk),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (progressAction != null && onProgress != null) ...[
                    FilledButton(
                      onPressed: () => _advance(context),
                      child: Text(switch (progressAction) {
                        'pickup' => 'Confirm pickup',
                        'transit' => 'Start delivery',
                        _ => 'Complete delivery',
                      }),
                    ),
                    const SizedBox(height: 12),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => _help(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: riderInk,
                      side: const BorderSide(color: riderInk),
                    ),
                    icon: const Icon(Icons.headset_mic_outlined),
                    label: Text(
                      context.l10n.deliveryDetailsGetHelp,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE1E8EF)),
    ),
    child: Material(color: Colors.transparent, child: child),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: riderInk,
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      fontSize: 18,
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, this.orange = false});
  final IconData icon;
  final bool orange;
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: orange ? const Color(0xFFFFF0E5) : const Color(0xFFF0F3F6),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Icon(icon, color: orange ? riderAccentText : riderInk, size: 22),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.value,
    this.orange = false,
    this.onNavigate,
  });
  final IconData icon;
  final String label;
  final String? value;
  final bool orange;
  final VoidCallback? onNavigate;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        _IconTile(icon: icon, orange: orange),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                value?.trim().isNotEmpty == true ? value! : 'Not available',
                style: const TextStyle(color: riderInk, fontSize: 14),
              ),
            ],
          ),
        ),
        if (onNavigate != null)
          IconButton(
            tooltip: context.l10n.deliveryDetailsNavigateTo(label),
            onPressed: onNavigate,
            icon: const Icon(Icons.near_me_outlined, color: Color(0xFF115B9B)),
          ),
      ],
    ),
  );
}

/// Breakdown lines from `GET /rider/wallet/earnings/:id`: what the customer
/// paid, what SauriMart kept, and the trip's distance and time.
List<(String, String)> deliveryEarningsBreakdown(Map<String, dynamic> result, String currency) {
  String money(Object? v, {bool minus = false}) {
    final n = v is num ? v : num.tryParse('$v') ?? 0;
    return formatRiderMinor(((minus ? -n : n) * 100).round(), currency);
  }

  final lines = <(String, String)>[];
  final b = result['breakdown'];
  if (b is Map) {
    lines.add(('Delivery fee', money(b['customer_fee'])));
    if ((b['platform_fee'] as num? ?? 0) > 0) lines.add(('Platform fee', money(b['platform_fee'], minus: true)));
    final rate = ((b['commission_rate'] as num? ?? 0) * 100).round();
    lines.add(('SauriMart commission ($rate%)', money(b['commission'], minus: true)));
  }
  final trip = result['trip'];
  if (trip is Map) {
    final m = trip['distance_m'] as num?, s = trip['duration_s'] as num?;
    if (m != null && m > 0) lines.add(('Distance', '${(m / 1000).toStringAsFixed(1)} km'));
    if (s != null && s > 0) lines.add(('Pickup to drop-off', '${(s / 60).round()} min'));
  }
  return lines;
}
