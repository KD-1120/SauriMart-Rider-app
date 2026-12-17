import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../services/rider_services.dart';
import '../../services/server_clock.dart';
import 'sauri_notification.dart';
import 'sauri_notification_hub.dart';
import '../../shared/design/design.dart';

/// Android channel IDs. delivery-service `fcm.service.ts` sends pushes to
/// these, so renaming one requires a matching server change. A channel's
/// sound and importance cannot change after creation: bump the suffix to
/// change them.
const sauriDefaultChannelId = 'sauri_mart_rider_default_v2';
const sauriOfferChannelId = 'sauri_delivery_requests_v1';
const sauriActiveDeliveryChannelId = 'sauri_active_delivery_v1';

/// Vibration for delivery requests: two short pulses and a long one.
final sauriOfferVibration = Int64List.fromList([0, 450, 200, 450, 200, 900]);

const _defaultChannel = AndroidNotificationChannel(
  sauriDefaultChannelId,
  'Deliveries and account',
  description: 'Delivery updates, payouts, support replies and account news.',
  importance: Importance.high,
);

final _offerChannel = AndroidNotificationChannel(
  sauriOfferChannelId,
  'Delivery requests',
  description: 'New delivery requests near you. Uses the SauriMart ringtone.',
  importance: Importance.max,
  sound: const RawResourceAndroidNotificationSound('delivery_request'),
  vibrationPattern: sauriOfferVibration,
  audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
  enableLights: true,
  ledColor: RiderColors.accent,
);

const _activeChannel = AndroidNotificationChannel(
  sauriActiveDeliveryChannelId,
  'Active delivery',
  description: 'Live progress of the delivery you are on.',
  importance: Importance.low,
  playSound: false,
  enableVibration: false,
  showBadge: false,
);

/// Notification permission as the rider sees it.
enum SauriPushPermission { granted, denied, notDetermined, unsupported }

/// Runs in a background isolate when a push arrives while the app is in the
/// background or terminated.
///
/// delivery-service sends a `notification` block with every push, so the
/// system displays it with the channel's sound and vibration and nothing
/// needs drawing here. A data-only message is shown locally so it is not lost.
@pragma('vm:entry-point')
Future<void> sauriFirebaseBackgroundHandler(RemoteMessage message) async {
  if (message.notification != null || message.data.isEmpty) return;
  try {
    await Firebase.initializeApp();
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(settings: SauriPushService.initializationSettings);
    // A fresh isolate: load the saved clock offset for the timeout.
    await ServerClock.restore();
    final notification = SauriNotification.fromPush(
      data: message.data,
      messageId: message.messageId,
      sentAt: message.sentTime,
    );
    await SauriPushService.showLocal(plugin, notification);
  } catch (_) {
    // Background isolates can be stopped by the system at any time.
  }
}

/// FCM, local notifications and device registration.
///
/// Presentation by app state:
/// * Foreground: FCM delivers to [FirebaseMessaging.onMessage]; the system
///   shows nothing and the hub draws a SauriMart banner or overlay.
/// * Background: the system shows the push on the channel the server names.
/// * Terminated: as background; the tap launches the app and
///   [FirebaseMessaging.getInitialMessage] deep-links it.
class SauriPushService {
  SauriPushService._();
  static final instance = SauriPushService._();

  final _local = FlutterLocalNotificationsPlugin();
  SauriNotificationHub? _hub;
  bool _firebaseReady = false;
  bool _initialized = false;
  String? _token;
  RiderSession? _session;
  String? _registeredToken;
  StreamSubscription<String>? _tokenRefresh;

  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Whether Firebase started. False until `google-services.json` and
  /// `GoogleService-Info.plist` are added to the native projects.
  bool get firebaseReady => _firebaseReady;

  /// The device token last registered, sent with logout so the server stops
  /// pushing to this device.
  String? get token => _token;

