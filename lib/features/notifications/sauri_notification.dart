import 'package:material_ui/material_ui.dart';

import '../../services/server_clock.dart';
import '../../shared/app_theme.dart';

/// How urgently a notification interrupts the rider.
///
/// [urgent] takes over the screen with the incoming-request overlay, ringtone
/// and vibration. [high] shows a banner that stays until dismissed. [normal]
/// shows a banner that hides itself. [low] only updates the notification
/// center and badge.
enum SauriNotificationPriority { low, normal, high, urgent }

/// Where tapping a notification takes the rider.
enum SauriNotificationDestination {
  deliveryOffer,
  matching,
  deliveryDetails,
  availableRequests,
  transactionDetails,
  payoutDetails,
  chat,
  identityVerification,
  vehicleVerification,
  referrals,
  security,
  weeklySummary,

  /// No dedicated screen: the notification's own details page.
  details,
}

/// The kinds of notification the app presents. One kind can cover several
/// backend `type` values, and each kind has a single visual treatment.
enum SauriNotificationKind {
  deliveryRequest,
  bidSubmitted,
  deliveryAssigned,
  deliveryQueued,
  matchLost,
  deliveryCancelled,
  deliveryUpdate,
  paymentReceived,
  payoutPending,
  payoutCompleted,
  payoutFailed,
  supportReply,
  identityVerified,
  verificationUpdate,
  verificationAction,
  vehicleRejected,
  referralReward,
  securityAlert,
  weeklySummary,
  pickupPrompt,
  overrideApproved,
  overrideRejected,
  geofence,
  general,
}

/// The fixed presentation and behaviour for a [SauriNotificationKind].
class SauriNotificationStyle {
  const SauriNotificationStyle({
    required this.icon,
    required this.accent,
    required this.tint,
    required this.priority,
    required this.destination,
    required this.label,
    this.actionLabel = 'View',
  });

  final IconData icon;

  /// Icon and accent stripe colour.
  final Color accent;

  /// Soft background behind the icon.
  final Color tint;
  final SauriNotificationPriority priority;
  final SauriNotificationDestination destination;

  /// Short category label shown above the title, such as "Delivery request".
  final String label;
  final String actionLabel;
}

const _green = RiderColors.success;
const _greenTint = RiderColors.successSoft;
const _red = RiderColors.danger;
const _redTint = Color(0xFFFDECEA);
const _blue = RiderColors.blue;
const _blueTint = Color(0xFFE8F2F9);
const _orangeTint = RiderColors.accentSoft;
const _slate = RiderColors.inkMuted;
const _slateTint = RiderColors.tintSlate;

