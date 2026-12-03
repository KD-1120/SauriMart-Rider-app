import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/rider_services.dart';
import '../settings/rider_settings.dart';
import 'sauri_notification.dart';
import 'sauri_notification_alerts.dart';
import 'sauri_notification_inbox.dart';

/// Opens the screen for a notification. Registered by the signed-in home
/// shell, which owns the navigation state. Returns false when it could not
/// handle the destination (the hub then shows the details page).
typedef SauriNotificationRouteHandler =
    Future<bool> Function(SauriNotification notification);

/// Shows a notification's details page. Registered by the app root.
typedef SauriNotificationDetailsOpener =
    void Function(SauriNotification notification);

/// Server storage for the rider's notification preferences.
abstract class SauriPreferencesGateway {
  Future<NotificationPreferences> load();

  /// Saves and returns the preferences as stored.
  Future<NotificationPreferences> save(NotificationPreferences value);
}

/// delivery-service `rider/notifications/preferences`.
class ServerPreferencesGateway implements SauriPreferencesGateway {
  ServerPreferencesGateway(this.session);
  final RiderSession session;
  static const _path = '/rider/notifications/preferences';

  @override
  Future<NotificationPreferences> load() async =>
      _parse(await session.get(_path));

  @override
  Future<NotificationPreferences> save(NotificationPreferences value) async =>
      _parse(
        await session.request(
          'PATCH',
          _path,
          body: {
            'delivery_requests': value.deliveryRequests,
            'delivery_updates': value.deliveryUpdates,
            'earnings': value.earnings,
            'email': value.email,
            'sms': value.sms,
          },
        ),
        fallback: value,
      );

  static NotificationPreferences _parse(
    Object? body, {
    NotificationPreferences fallback = const NotificationPreferences(),
  }) {
    if (body is! Map) return fallback;
    bool flag(String key, bool otherwise) =>
        body[key] is bool ? body[key] as bool : otherwise;
    return NotificationPreferences(
      deliveryRequests: flag('delivery_requests', fallback.deliveryRequests),
      deliveryUpdates: flag('delivery_updates', fallback.deliveryUpdates),
      earnings: flag('earnings', fallback.earnings),
      email: flag('email', fallback.email),
      sms: flag('sms', fallback.sms),
    );
  }
}

/// Central coordinator for notifications inside the app.
///
/// Every source (FCM foreground, FCM tap, local-notification tap, history)
/// goes through here, so duplicate prevention, preferences and routing behave
/// the same everywhere. Widgets listen to it to draw banners and the
/// incoming-request overlay.
class SauriNotificationHub extends ChangeNotifier {
  SauriNotificationHub({
    SauriNotificationInbox? inbox,
    SauriAlertPlayer? alerts,
    DateTime Function()? clock,
  }) : inbox = inbox ?? SauriNotificationInbox(),
       alerts = alerts ?? const SilentAlertPlayer(),
       _clock = clock ?? DateTime.now;

  /// App-wide instance. [main] replaces its alert player with the ringtone.
  static SauriNotificationHub instance = SauriNotificationHub();

  final SauriNotificationInbox inbox;
  SauriAlertPlayer alerts;
  final DateTime Function() _clock;

  NotificationPreferences _preferences = const NotificationPreferences();
  NotificationPreferences get preferences => _preferences;

  final List<SauriNotification> _banners = [];
  SauriNotification? _incoming;
  SauriNotificationRouteHandler? _router;
  SauriNotificationDetailsOpener? _detailsOpener;
  SauriNotification? _pendingOpen;

  /// Banners waiting to be shown, newest first. The host shows the first and
  /// summarises the rest as a stack.
  List<SauriNotification> get banners => List.unmodifiable(_banners);

  /// The delivery request currently shown in the full overlay, if any.
  SauriNotification? get incoming => _incoming;

  final _received = StreamController<SauriNotification>.broadcast();

  /// Every new foreground notification, after duplicate filtering. The home
  /// shell listens to refresh the data a notification refers to.
  Stream<SauriNotification> get received => _received.stream;

  /// Called for a notification received while the app is in the foreground.
  /// Returns false for a duplicate.
  bool receive(SauriNotification notification) {
    if (!inbox.ingest(notification)) return false;
    _received.add(notification);
    if (!_wants(notification)) return true;
    switch (notification.priority) {
      case SauriNotificationPriority.urgent:
        if (notification.isExpired(_clock())) return true;
        // A newer request takes the overlay; a still-open earlier one moves
        // into the banner stack with its own countdown.
        final previous = _incoming;
        if (previous != null && !previous.isExpired(_clock())) {
          _banners.insert(0, previous);
        }
        _incoming = notification;
        unawaited(alerts.startDeliveryAlert(until: notification.expiresAt));
      case SauriNotificationPriority.high:
      case SauriNotificationPriority.normal:
        _banners.removeWhere((item) => item.id == notification.id);
        _banners.insert(0, notification);
        if (_banners.length > 5) _banners.removeLast();
      case SauriNotificationPriority.low:
        break;
    }
    notifyListeners();
    return true;
  }

