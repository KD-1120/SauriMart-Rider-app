import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/sauri_map.dart';
import '../home/rider_dashboard.dart';
import 'rider_delivery_offer.dart';
import '../../l10n/l10n.dart';

class RiderAvailableDeliveries extends StatefulWidget {
  const RiderAvailableDeliveries({
    super.key,
    required this.requests,
    required this.onViewOffer,
    this.onRefresh,
  });
  final ValueListenable<List<DeliveryRequest>> requests;
  final Future<DeliveryOfferResult?> Function(DeliveryRequest request)
  onViewOffer;
  final Future<void> Function()? onRefresh;

  @override
  State<RiderAvailableDeliveries> createState() =>
      _RiderAvailableDeliveriesState();
}

class _RiderAvailableDeliveriesState extends State<RiderAvailableDeliveries> {
  final _sheet = DraggableScrollableController();
  String? _selectedId;
  DeliveryRequest? _selectedObject;
  bool _locationsOnly = false;
  bool _expanded = false;

  /// In low-data mode the map loads only when the rider asks for it.
  bool _showMap = !LowDataMode.on;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  (double, double)? _point(double? lat, double? lng) {
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180 ||
        (lat == 0 && lng == 0)) {
      return null;
    }
    return (lat, lng);
  }

  (double, double)? _pickup(DeliveryRequest item) =>
      _point(item.pickupLatitude, item.pickupLongitude);
  (double, double)? _dropoff(DeliveryRequest item) =>
      _point(item.dropoffLatitude, item.dropoffLongitude);

  /// Pins for the offers on the map; a selected offer shows only its own
  /// pickup and drop-off, so the camera fits that trip.
  List<SauriMapPin> _pins(List<DeliveryRequest> visible) {
    final selected = [for (final item in visible) if (_selected(item)) item];
    final shown = selected.isEmpty ? visible : selected;
    return [
      for (var i = 0; i < shown.length; i++) ...[
        if (_pickup(shown[i]) case final p?)
          SauriMapPin(
            id: 'p:${shown[i].id ?? i}',
            latitude: p.$1,
            longitude: p.$2,
            kind: SauriPinKind.pickup,
            title: context.l10n.availableDeliveriesPickup(shown[i].merchant),
          ),
        if (_dropoff(shown[i]) case final d?)
          SauriMapPin(
            id: 'd:${shown[i].id ?? i}',
            latitude: d.$1,
            longitude: d.$2,
            kind: SauriPinKind.dropoff,
            title: context.l10n.availableDeliveriesDropOff(shown[i].merchant),
          ),
      ],
    ];
  }

  void _pinTapped(String pinId, List<DeliveryRequest> visible) {
    final key = pinId.substring(2);
    for (var i = 0; i < visible.length; i++) {
      if ((visible[i].id ?? '$i') == key) {
        _select(visible[i]);
        return;
      }
    }
  }
  bool _hasLocation(DeliveryRequest item) =>
      _pickup(item) != null || _dropoff(item) != null;
  bool _selected(DeliveryRequest item) => item.id != null
      ? item.id == _selectedId
      : identical(item, _selectedObject);

  void _select(DeliveryRequest item) {
    setState(() {
      _selectedId = item.id;
      _selectedObject = item;
    });
  }

  Future<void> _view(DeliveryRequest request) async {
    final result = await widget.onViewOffer(request);
    if (mounted && result == DeliveryOfferResult.assigned) {
      Navigator.pop(context);
    }
  }

  Future<void> _refresh() async {
    if (widget.onRefresh == null) return;
    try {
      await widget.onRefresh!();
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.commonCouldNotRefresh,
          message: context.l10n.commonPleaseCheckYourConnectionAnd,
        );
      }
    }
  }

  void _toggleSheet() {
    if (!_sheet.isAttached) return;
    final expand = _sheet.size < 0.6;
    _sheet.animateTo(
      expand ? 0.9 : 0.18,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: riderSurface,
      title: Text(context.l10n.availableDeliveriesAvailableDeliveries),
      actions: [
        IconButton(
          tooltip: context.l10n.availableDeliveriesExpandOrCollapseDeliveryList,
          onPressed: _toggleSheet,
          icon: const Icon(Icons.format_list_bulleted),
        ),
        IconButton(
          tooltip: _locationsOnly
              ? 'Show all deliveries'
              : 'Show deliveries with map locations',
          onPressed: () => setState(() => _locationsOnly = !_locationsOnly),
          icon: Icon(_locationsOnly ? Icons.filter_alt : Icons.tune),
        ),
      ],
    ),
    body: ValueListenableBuilder<List<DeliveryRequest>>(
      valueListenable: widget.requests,
      builder: (context, requests, _) {
        final visible = _locationsOnly
            ? requests.where(_hasLocation).toList()
            : requests;
        final points = [
          for (final item in visible) ...[?_pickup(item), ?_dropoff(item)],
        ];
        return Stack(
          children: [
            Positioned.fill(
              child: points.isEmpty
                  ? _mapUnavailable(requests.isEmpty)
                  : !_showMap
                  ? _mapDeferred()
                  // Google Maps (same SDK and key as in-app navigation); it
                  // draws its own attribution.
                  : SauriMap(
                      pins: _pins(visible),
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.sizeOf(context).height * 0.46,
                        top: 50,
                      ),
                      onPinTap: (id) => _pinTapped(id, visible),
                    ),
            ),
            if (points.isNotEmpty)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    context.l10n.availableDeliveriesLocationsAreApproximate,
                    style: TextStyle(color: riderInk, fontSize: 11),
                  ),
                ),
              ),
            if (points.isNotEmpty)
              Positioned(
                right: 12,
                top: 8,
                child: IconButton.filled(
                  tooltip: context.l10n.availableDeliveriesShowAllDeliveryLocations,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: riderInk,
                  ),
                  onPressed: () => setState(() {
                    _selectedId = null;
                    _selectedObject = null;
                  }),
                  icon: const Icon(Icons.center_focus_strong),
                ),
              ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: 0.46,
              minChildSize: 0.18,
              maxChildSize: 0.9,
              snap: true,
              snapSizes: const [0.46],
              builder: (context, scrollController) =>
                  NotificationListener<DraggableScrollableNotification>(
                    onNotification: (notification) {
                      final expanded = notification.extent >= 0.6;
                      if (_expanded != expanded) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _expanded = expanded);
                        });
                      }
                      return false;
                    },
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      child: CustomScrollView(
                        controller: scrollController,
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: IconButton(
                                    tooltip: _expanded
                                        ? 'Collapse delivery list'
                                        : 'Expand delivery list',
                                    onPressed: _toggleSheet,
                                    icon: Container(
                                      width: 40,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFB5BEC8),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    0,
                                    18,
                                    12,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${visible.length} available ${visible.length == 1 ? 'delivery' : 'deliveries'}',
                                          style: const TextStyle(
                                            fontFamily: 'Boing',
                                            fontSize: 20,
                                            color: riderInk,
                                          ),
                                        ),
                                      ),
                                      if (widget.onRefresh != null)
                                        IconButton(
                                          onPressed: _refresh,
                                          tooltip: context.l10n.availableDeliveriesRefreshDeliveries,
                                          icon: const Icon(
                                            Icons.refresh,
                                            color: riderInk,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (_locationsOnly)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      18,
                                      0,
                                      18,
                                      10,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            context.l10n.availableDeliveriesShowingOffersWithLocations,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: RiderColors.inkMuted,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () => setState(
                                            () => _locationsOnly = false,
                                          ),
                                          child: Text(context.l10n.availableDeliveriesShowAll),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (visible.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    _locationsOnly
                                        ? 'No deliveries have map locations yet.'
                                        : 'No available deliveries right now.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: RiderColors.inkMuted,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                              sliver: SliverList.separated(
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, index) =>
                                    _card(visible[index]),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ),
          ],
        );
      },
    ),
  );

  Widget _mapDeferred() => ColoredBox(
    color: const Color(0xFFEAF0F4),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 140),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.data_saver_on_outlined, size: 44, color: Color(0xFF8196A9)),
            const SizedBox(height: 8),
            Text(context.l10n.availableDeliveriesLowDataModeIsOn, style: TextStyle(color: RiderColors.inkMuted)),
            TextButton(onPressed: () => setState(() => _showMap = true), child: Text(context.l10n.availableDeliveriesShowMap)),
          ],
        ),
      ),
    ),
  );

  Widget _mapUnavailable(bool empty) => ColoredBox(
    color: const Color(0xFFEAF0F4),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 140),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.map_outlined, size: 50, color: Color(0xFF8196A9)),
            const SizedBox(height: 10),
            Text(
              empty
                  ? 'No locations to show yet.'
                  : 'Map locations aren’t available for these offers.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RiderColors.inkMuted),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _card(DeliveryRequest item) {
    final selected = _selected(item);
    final amount = double.tryParse(item.amount);
    final hasDuration =
        item.duration.isNotEmpty &&
        item.duration.toLowerCase() != 'unavailable';
    final hasDistance =
        item.distance.isNotEmpty &&
        item.distance.toLowerCase() != 'unavailable';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: selected ? riderAccent : riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () => _select(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: RiderColors.accentSoft2,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: riderAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.merchant,
                            style: const TextStyle(
                              fontFamily: 'Boing',
                              fontSize: 16,
                              color: riderInk,
                            ),
                          ),
                        ),
                        if (amount != null)
                          Text(
                            '${riderCurrencySymbol(item.currency)}${item.amount}',
                            style: const TextStyle(color: riderInk),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.pickup} → ${item.dropoff}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: RiderColors.inkSecondary,
                      ),
                    ),
                    if (hasDuration || hasDistance) ...[
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (hasDuration) '~ ${item.duration}',
                          if (hasDistance) item.distance,
                        ].join('   |   '),
                        style: const TextStyle(
                          fontSize: 12,
                          color: RiderColors.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () => _view(item),
                        child: Text(context.l10n.availableDeliveriesViewOffer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