const sauriNotificationStyles = <SauriNotificationKind, SauriNotificationStyle>{
  SauriNotificationKind.deliveryRequest: SauriNotificationStyle(
    icon: Icons.delivery_dining_rounded,
    accent: riderAccent,
    tint: _orangeTint,
    priority: SauriNotificationPriority.urgent,
    destination: SauriNotificationDestination.deliveryOffer,
    label: 'New delivery request',
    actionLabel: 'View request',
  ),
  // Renamed from "Delivery accepted": a submitted bid is not an assignment.
  SauriNotificationKind.bidSubmitted: SauriNotificationStyle(
    icon: Icons.hourglass_top_rounded,
    accent: _blue,
    tint: _blueTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.matching,
    label: 'Bid submitted',
    actionLabel: 'View status',
  ),
  SauriNotificationKind.deliveryAssigned: SauriNotificationStyle(
    icon: Icons.check_circle_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Delivery assigned',
    actionLabel: 'View delivery',
  ),
  SauriNotificationKind.deliveryQueued: SauriNotificationStyle(
    icon: Icons.playlist_add_check_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Delivery lined up',
    actionLabel: 'View deliveries',
  ),
  SauriNotificationKind.matchLost: SauriNotificationStyle(
    icon: Icons.person_off_outlined,
    accent: _slate,
    tint: _slateTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.availableRequests,
    label: 'Delivery match lost',
    actionLabel: 'See requests',
  ),
  SauriNotificationKind.deliveryCancelled: SauriNotificationStyle(
    icon: Icons.cancel_outlined,
    accent: _red,
    tint: _redTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Delivery cancelled',
    actionLabel: 'View delivery',
  ),
  SauriNotificationKind.deliveryUpdate: SauriNotificationStyle(
    icon: Icons.route_outlined,
    accent: _blue,
    tint: _blueTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Delivery update',
    actionLabel: 'View delivery',
  ),
  SauriNotificationKind.paymentReceived: SauriNotificationStyle(
    icon: Icons.account_balance_wallet_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.transactionDetails,
    label: 'Payment received',
    actionLabel: 'View wallet',
  ),
  SauriNotificationKind.payoutPending: SauriNotificationStyle(
    icon: Icons.schedule_rounded,
    accent: _blue,
    tint: _blueTint,
    priority: SauriNotificationPriority.low,
    destination: SauriNotificationDestination.transactionDetails,
    label: 'Payout processing',
    actionLabel: 'View wallet',
  ),
  SauriNotificationKind.payoutCompleted: SauriNotificationStyle(
    icon: Icons.payments_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.transactionDetails,
    label: 'Payout completed',
    actionLabel: 'View wallet',
  ),
  SauriNotificationKind.payoutFailed: SauriNotificationStyle(
    icon: Icons.money_off_rounded,
    accent: _red,
    tint: _redTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.payoutDetails,
    label: 'Payout failed',
    actionLabel: 'View payout',
  ),
  SauriNotificationKind.supportReply: SauriNotificationStyle(
    icon: Icons.support_agent_rounded,
    accent: riderInk,
    tint: _slateTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.chat,
    label: 'Support message',
    actionLabel: 'Reply',
  ),
  SauriNotificationKind.identityVerified: SauriNotificationStyle(
    icon: Icons.verified_user_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.identityVerification,
    label: 'Account verified',
    actionLabel: 'View account',
  ),
  SauriNotificationKind.verificationUpdate: SauriNotificationStyle(
    icon: Icons.manage_search_rounded,
    accent: _blue,
    tint: _blueTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.identityVerification,
    label: 'Account verification',
    actionLabel: 'View account',
  ),
  SauriNotificationKind.verificationAction: SauriNotificationStyle(
    icon: Icons.assignment_late_outlined,
    accent: riderAccentText,
    tint: _orangeTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.identityVerification,
    label: 'Verification needs attention',
    actionLabel: 'Review',
  ),
  SauriNotificationKind.vehicleRejected: SauriNotificationStyle(
    icon: Icons.two_wheeler_rounded,
    accent: _red,
    tint: _redTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.vehicleVerification,
    label: 'Vehicle verification',
    actionLabel: 'Update vehicle',
  ),
  SauriNotificationKind.referralReward: SauriNotificationStyle(
    icon: Icons.card_giftcard_rounded,
    accent: riderAccent,
    tint: _orangeTint,
    priority: SauriNotificationPriority.low,
    destination: SauriNotificationDestination.referrals,
    label: 'Referral reward',
    actionLabel: 'View referrals',
  ),
  SauriNotificationKind.securityAlert: SauriNotificationStyle(
    icon: Icons.gpp_maybe_outlined,
    accent: _red,
    tint: _redTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.security,
    label: 'Security alert',
    actionLabel: 'Review',
  ),
  SauriNotificationKind.weeklySummary: SauriNotificationStyle(
    icon: Icons.insights_rounded,
    accent: riderAccent,
    tint: _orangeTint,
    // A Monday recap: never interrupts a ride with a banner.
    priority: SauriNotificationPriority.low,
    destination: SauriNotificationDestination.weeklySummary,
    label: 'Weekly summary',
    actionLabel: 'View summary',
  ),
  SauriNotificationKind.pickupPrompt: SauriNotificationStyle(
    icon: Icons.inventory_2_outlined,
    accent: riderAccentText,
    tint: _orangeTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Confirm pickup',
    actionLabel: 'Open delivery',
  ),
  SauriNotificationKind.overrideApproved: SauriNotificationStyle(
    icon: Icons.verified_rounded,
    accent: _green,
    tint: _greenTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Support approved delivery',
    actionLabel: 'Continue',
  ),
  SauriNotificationKind.overrideRejected: SauriNotificationStyle(
    icon: Icons.gpp_bad_outlined,
    accent: _red,
    tint: _redTint,
    priority: SauriNotificationPriority.high,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Support review',
    actionLabel: 'Open delivery',
  ),
  SauriNotificationKind.geofence: SauriNotificationStyle(
    icon: Icons.place_outlined,
    accent: _blue,
    tint: _blueTint,
    priority: SauriNotificationPriority.low,
    destination: SauriNotificationDestination.deliveryDetails,
    label: 'Delivery update',
    actionLabel: 'Open delivery',
  ),
  SauriNotificationKind.general: SauriNotificationStyle(
    icon: Icons.notifications_rounded,
    accent: riderInk,
    tint: _slateTint,
    priority: SauriNotificationPriority.normal,
    destination: SauriNotificationDestination.details,
    label: 'SauriMart',
  ),
};

