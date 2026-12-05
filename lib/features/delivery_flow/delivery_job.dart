import 'package:saurimart_navigation/saurimart_navigation.dart';

import '../../services/rider_services.dart';
import '../../shared/rider_money.dart';

/// Where the rider is in one delivery, derived from the server status and the
/// arrival timestamps. Mirrors delivery-service's rider lifecycle.
enum DeliveryStage {
  toPickup,
  atPickup,
  toDropoff,
  atDropoff,
  delivered,
  failed,

  /// Cancelled, or taken back and given to another rider.
  interrupted,
}

/// An item in the order, for the pickup checklist.
class DeliveryOrderItem {
  const DeliveryOrderItem(this.name, this.quantity);
  final String name;
  final int quantity;
}

/// One delivery as the rider sees it while doing it (`GET /rider/deliveries/:id`).
class DeliveryStop {
  const DeliveryStop({
    required this.id,
    required this.status,
    required this.pickupAddress,
    required this.dropoffAddress,
    this.orderNumber,
    this.pickup,
    this.dropoff,
    this.customerName = 'Customer',
    this.customerPhone = '',
    this.pickupContactName,
    this.pickupContactPhone,
    this.items = const [],
    this.earnings,
    this.currency = 'GHS',
    this.batchId,
    this.batchSequence,
    this.arrivedPickupAt,
    this.pickedUpAt,
    this.arrivedDropoffAt,
    this.failureReasonCode,
  });

  static DeliveryStop fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Invalid delivery');
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Delivery id missing');
    }
    String text(Object? v, [String fallback = '']) =>
        v is String && v.trim().isNotEmpty ? v.trim() : fallback;
    NavigationPoint? point(Object? lat, Object? lng) {
      final a = lat is num ? lat.toDouble() : double.tryParse('$lat');
      final b = lng is num ? lng.toDouble() : double.tryParse('$lng');
      if (a == null ||
          b == null ||
          !a.isFinite ||
          !b.isFinite ||
          a.abs() > 90 ||
          b.abs() > 180) {
        return null;
      }
      return NavigationPoint(a, b);
    }

    DateTime? time(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    final customer = json['customer'];
    final pickupContact = json['pickup_contact'];
    final rawItems = json['order_items'];
    final currency = text(json['quoted_currency'], 'GHS');
    return DeliveryStop(
      id: id,
      status: text(json['status'], 'ASSIGNED').toUpperCase(),
      orderNumber: text(json['order_number']).isEmpty
          ? null
          : text(json['order_number']),
      pickupAddress: text(json['pickup_address'], 'Pickup'),
      dropoffAddress: text(json['delivery_address'], 'Drop-off'),
      pickup: point(json['pickup_latitude'], json['pickup_longitude']),
      dropoff: point(json['delivery_latitude'], json['delivery_longitude']),
      customerName: customer is Map
          ? text(customer['name'], 'Customer')
          : 'Customer',
      customerPhone: customer is Map ? text(customer['phone']) : '',
      pickupContactName:
          pickupContact is Map && text(pickupContact['name']).isNotEmpty
          ? text(pickupContact['name'])
          : null,
      pickupContactPhone:
          pickupContact is Map && text(pickupContact['phone']).isNotEmpty
          ? text(pickupContact['phone'])
          : null,
      items: [
        if (rawItems is List)
          for (final item in rawItems)
            if (item is Map &&
                item['name'] is String &&
                (item['name'] as String).trim().isNotEmpty)
              DeliveryOrderItem(
                (item['name'] as String).trim(),
                item['quantity'] is int && (item['quantity'] as int) > 0
                    ? item['quantity'] as int
                    : 1,
              ),
      ],
      earnings: _serverEarnings(json['rider_earning']),
      currency: currency,
      batchId: text(json['batch_id']).isEmpty ? null : text(json['batch_id']),
      batchSequence: (json['batch_sequence'] as num?)?.toInt(),
      arrivedPickupAt: time(json['arrived_pickup_at']),
      pickedUpAt: time(json['picked_up_at']),
      arrivedDropoffAt: time(json['arrived_dropoff_at']),
      failureReasonCode: text(json['failure_reason_code']).isEmpty
          ? null
          : text(json['failure_reason_code']),
    );
  }

  final String id;
  final String status;
  final String? orderNumber;
  final String pickupAddress, dropoffAddress;
  final NavigationPoint? pickup, dropoff;
  final String customerName, customerPhone;
  final String? pickupContactName, pickupContactPhone;
  final List<DeliveryOrderItem> items;

  /// Rider's earning in major units, when the quote allows computing it.
  final double? earnings;
  final String currency;
  final String? batchId;
  final int? batchSequence;
  final DateTime? arrivedPickupAt, pickedUpAt, arrivedDropoffAt;
  final String? failureReasonCode;

  /// Only server-confirmed delivery details; never includes handover codes.
  Map<String, dynamic> toRecoveryJson() => {
    'id': id, 'status': status, 'order_number': orderNumber,
    'pickup_address': pickupAddress, 'delivery_address': dropoffAddress,
    'pickup_latitude': pickup?.latitude, 'pickup_longitude': pickup?.longitude,
    'delivery_latitude': dropoff?.latitude, 'delivery_longitude': dropoff?.longitude,
    'customer': {'name': customerName, 'phone': customerPhone},
    'pickup_contact': {'name': pickupContactName, 'phone': pickupContactPhone},
    'order_items': [for (final item in items) {'name': item.name, 'quantity': item.quantity}],
    'rider_earning': earnings, 'quoted_currency': currency,
    'batch_id': batchId, 'batch_sequence': batchSequence,
    'arrived_pickup_at': arrivedPickupAt?.toUtc().toIso8601String(),
    'picked_up_at': pickedUpAt?.toUtc().toIso8601String(),
    'arrived_dropoff_at': arrivedDropoffAt?.toUtc().toIso8601String(),
    'failure_reason_code': failureReasonCode,
  };

  DeliveryStage get stage => switch (status) {
    'ASSIGNED' =>
      arrivedPickupAt == null ? DeliveryStage.toPickup : DeliveryStage.atPickup,
    'PICKED_UP' || 'IN_TRANSIT' =>
      arrivedDropoffAt == null
          ? DeliveryStage.toDropoff
          : DeliveryStage.atDropoff,
    'DELIVERED' => DeliveryStage.delivered,
    'FAILED' => DeliveryStage.failed,
    _ => DeliveryStage.interrupted,
  };

  bool get active => const {
    DeliveryStage.toPickup,
    DeliveryStage.atPickup,
    DeliveryStage.toDropoff,
    DeliveryStage.atDropoff,
  }.contains(stage);

  String get label => orderNumber == null ? 'Delivery' : 'Order $orderNumber';

  String? get earningsText => earnings == null
      ? null
      : '${riderCurrencySymbol(currency)}${earnings!.toStringAsFixed(2)}';
}