  /// Whether the rider's in-app preferences allow presenting this kind.
  /// Disabled kinds still reach the notification center.
  bool _wants(SauriNotification notification) => switch (notification.kind) {
    SauriNotificationKind.deliveryRequest => _preferences.deliveryRequests,
    SauriNotificationKind.bidSubmitted ||
    SauriNotificationKind.deliveryAssigned ||
    SauriNotificationKind.deliveryQueued ||
    SauriNotificationKind.matchLost ||
    SauriNotificationKind.deliveryCancelled ||
    SauriNotificationKind.deliveryUpdate => _preferences.deliveryUpdates,
    SauriNotificationKind.paymentReceived ||
    SauriNotificationKind.payoutPending ||
    SauriNotificationKind.payoutCompleted ||
    SauriNotificationKind.payoutFailed ||
    SauriNotificationKind.weeklySummary => _preferences.earnings,
    _ => true,
  };

  void dismissBanner(String id) {
    final before = _banners.length;
    _banners.removeWhere((item) => item.id == id);
    if (_banners.length != before) notifyListeners();
  }

  void dismissAllBanners() {
    if (_banners.isEmpty) return;
    _banners.clear();
    notifyListeners();
  }

  /// Closes the incoming-request overlay and silences the ringtone.
  void dismissIncoming() {
    unawaited(alerts.stop());
    if (_incoming == null) return;
    final id = _incoming!.id;
    _incoming = null;
    _banners.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  /// Opens a notification's destination: banner taps, system-notification
  /// taps (background and terminated) and notification-center taps.
  Future<void> open(SauriNotification notification) async {
    inbox.markHandled(notification.dedupeKey);
    unawaited(inbox.markRead(notification.id));
    dismissBanner(notification.id);
    if (_incoming?.id == notification.id) dismissIncoming();
    final router = _router;
    if (router == null) {
      // Cold start from a tap: the home shell has not mounted yet.
      _pendingOpen = notification;
      return;
    }
    var handled = false;
    try {
      handled = await router(notification);
    } catch (_) {
      handled = false;
    }
    if (!handled) _detailsOpener?.call(notification);
  }

  /// Registers the signed-in shell's router and replays a tap that launched
  /// the app before it was ready.
  void attachRouter(SauriNotificationRouteHandler router) {
    _router = router;
    final pending = _pendingOpen;
    _pendingOpen = null;
    if (pending != null) {
      scheduleMicrotask(() => unawaited(open(pending)));
    }
  }

  void detachRouter(SauriNotificationRouteHandler router) {
    if (identical(_router, router)) _router = null;
  }

  void attachDetailsOpener(SauriNotificationDetailsOpener opener) =>
      _detailsOpener = opener;

  /// Signs the rider out of notifications.
  void reset() {
    unawaited(alerts.stop());
    _banners.clear();
    _incoming = null;
    _pendingOpen = null;
    inbox.reset();
    // The next rider starts from defaults, not this rider's switches.
    _prefsGateway = null;
    _preferences = const NotificationPreferences();
    unawaited(_cachePreferences(_preferences));
    notifyListeners();
  }

  // Preferences live on the server (so they follow the rider across devices
  // and gate email/SMS there) and are cached on the device for a fast start.
  // Push-related switches control in-app banners and the foreground ringtone;
  // system notifications while the app is closed follow device settings.
  static const _prefsKey = 'sauri_notification_preferences';
  SauriPreferencesGateway? _prefsGateway;

  /// Loads the signed-in rider's preferences from the server. A server
  /// without the endpoint leaves the cached values in place.
  Future<void> connectPreferences(SauriPreferencesGateway gateway) async {
    _prefsGateway = gateway;
    try {
      final loaded = await gateway.load();
      if (!identical(gateway, _prefsGateway)) return;
      _preferences = loaded;
      notifyListeners();
      await _cachePreferences(loaded);
    } catch (_) {
      // Keep the cached preferences.
    }
  }

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final values = prefs.getStringList(_prefsKey);
      if (values == null) return;
      _preferences = NotificationPreferences(
        deliveryRequests: values.contains('deliveryRequests'),
        deliveryUpdates: values.contains('deliveryUpdates'),
        earnings: values.contains('earnings'),
        email: values.contains('email'),
        sms: values.contains('sms'),
      );
      notifyListeners();
    } catch (_) {
      // Defaults apply.
    }
  }

  /// Applies [value] immediately and saves it to the server. If the save
  /// fails the previous preferences are restored and the error is rethrown.
  Future<void> updatePreferences(NotificationPreferences value) async {
    final previous = _preferences;
    _preferences = value;
    notifyListeners();
    final gateway = _prefsGateway;
    if (gateway != null) {
      try {
        final saved = await gateway.save(value);
        if (identical(gateway, _prefsGateway)) {
          _preferences = saved;
          notifyListeners();
        }
      } catch (_) {
        if (identical(gateway, _prefsGateway)) {
          _preferences = previous;
          notifyListeners();
        }
        rethrow;
      }
    }
    await _cachePreferences(_preferences);
  }

  Future<void> _cachePreferences(NotificationPreferences value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, [
        if (value.deliveryRequests) 'deliveryRequests',
        if (value.deliveryUpdates) 'deliveryUpdates',
        if (value.earnings) 'earnings',
        if (value.email) 'email',
        if (value.sms) 'sms',
      ]);
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(alerts.stop());
    unawaited(_received.close());
    inbox.dispose();
    super.dispose();
  }
}