/// Maps a backend notification `type` (and its data) to a kind.
///
/// Types come from delivery-service `notifyDriver` call sites. Unknown types
/// fall back to [SauriNotificationKind.general] so a new server event still
/// reaches the rider.
SauriNotificationKind sauriNotificationKind(
  String type, [
  Map<String, String> data = const {},
]) {
  switch (type) {
    case 'delivery_offer':
      return SauriNotificationKind.deliveryRequest;
    case 'bid_submitted':
      return SauriNotificationKind.bidSubmitted;
    case 'delivery_assigned':
    case 'batch_assigned':
      return SauriNotificationKind.deliveryAssigned;
    case 'delivery_queued':
      return SauriNotificationKind.deliveryQueued;
    case 'delivery_revoked':
      return SauriNotificationKind.matchLost;
    case 'delivery_cancelled':
    case 'delivery_failed':
      return SauriNotificationKind.deliveryCancelled;
    case 'batch_extended':
    case 'batch_advanced':
      return SauriNotificationKind.deliveryUpdate;
    case 'payment_received':
    case 'earnings_credited':
      return SauriNotificationKind.paymentReceived;
    case 'withdrawal_pending':
      return SauriNotificationKind.payoutPending;
    case 'withdrawal_completed':
      return SauriNotificationKind.payoutCompleted;
    case 'withdrawal_failed':
      return SauriNotificationKind.payoutFailed;
    case 'chat_reply':
    case 'chat_message':
    case 'ticket_reply':
      return SauriNotificationKind.supportReply;
    case 'kyc_status_changed':
      return switch (data['kyc_status']?.toUpperCase()) {
        'APPROVED' => SauriNotificationKind.identityVerified,
        'REJECTED' ||
        'FLAGGED' ||
        'MORE_INFO_REQUESTED' => SauriNotificationKind.verificationAction,
        _ => SauriNotificationKind.verificationUpdate,
      };
    case 'vehicle_rejected':
      return SauriNotificationKind.vehicleRejected;
    case 'vehicle_status_changed':
      return data['status']?.toUpperCase() == 'REJECTED'
          ? SauriNotificationKind.vehicleRejected
          : SauriNotificationKind.verificationUpdate;
    case 'referral_reward':
      return SauriNotificationKind.referralReward;
    case 'security_alert':
      return SauriNotificationKind.securityAlert;
    case 'weekly_summary':
      return SauriNotificationKind.weeklySummary;
    case 'pickup_confirm_prompt':
      return SauriNotificationKind.pickupPrompt;
    case 'pod_override_approved':
      return SauriNotificationKind.overrideApproved;
    case 'pod_override_rejected':
      return SauriNotificationKind.overrideRejected;
  }
  // The active delivery screen speaks and shows these itself; keep them as
  // quiet history entries rather than banners on top of it.
  if (type.startsWith('geofence_')) return SauriNotificationKind.geofence;
  return SauriNotificationKind.general;
}