/// The service owns pricing and commission; never invent earnings from a quote.
double? _serverEarnings(Object? value) {
  final amount = value is num ? value.toDouble() : double.tryParse('$value');
  return amount != null && amount.isFinite && amount >= 0 ? amount : null;
}

/// What the rider is working on: one delivery, or a batch sharing one pickup.
class DeliveryJob {
  DeliveryJob(List<DeliveryStop> stops, {this.batchId})
    : stops = List.unmodifiable(
        [...stops]..sort(
          (a, b) => (a.batchSequence ?? 0).compareTo(b.batchSequence ?? 0),
        ),
      );

  final List<DeliveryStop> stops;
  final String? batchId;

  bool get isBatch => batchId != null && stops.length > 1;

  /// The stop to act on now: the first one still in progress.
  DeliveryStop? get current {
    for (final stop in stops) {
      if (stop.active) return stop;
    }
    return null;
  }

  int get completedCount =>
      stops.where((s) => s.stage == DeliveryStage.delivered).length;

  /// Every stop finished (delivered or failed) with none interrupted.
  bool get finished => current == null;

  DeliveryJob replace(DeliveryStop stop) => DeliveryJob([
    for (final s in stops) s.id == stop.id ? stop : s,
  ], batchId: batchId);
}

/// Server thresholds for geofences, proximity and the no-show timer
/// (`GET /rider/delivery-config`). Defaults match delivery-service.
class DeliveryFlowConfig {
  const DeliveryFlowConfig({
    this.proximityRadiusM = 150,
    this.maxAccuracyAllowanceM = 100,
    this.customerWaitMins = 10,
    this.approachingDistanceM = 1000,
    this.arrivalDistanceM = 100,
    this.etaThresholdMins = 5,
  });

  static DeliveryFlowConfig fromJson(Object? json) {
    if (json is! Map) return const DeliveryFlowConfig();
    double n(String key, double fallback) {
      final v = json[key];
      return v is num && v > 0 ? v.toDouble() : fallback;
    }

    return DeliveryFlowConfig(
      proximityRadiusM: n('proximity_radius_m', 150),
      maxAccuracyAllowanceM: n('max_accuracy_allowance_m', 100),
      customerWaitMins: n('customer_wait_mins', 10),
      approachingDistanceM: n('approaching_distance_m', 1000),
      arrivalDistanceM: n('arrival_distance_m', 100),
      etaThresholdMins: n('eta_threshold_mins', 5),
    );
  }

