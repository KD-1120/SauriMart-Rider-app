import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/saurimart_navigation.dart';

import '../navigation/delivery_navigation.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import 'rider_delivery_details.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = RiderColors.inkMuted;

enum DeliveryStatus { active, completed, canceled }

String _statusLabel(DeliveryStatus status) => switch (status) {
  DeliveryStatus.active => 'Active',
  DeliveryStatus.completed => 'Completed',
  DeliveryStatus.canceled => 'Cancelled',
};

NavigationPoint? deliveryPoint(Object? lat, Object? lng) {
  final a = double.tryParse(lat?.toString() ?? ''),
      b = double.tryParse(lng?.toString() ?? '');
  if (a == null ||
      b == null ||
      !a.isFinite ||
      !b.isFinite ||
      a.abs() > 90 ||
      b.abs() > 180 ||
      (a == 0 && b == 0)) {
    return null;
  }
  return NavigationPoint(a, b);
}

class DeliveryItem {
  const DeliveryItem({
    required this.id,
    required this.pickup,
    required this.dropoff,
    required this.status,
    this.amount,
    this.date,
    this.details,
    this.serverStatus,
    this.batchId,
    this.pickupPoint,
    this.dropoffPoint,
  });
  final String id;
  final String pickup;
  final String dropoff;
  final DeliveryStatus status;
  final String? amount;
  final String? date;
  final DeliveryDetails? details;
  final String? serverStatus;
  final String? batchId;
  final NavigationPoint? pickupPoint, dropoffPoint;
}

class RiderDeliveries extends StatefulWidget {
  const RiderDeliveries({
    super.key,
    this.deliveries = const [],
    this.onRefresh,
    this.pendingBids = const [],
    this.onProgress,
    this.loadEarnings,
    this.onOpenActiveDelivery,
  });
  final List<DeliveryItem> deliveries;
  final Future<void> Function()? onRefresh;
  final List<Widget> pendingBids;
  final Future<void> Function(DeliveryItem item, String action, String? pin)?
  onProgress;
  final Future<DeliveryEarnings?> Function(String deliveryId)? loadEarnings;
  final ValueChanged<String>? onOpenActiveDelivery;

  @override
  State<RiderDeliveries> createState() => _RiderDeliveriesState();
}

class _RiderDeliveriesState extends State<RiderDeliveries> {
  DeliveryStatus _status = DeliveryStatus.active;
  bool _refreshing = false;