  static const initializationSettings = InitializationSettings(
    android: AndroidInitializationSettings('@drawable/ic_stat_sauri'),
    // Permission is requested from the onboarding screen, not at launch.
    iOS: DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    ),
  );

  /// Call once from `main` before `runApp`.
  static void registerBackgroundHandler() {
    if (!supported) return;
    FirebaseMessaging.onBackgroundMessage(sauriFirebaseBackgroundHandler);
  }

  Future<void> initialize(SauriNotificationHub hub) async {
    if (_initialized || !supported) return;
    _initialized = true;
    _hub = hub;
    RiderSession.pushTokenProvider = () async => _token;

    try {
      await _local.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: _onLocalTap,
      );
      final android = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(_defaultChannel);
      await android?.createNotificationChannel(_offerChannel);
      await android?.createNotificationChannel(_activeChannel);
      final launch = await _local.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        _onLocalTap(response);
      }
    } catch (error) {
      debugPrint('[Notifications] Local notifications unavailable: $error');
    }

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (error) {
      // Missing native Firebase config: in-app history still works.
      debugPrint('[Notifications] Firebase not configured: $error');
      return;
    }

    final messaging = FirebaseMessaging.instance;
    // iOS: suppress the system banner in the foreground; the app draws its own.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );
    FirebaseMessaging.onMessage.listen((message) {
      hub.receive(_fromRemote(message));
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(hub.open(_fromRemote(message)));
    });
    // The offer that launched the app is timed with the saved clock offset.
    await ServerClock.restore();
    final initial = await messaging.getInitialMessage();
    if (initial != null) unawaited(hub.open(_fromRemote(initial)));
  }

  SauriNotification _fromRemote(RemoteMessage message) =>
      SauriNotification.fromPush(
        data: message.data,
        messageId: message.messageId,
        title: message.notification?.title,
        body: message.notification?.body,
        sentAt: message.sentTime,
      );

  void _onLocalTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is! Map<String, dynamic>) return;
      unawaited(
        _hub?.open(
          SauriNotification.fromPush(
            data: data,
            sentAt: DateTime.tryParse('${data['sent_at']}'),
          ),
        ),
      );
    } catch (_) {}
  }

  Future<SauriPushPermission> permission() async {
    if (!supported) return SauriPushPermission.unsupported;
    if (_firebaseReady) {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => SauriPushPermission.granted,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently => SauriPushPermission.denied,
        AuthorizationStatus.notDetermined => SauriPushPermission.notDetermined,
      };
    }
    if (Platform.isIOS) {
      final options = await _local
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.checkPermissions();
      if (options == null) return SauriPushPermission.notDetermined;
      return options.isEnabled || options.isProvisionalEnabled
          ? SauriPushPermission.granted
          : SauriPushPermission.denied;
    }
    final enabled = await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.areNotificationsEnabled();
    if (enabled == null) return SauriPushPermission.notDetermined;
    return enabled ? SauriPushPermission.granted : SauriPushPermission.denied;
  }

  /// Shows the system permission prompt (Android 13+ and iOS).
  Future<SauriPushPermission> requestPermission() async {
    if (!supported) return SauriPushPermission.unsupported;
    try {
      if (_firebaseReady) {
        await FirebaseMessaging.instance.requestPermission();
      } else if (Platform.isAndroid) {
        await _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else {
        await _local
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (_) {}
    final result = await permission();
    // A token issued before permission may not be usable on iOS.
    if (result == SauriPushPermission.granted && _session != null) {
      unawaited(registerDevice(_session!));
    }
    return result;
  }

  /// Registers this device's FCM token with delivery-service for the signed-in
  /// rider, and keeps it current when Firebase rotates it.
  Future<void> registerDevice(RiderSession session) async {
    _session = session;
    if (!_firebaseReady) return;
    final messaging = FirebaseMessaging.instance;
    try {
      if (Platform.isIOS) {
        // FCM tokens on iOS need the APNs token, which can arrive late.
        for (var i = 0; i < 5 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      // delivery-service sends to registration tokens (`send({token})`), not
      // the installation IDs that register()/onRegistered return.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _send(session, token);
    } catch (error) {
      debugPrint('[Notifications] Token registration failed: $error');
    }
    // ignore: deprecated_member_use
    _tokenRefresh ??= messaging.onTokenRefresh.listen((token) {
      final current = _session;
      if (current != null && current.signedIn) {
        unawaited(_send(current, token).catchError((_) {}));
      }
    });
  }

  Future<void> _send(RiderSession session, String token) async {
    _token = token;
    if (!session.signedIn || _registeredToken == token) return;
    await session.patch('/rider/fcm-token', {'fcm_token': token});
    _registeredToken = token;
  }

  /// Forgets the rider after logout. The token itself is removed server-side
  /// by the logout request ([RiderSession.logout]).
  void signedOut() {
    _session = null;
    _registeredToken = null;
    unawaited(clearActiveDelivery());
  }

  /// Removes delivery offers from the notification tray once they are over.
  ///
  /// Offers pushed while the app is in the background are drawn by the
  /// system, which cannot time them out, so a dead offer would otherwise stay
  /// in the tray. The server tags them `delivery_offer:<delivery id>`.
  /// [known] is the rider's notification history.
  Future<void> clearEndedOffers(Iterable<SauriNotification> known) async {
    if (!supported || !Platform.isAndroid) return;
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    try {
      for (final shown in await android.getActiveNotifications()) {
        final tag = shown.tag;
        if (tag == null || !tag.startsWith(offerTagPrefix)) continue;
        final deliveryId = tag.substring(offerTagPrefix.length);
        if (offerHasEnded(deliveryId, known, DateTime.now())) {
          await android.cancel(id: shown.id ?? 0, tag: tag);
        }
      }
    } catch (error) {
      debugPrint('[Notifications] Could not clear ended offers: $error');
    }
  }

  static const offerTagPrefix = 'delivery_offer:';

  /// Whether the offer for [deliveryId] is over: its newest offer
  /// notification has expired, or a later notification says the delivery
  /// went to someone, was assigned or was cancelled. Unknown offers are kept.
  @visibleForTesting
  static bool offerHasEnded(
    String deliveryId,
    Iterable<SauriNotification> known,
    DateTime now,
  ) {
    if (deliveryId.isEmpty) return false;
    SauriNotification? offer;
    DateTime? closedAt;
    for (final item in known) {
      if (item.deliveryId != deliveryId) continue;
      switch (item.kind) {
        case SauriNotificationKind.deliveryRequest:
          if (offer == null || item.createdAt.isAfter(offer.createdAt)) {
            offer = item;
          }
        case SauriNotificationKind.matchLost ||
            SauriNotificationKind.deliveryAssigned ||
            SauriNotificationKind.deliveryCancelled:
          if (closedAt == null || item.createdAt.isAfter(closedAt)) {
            closedAt = item.createdAt;
          }
        default:
          break;
      }
    }
    if (offer == null) return false;
    // A delivery can be offered again after it was revoked: only an event
    // after the newest offer closes it.
    final closed = closedAt != null && !closedAt.isBefore(offer.createdAt);
    return closed || offer.isExpired(now);
  }

  /// Shows a notification through the local plugin, on the same channels the
  /// server uses. Used for data-only pushes and in-app generated events.
  static Future<void> showLocal(
    FlutterLocalNotificationsPlugin plugin,
    SauriNotification notification,
  ) async {
    final offer = notification.kind == SauriNotificationKind.deliveryRequest;
    final timeout = notification.expiresAt?.difference(DateTime.now());
    await plugin.show(
      id: notification.id.hashCode & 0x7fffffff,
      title: notification.title,
      body: notification.body,
      payload: jsonEncode(notification.toPayload()),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          offer ? sauriOfferChannelId : sauriDefaultChannelId,
          offer ? _offerChannel.name : _defaultChannel.name,
          importance: offer ? Importance.max : Importance.high,
          priority: offer ? Priority.max : Priority.high,
          sound: offer
              ? const RawResourceAndroidNotificationSound('delivery_request')
              : null,
          vibrationPattern: offer ? sauriOfferVibration : null,
          audioAttributesUsage: offer
              ? AudioAttributesUsage.notificationRingtone
              : AudioAttributesUsage.notification,
          category: offer ? AndroidNotificationCategory.call : null,
          color: RiderColors.accent,
          timeoutAfter: offer && timeout != null && timeout > Duration.zero
              ? timeout.inMilliseconds
              : null,
          styleInformation: BigTextStyleInformation(notification.body),
        ),
        iOS: DarwinNotificationDetails(
          sound: offer ? 'delivery_request.wav' : null,
          interruptionLevel: offer
              ? InterruptionLevel.timeSensitive
              : InterruptionLevel.active,
          threadIdentifier: notification.type,
        ),
      ),
    );
  }

  static const _activeId = 7000;

  /// Ongoing notification for the delivery in progress. On Android 16 and
  /// later it is requested as a promoted "Live Update", which shows a status
  /// chip and stays at the top of the shade; older versions show a regular
  /// ongoing notification. iOS shows nothing: the equivalent there is a Live
  /// Activity, which needs a widget extension built in Xcode.
  Future<void> showActiveDelivery({
    required String title,
    required String body,
    required String chip,
    int? progress,
  }) async {
    if (!supported || !Platform.isAndroid) return;
    try {
      await _local.show(
        id: _activeId,
        title: title,
        body: body,
        payload: jsonEncode({'type': 'active_delivery'}),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            sauriActiveDeliveryChannelId,
            _activeChannel.name,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            playSound: false,
            enableVibration: false,
            requestPromotedOngoing: true,
            shortCriticalText: chip,
            category: AndroidNotificationCategory.navigation,
            showProgress: progress != null,
            maxProgress: 100,
            progress: progress ?? 0,
          ),
        ),
      );
    } catch (error) {
      debugPrint('[Notifications] Active delivery notification failed: $error');
    }
  }

  Future<void> clearActiveDelivery() async {
    if (!supported || !Platform.isAndroid) return;
    try {
      await _local.cancel(id: _activeId);
    } catch (_) {}
  }

  static const _guidanceId = 7001;

  /// Next turn while SauriMart Navigation guides, like the ongoing
  /// notification Google Navigation shows: "200 m · Turn left" with the
  /// street and arrival. Silent and updated in place.
  Future<void> showGuidanceStep({
    required String title,
    required String body,
    required String chip,
  }) async {
    if (!supported || !Platform.isAndroid) return;
    try {
      await _local.show(
        id: _guidanceId,
        title: title,
        body: body,
        payload: jsonEncode({'type': 'active_delivery'}),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            sauriActiveDeliveryChannelId,
            _activeChannel.name,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            playSound: false,
            enableVibration: false,
            requestPromotedOngoing: true,
            shortCriticalText: chip,
            category: AndroidNotificationCategory.navigation,
          ),
        ),
      );
    } catch (error) {
      debugPrint('[Notifications] Guidance notification failed: $error');
    }
  }

  Future<void> clearGuidanceStep() async {
    if (!supported || !Platform.isAndroid) return;
    try {
      await _local.cancel(id: _guidanceId);
    } catch (_) {}
  }
}