  final double proximityRadiusM, maxAccuracyAllowanceM, customerWaitMins;
  final double approachingDistanceM, arrivalDistanceM, etaThresholdMins;

  /// Mirrors the server's allowance so the app enables actions it will accept.
  double allowedDistance(double accuracy) =>
      proximityRadiusM +
      (accuracy < 0
          ? 0
          : (accuracy > maxAccuracyAllowanceM
                ? maxAccuracyAllowanceM
                : accuracy));
}

/// No-show timer and contact evidence (`GET /rider/deliveries/:id/wait-status`).
class WaitStatus {
  const WaitStatus({
    this.waitUntil,
    this.contactAttempts = 0,
    this.canReportNoShow = false,
  });

  static WaitStatus fromJson(Object? json) {
    if (json is! Map) return const WaitStatus();
    return WaitStatus(
      waitUntil: json['wait_until'] is String
          ? DateTime.tryParse(json['wait_until'] as String)?.toLocal()
          : null,
      contactAttempts: (json['contact_attempts'] as num?)?.toInt() ?? 0,
      canReportNoShow: json['can_report_no_show'] == true,
    );
  }

  final DateTime? waitUntil;
  final int contactAttempts;
  final bool canReportNoShow;

  Duration remaining([DateTime? now]) {
    if (waitUntil == null) return Duration.zero;
    final left = waitUntil!.difference(now ?? DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }
}

enum OverrideStatus { none, pending, approved, rejected }

/// A request for support to complete the delivery without the code.
class CodeOverride {
  const CodeOverride({this.status = OverrideStatus.none, this.decisionNote});

  static CodeOverride fromJson(Object? json) {
    if (json is! Map) return const CodeOverride();
    return CodeOverride(
      status: switch ('${json['status']}'.toUpperCase()) {
        'PENDING' => OverrideStatus.pending,
        'APPROVED' => OverrideStatus.approved,
        'REJECTED' => OverrideStatus.rejected,
        // Closed because the delivery was cancelled, failed or reassigned
        // first; the delivery screen shows that outcome instead.
        'CANCELLED' => OverrideStatus.none,
        _ => OverrideStatus.none,
      },
      decisionNote: json['decision_note'] is String
          ? json['decision_note'] as String
          : null,
    );
  }

  final OverrideStatus status;
  final String? decisionNote;
}

/// A lifecycle action refused by the server with a reason the rider can act on.
class DeliveryActionException implements Exception {
  DeliveryActionException(this.code, this.message, {this.details = const {}});

  /// Maps a coded API error to rider-facing text.
  static DeliveryActionException? fromApi(Object error) {
    if (error is! RiderApiException || error.code == null) return null;
    final d = error.details ?? const <String, dynamic>{};
    String distance(Object? m) {
      final v = (m as num?)?.round();
      if (v == null) return 'too far';
      return v >= 1000 ? '${(v / 1000).toStringAsFixed(1)} km' : '$v m';
    }

    final message = switch (error.code) {
      'TOO_FAR' =>
        'You are ${distance(d['distance_m'])} away. Move within ${distance(d['allowed_m'])} and try again.',
      'LOCATION_UNAVAILABLE' =>
        'We couldn’t confirm your location. Turn on location and try again.',
      'INVALID_PIN' =>
        d['attempts_remaining'] is num
            ? 'That code isn’t right. ${d['attempts_remaining']} attempt${d['attempts_remaining'] == 1 ? '' : 's'} left.'
            : 'That code isn’t right. Check it with the customer.',
      'PIN_LOCKED' =>
        'Too many wrong codes. Try again in ${_minutes(d['retry_after_s'])}.',
      'PIN_REQUIRED' => 'Enter the delivery code from the customer.',
      'PIN_MISSING' =>
        'This delivery has no code. Contact support to complete it.',
      'WAIT_NOT_ELAPSED' => 'Please wait for the customer a little longer.',
      'CONTACT_REQUIRED' => 'Call or message the customer first.',
      'ARRIVAL_REQUIRED' => 'Mark that you’ve arrived first.',
      'CHAT_CLOSED' => 'This delivery has ended, so chat is closed.',
      'INVALID_STATE' => 'This delivery has changed. Refreshing…',
      _ => 'Something went wrong. Please try again.',
    };
    return DeliveryActionException(error.code!, message, details: d);
  }

  static String _minutes(Object? seconds) {
    final s = (seconds as num?)?.toInt() ?? 300;
    if (s < 60) return '$s seconds';
    final m = (s / 60).ceil();
    return '$m minute${m == 1 ? '' : 's'}';
  }

  final String code;
  final String message;
  final Map<String, dynamic> details;

  @override
  String toString() => message;
}
