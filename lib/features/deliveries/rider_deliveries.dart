import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import 'rider_delivery_details.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = Color(0xFF526581);

enum DeliveryStatus { active, completed, canceled }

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
}

class RiderDeliveries extends StatefulWidget {
  const RiderDeliveries({
    super.key,
    this.deliveries = const [],
    this.onRefresh,
    this.pendingBids = const [],
    this.onProgress,
  });
  final List<DeliveryItem> deliveries;
  final Future<void> Function()? onRefresh;
  final List<Widget> pendingBids;
  final Future<void> Function(DeliveryItem item, String action, String? pin)?
  onProgress;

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
        message: 'Delivery updates will be available when connected.',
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
          title: 'Could not refresh',
          message: 'Could not refresh deliveries. Please try again.',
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
    final statusName = _status.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Deliveries',
          style: TextStyle(
            color: _navy,
            fontSize: 30,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Manage your delivery requests and history.',
          style: TextStyle(color: _muted, fontSize: 15),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFD),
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
                            '${status.name[0].toUpperCase()}${status.name.substring(1)}',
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
            'No $statusName deliveries',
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
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RiderDeliveryDetails(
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
                    details:
                        item.details ??
                        DeliveryDetails(
                          status: item.status == DeliveryStatus.completed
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
            ),
        ],
        if (widget.pendingBids.isNotEmpty) ...[
          const SizedBox(height: 32),
          const Text(
            'Pending bids',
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
            border: Border.all(color: const Color(0xFFE0E8F1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Delivery #${item.id}',
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F3EF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${item.status.name[0].toUpperCase()}${item.status.name.substring(1)}',
                      style: const TextStyle(
                        color: _orange,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              if (item.date != null) ...[
                const SizedBox(height: 4),
                Text(
                  item.date!,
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
