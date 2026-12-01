import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../home/rider_dashboard.dart';
import 'rider_delivery_offer.dart';

class RiderAvailableDeliveries extends StatefulWidget {
  const RiderAvailableDeliveries({
    super.key,
    required this.requests,
    required this.onViewOffer,
    this.onRefresh,
    this.tileLayer,
  });
  final ValueListenable<List<DeliveryRequest>> requests;
  final Future<DeliveryOfferResult?> Function(DeliveryRequest request)
  onViewOffer;
  final Future<void> Function()? onRefresh;
  final Widget? tileLayer;

  @override
  State<RiderAvailableDeliveries> createState() =>
      _RiderAvailableDeliveriesState();
}

class _RiderAvailableDeliveriesState extends State<RiderAvailableDeliveries> {
  final _map = MapController();
  final _sheet = DraggableScrollableController();
  String? _selectedId;
  DeliveryRequest? _selectedObject;
  bool _locationsOnly = false;
  bool _expanded = false;

  @override
  void dispose() {
    _map.dispose();
    _sheet.dispose();
    super.dispose();
  }

  LatLng? _point(double? lat, double? lng) {
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180 ||
        (lat == 0 && lng == 0)) {
      return null;
    }
    return LatLng(lat, lng);
  }

  LatLng? _pickup(DeliveryRequest item) =>
      _point(item.pickupLatitude, item.pickupLongitude);
  LatLng? _dropoff(DeliveryRequest item) =>
      _point(item.dropoffLatitude, item.dropoffLongitude);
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
    final point = _pickup(item) ?? _dropoff(item);
    if (point != null) _map.move(point, 13);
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
          title: 'Could not refresh',
          message: 'Please check your connection and try again.',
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
      title: const Text('Available Deliveries'),
      actions: [
        IconButton(
          tooltip: 'Expand or collapse delivery list',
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
                  : FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCameraFit: CameraFit.coordinates(
                          coordinates: points,
                          padding: const EdgeInsets.fromLTRB(48, 50, 48, 220),
                          maxZoom: 14,
                        ),
                        minZoom: 3,
                        maxZoom: 18,
                      ),
                      children: [
                        widget.tileLayer ??
                            TileLayer(
                              urlTemplate: const String.fromEnvironment(
                                'MAP_TILE_URL',
                                defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              ),
                              userAgentPackageName: 'com.saurimart.rider',
                              maxNativeZoom: 19,
                            ),
                        MarkerLayer(
                          markers: [
                            for (final item in visible) ...[
                              if (_pickup(item) case final point?)
                                Marker(
                                  point: point,
                                  width: 46,
                                  height: 50,
                                  child: _marker(item, pickup: true),
                                ),
                              if (_dropoff(item) case final point?)
                                Marker(
                                  point: point,
                                  width: 40,
                                  height: 45,
                                  child: _marker(item, pickup: false),
                                ),
                            ],
                          ],
                        ),
                      ],
                    ),
            ),
            if (points.isNotEmpty)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Locations are approximate',
                        style: TextStyle(color: riderInk, fontSize: 11),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(color: riderInk, fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (points.isNotEmpty)
              Positioned(
                right: 12,
                top: 50,
                child: IconButton.filled(
                  tooltip: 'Show all delivery locations',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: riderInk,
                  ),
                  onPressed: () => _map.fitCamera(
                    CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.fromLTRB(48, 50, 48, 220),
                      maxZoom: 14,
                    ),
                  ),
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
                                          tooltip: 'Refresh deliveries',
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
                                        const Expanded(
                                          child: Text(
                                            'Showing offers with locations',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF526581),
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () => setState(
                                            () => _locationsOnly = false,
                                          ),
                                          child: const Text('Show all'),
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
                                      color: Color(0xFF526581),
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
              style: const TextStyle(color: Color(0xFF526581)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _marker(DeliveryRequest item, {required bool pickup}) => Tooltip(
    message: '${pickup ? 'Pickup' : 'Drop-off'}: ${item.merchant}',
    child: GestureDetector(
      onTap: () => _select(item),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.location_pin,
            size: _selected(item) ? 46 : 40,
            color: _selected(item) ? riderAccent : riderInk,
          ),
          if (pickup)
            Positioned(
              top: 8,
              child: Icon(item.icon, color: Colors.white, size: 16),
            ),
        ],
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
                  color: const Color(0xFFFFF1E8),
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
                        color: Color(0xFF46566D),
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
                          color: Color(0xFF526581),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () => _view(item),
                        child: const Text('View offer'),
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