/// One notification, from a push message or the server history.
@immutable
class SauriNotification {
  const SauriNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.data = const {},
    this.read = false,
    this.expiresAt,
  });

  /// Parses a `GET /rider/notifications` item.
  static SauriNotification? fromServer(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    final data = _stringMap(json['data']);
    final serverCreated = DateTime.tryParse('${json['created_at']}');
    final created = serverCreated == null
        ? null
        : ServerClock.toDevice(serverCreated);
    return SauriNotification(
      id: id,
      type: _text(json['type']) ?? data['type'] ?? 'info',
      title: _text(json['title']) ?? 'SauriMart',
      body: _text(json['body']) ?? '',
      createdAt: created ?? DateTime.now(),
      data: data,
      read: json['read'] == true,
      expiresAt: _expiry(data, created),
    );
  }

  /// Parses a push message. FCM data values are always strings, and the
  /// backend copies `title` and `body` into the data block. [sentAt] is the
  /// server send time, used only when an offer has no absolute expiry.
  static SauriNotification fromPush({
    required Map<String, dynamic> data,
    String? messageId,
    String? title,
    String? body,
    DateTime? sentAt,
  }) {
    final values = _stringMap(data);
    final id =
        values['notification_id'] ??
        values['event_id'] ??
        messageId ??
        '${values['type']}:${values['delivery_id'] ?? values['message_id'] ?? DateTime.now().microsecondsSinceEpoch}';
    // FCM's send time is on Google's clock: move it onto the device clock so
    // the countdown ring's start and end agree.
    final sent = sentAt == null ? null : ServerClock.toDevice(sentAt);
    final created = sent ?? DateTime.now();
    return SauriNotification(
      id: id,
      type: values['type'] ?? 'info',
      title: title ?? values['title'] ?? 'SauriMart',
      body: body ?? values['body'] ?? '',
      createdAt: created,
      data: values,
      expiresAt: _expiry(values, sent),
    );
  }

  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final Map<String, String> data;
  final bool read;

  /// When the notification stops being actionable (delivery offers). Always
  /// derived from the server, never a fixed client duration.
  final DateTime? expiresAt;

  SauriNotificationKind get kind => sauriNotificationKind(type, data);
  SauriNotificationStyle get style => sauriNotificationStyles[kind]!;
  SauriNotificationPriority get priority => style.priority;
  SauriNotificationDestination get destination => style.destination;

  String? get deliveryId => data['delivery_id'] ?? data['deliveryId'];

  bool isExpired([DateTime? now]) =>
      expiresAt != null && !(now ?? DateTime.now()).isBefore(expiresAt!);

  /// Identity used for duplicate prevention: the same server notification can
  /// arrive as a push, as a tap on that push and in the history list.
  String get dedupeKey => id;

  SauriNotification copyWith({bool? read}) => SauriNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt,
    data: data,
    read: read ?? this.read,
    expiresAt: expiresAt,
  );

  /// Serialised form used as a local-notification payload.
  Map<String, String> toPayload() => {
    ...data,
    'notification_id': id,
    'type': type,
    'title': title,
    'body': body,
    // Back on the server clock: [fromPush] moves it onto the device clock.
    'sent_at': createdAt.add(ServerClock.offset).toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is SauriNotification && other.id == id && other.read == read;

  @override
  int get hashCode => Object.hash(id, read);
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

Map<String, String> _stringMap(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value != null)
        entry.key as String: '${entry.value}',
  };
}

/// Prefers the absolute `expires_at` the server sends with offers. Older
/// servers only send `timeout_secs`, which is applied to the server-side send
/// or creation time rather than the time the device received it.
///
/// Server times are moved onto the device clock ([ServerClock]), so the
/// countdowns stay right on a phone whose clock is fast or slow. [reference]
/// is already on the device clock.
DateTime? _expiry(Map<String, String> data, DateTime? reference) {
  final absolute = DateTime.tryParse(data['expires_at'] ?? '');
  if (absolute != null) return ServerClock.toDevice(absolute);
  final millis = int.tryParse(data['offer_expires_at'] ?? '');
  if (millis != null) {
    return ServerClock.toDevice(DateTime.fromMillisecondsSinceEpoch(millis));
  }
  final seconds = int.tryParse(data['timeout_secs'] ?? '');
  if (seconds != null && seconds > 0 && reference != null) {
    return reference.add(Duration(seconds: seconds));
  }
  return null;
}

/// "Just now", "5 min ago", "Yesterday", "12 Nov".
String sauriNotificationTime(DateTime time, [DateTime? now]) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24 && current.day == time.day) {
    return '${diff.inHours} h ago';
  }
  final yesterday = DateTime(current.year, current.month, current.day - 1);
  if (time.year == yesterday.year &&
      time.month == yesterday.month &&
      time.day == yesterday.day) {
    return 'Yesterday';
  }
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${time.day} ${months[time.month - 1]}';
}