  Future<void> _refresh() async {
    final refresh = widget.onRefresh;
    if (refresh == null) {
      showRiderNotice(
        context,
        message: context.l10n.deliveriesDeliveryUpdatesWillBeAvailable,
      );
      return;
    }
    setState(() => _refreshing = true);
    try {
      await refresh();
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.commonCouldNotRefresh,
          message: context.l10n.deliveriesCouldNotRefreshDeliveriesPlease,
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.deliveries
        .where((item) => item.status == _status)
        .toList();
    final statusName = _statusLabel(_status).toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.commonDeliveries,
          style: TextStyle(
            color: _navy,
            fontSize: 30,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          context.l10n.deliveriesManageYourDeliveryRequestsAnd,
          style: TextStyle(color: _muted, fontSize: 15),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: RiderColors.surfaceCool,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDCE4EF)),
          ),
          child: Row(
            children: [
              for (final status in DeliveryStatus.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: _status == status,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _status = status),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            color: _status == status
                                ? _navy
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _statusLabel(status),
                            style: TextStyle(
                              color: _status == status ? Colors.white : _muted,
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (items.isEmpty) ...[
          const SizedBox(height: 54),
          Image.asset(
            'assets/brand/delivery-empty.webp',
            height: 150,
            width: 190,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 14),
          Text(
            context.l10n.deliveriesNoDeliveries(statusName),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 23,
              fontFamily: 'Boing',
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _status == DeliveryStatus.active
                ? "You don’t have any active bookings right now."
                : 'You don’t have any $statusName deliveries yet.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 16, height: 1.4),
          ),
          const SizedBox(height: 24),
          Center(
            child: OutlinedButton.icon(
              onPressed: _refreshing ? null : _refresh,
              style: OutlinedButton.styleFrom(
                foregroundColor: _orange,
                backgroundColor: const Color(0xFFFAF7F4),
                side: const BorderSide(color: _orange),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
              ),
              icon: _refreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              label: Text(
                _refreshing ? 'Refreshing' : 'Refresh',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 20),
          for (final item in items)
            _DeliveryCard(
              item: item,
              onTap: () {
                if (item.status == DeliveryStatus.active &&
                    widget.onOpenActiveDelivery != null) {
                  widget.onOpenActiveDelivery!(item.id);
                  return;
                }
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (context) => FutureBuilder<DeliveryEarnings?>(
                      future: item.status == DeliveryStatus.completed
                          ? widget.loadEarnings?.call(item.id)
                          : null,
                      builder: (context, snapshot) => RiderDeliveryDetails(
                        onPickupNavigation:
                            item.serverStatus == 'ASSIGNED' &&
                                item.pickupPoint != null
                            ? () => openDeliveryNavigation(
                                context,
                                NavigationDestination(
                                  point: item.pickupPoint!,
                                  label: item.pickup,
                                ),
                                deliveryId: item.id,
                                pickup: true,
                              )
                            : null,
                        onDropoffNavigation:
                            [
                                  'PICKED_UP',
                                  'IN_TRANSIT',
                                ].contains(item.serverStatus) &&
                                item.dropoffPoint != null
                            ? () => openDeliveryNavigation(
                                context,
                                NavigationDestination(
                                  point: item.dropoffPoint!,
                                  label: item.dropoff,
                                ),
                                deliveryId: item.id,
                                pickup: false,
                              )
                            : null,
                        onBatchNavigation:
                            item.batchId != null &&
                                (item.dropoffPoint ?? item.pickupPoint) !=
                                    null &&
                                [
                                  'ASSIGNED',
                                  'PICKED_UP',
                                  'IN_TRANSIT',
                                ].contains(item.serverStatus)
                            ? () => openDeliveryNavigation(
                                context,
                                NavigationDestination(
                                  point: item.dropoffPoint ?? item.pickupPoint!,
                                  label: context.l10n.deliveriesAllBatchStops,
                                ),
                                deliveryId: item.id,
                                pickup: item.serverStatus == 'ASSIGNED',
                                batchId: item.batchId,
                              )
                            : null,
                        progressAction: switch (item.serverStatus) {
                          'ASSIGNED' => 'pickup',
                          'PICKED_UP' => 'transit',
                          'IN_TRANSIT' => 'complete',
                          _ => null,
                        },
                        onProgress: widget.onProgress == null
                            ? null
                            : (action, pin) =>
                                  widget.onProgress!(item, action, pin),
                        batchPickup: item.batchId != null,
                        details: (snapshot.data != null && item.details != null)
                            ? item.details!.withEarnings(snapshot.data!.amount, breakdown: snapshot.data!.breakdown)
                            : item.details ??
                                  DeliveryDetails(
                                    status:
                                        item.status == DeliveryStatus.completed
                                        ? 'Delivery Completed'
                                        : item.status == DeliveryStatus.canceled
                                        ? 'Delivery Canceled'
                                        : 'Active Delivery',
                                    orderId: item.id,
                                    pickup: item.pickup,
                                    dropoff: item.dropoff,
                                    date: item.date,
                                    earnings: item.amount,
                                    totalEarned: item.amount,
                                  ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
        if (widget.pendingBids.isNotEmpty) ...[
          const SizedBox(height: 32),
          Text(
            context.l10n.deliveriesPendingBids,
            style: TextStyle(
              color: _navy,
              fontSize: 20,
              fontFamily: 'Boing',
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...widget.pendingBids,
        ],
      ],
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.item, required this.onTap});
  final VoidCallback onTap;
  final DeliveryItem item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RiderColors.borderBlueGrey),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Delivery #${item.id.length > 8 ? '${item.id.substring(0, 8)}…' : item.id}',
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _statusLabel(item.status),
                    style: TextStyle(
                      color: switch (item.status) {
                        DeliveryStatus.completed => RiderColors.success4,
                        DeliveryStatus.canceled => const Color(0xFFD32F2F),
                        DeliveryStatus.active => _orange,
                      },
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (item.date != null) ...[
                const SizedBox(height: 4),
                Text(
                  _displayDate(context, item.date!),
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              ],
              const Divider(height: 24),
              _stop(Icons.radio_button_checked, _orange, 'Pickup', item.pickup),
              const SizedBox(height: 12),
              _stop(
                Icons.location_on_outlined,
                _navy,
                'Drop-off',
                item.dropoff,
              ),
              if (item.amount != null) ...[
                const Divider(height: 24),
                Text(
                  item.amount!,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w500,
                    fontSize: 17,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  String _displayDate(BuildContext context, String value) {
    final parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) return value;
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(parsed);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(parsed),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '$date · $time';
  }

  Widget _stop(IconData icon, Color color, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
            Text(
              value,
              style: const TextStyle(color: _navy, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    ],
  );
}
