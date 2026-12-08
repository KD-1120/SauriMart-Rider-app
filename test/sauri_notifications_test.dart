import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification_alerts.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification_hub.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification_inbox.dart';
import 'package:saurimart_rider/features/notifications/widgets/sauri_notification_badge.dart';
import 'package:saurimart_rider/features/notifications/widgets/sauri_notification_banner.dart';
import 'package:saurimart_rider/features/settings/rider_settings.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements SauriNotificationGateway {
  _Gateway([this.rows = const []]);
  List<SauriNotification> rows;
  final read = <String>[];
  var readAll = 0;
  @override
  Future<SauriNotificationPage> fetch({
    required int page,
    required int limit,
  }) async => (
    items: rows.skip((page - 1) * limit).take(limit).toList(),
    total: rows.length,
    unread: rows.where((r) => !r.read).length,
  );
  @override
  Future<int> unreadCount() async => rows.where((r) => !r.read).length;
  @override
  Future<void> markRead(String id) async => read.add(id);
  @override
  Future<void> markAllRead() async => readAll++;
}

class _Alerts implements SauriAlertPlayer {
  final started = <DateTime?>[];
  var stopped = 0;
  @override
  Future<void> startDeliveryAlert({DateTime? until}) async => started.add(until);
  @override
  Future<void> stop() async => stopped++;
}

class _PrefsGateway implements SauriPreferencesGateway {
  _PrefsGateway(this.stored);
  NotificationPreferences stored;
  final saved = <NotificationPreferences>[];
  var fail = false;
  @override
  Future<NotificationPreferences> load() async => stored;
  @override
  Future<NotificationPreferences> save(NotificationPreferences value) async {
    if (fail) throw RiderApiException('down', statusCode: 503);
    saved.add(value);
    return stored = value;
  }
}

class _PrefsSession extends RiderSession {
  Map<String, dynamic>? patched;
  @override
  Future<dynamic> get(String path) async {
    expect(path, '/rider/notifications/preferences');
    return {'sms': true};
  }

  @override
  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    expect(method, 'PATCH');
    expect(path, '/rider/notifications/preferences');
    patched = body;
    return body;
  }
}

SauriNotification _push(
  String type, {
  String? id,
  Map<String, String> data = const {},
  DateTime? sentAt,
}) => SauriNotification.fromPush(
  data: {'type': type, 'notification_id': id ?? type, ...data},
  title: 'Title $type',
  body: 'Body $type',
  sentAt: sentAt,
);

void main() {
  group('catalog', () {
    test('matches the priority and destination table', () {
      const table = {
        'delivery_offer': (
          SauriNotificationPriority.urgent,
          SauriNotificationDestination.deliveryOffer,
        ),
        'bid_submitted': (
          SauriNotificationPriority.normal,
          SauriNotificationDestination.matching,
        ),
        'delivery_assigned': (
          SauriNotificationPriority.high,
          SauriNotificationDestination.deliveryDetails,
        ),
        'delivery_revoked': (
          SauriNotificationPriority.normal,
          SauriNotificationDestination.availableRequests,
        ),
        'delivery_cancelled': (
          SauriNotificationPriority.high,
          SauriNotificationDestination.deliveryDetails,
        ),
        'withdrawal_completed': (
          SauriNotificationPriority.normal,
          SauriNotificationDestination.transactionDetails,
        ),
        'withdrawal_failed': (
          SauriNotificationPriority.high,
          SauriNotificationDestination.payoutDetails,
        ),
        'chat_reply': (
          SauriNotificationPriority.normal,
          SauriNotificationDestination.chat,
        ),
        'vehicle_rejected': (
          SauriNotificationPriority.high,
          SauriNotificationDestination.vehicleVerification,
        ),
        'referral_reward': (
          SauriNotificationPriority.low,
          SauriNotificationDestination.referrals,
        ),
        'security_alert': (
          SauriNotificationPriority.high,
          SauriNotificationDestination.security,
        ),
      };
      for (final MapEntry(key: type, value: (priority, destination))
          in table.entries) {
        final n = _push(type);
        expect(n.priority, priority, reason: type);
        expect(n.destination, destination, reason: type);
      }
      final verified = _push(
        'kyc_status_changed',
        data: {'kyc_status': 'APPROVED'},
      );
      expect(verified.kind, SauriNotificationKind.identityVerified);
      expect(verified.priority, SauriNotificationPriority.normal);
      expect(
        verified.destination,
        SauriNotificationDestination.identityVerification,
      );
      expect(
        _push('kyc_status_changed', data: {'kyc_status': 'REJECTED'}).priority,
        SauriNotificationPriority.high,
      );
    });

    test('labels a bid as submitted, not accepted', () {
      expect(_push('bid_submitted').style.label, 'Bid submitted');
    });

    test('unknown types still reach the rider', () {
      final n = _push('something_new');
      expect(n.kind, SauriNotificationKind.general);
      expect(n.destination, SauriNotificationDestination.details);
    });
  });

  group('expiry', () {
    test('uses the absolute server expiry', () {
      final expires = DateTime.utc(2026, 12, 3, 10, 0, 45);
      final n = _push(
        'delivery_offer',
        data: {'expires_at': expires.toIso8601String(), 'timeout_secs': '30'},
        sentAt: DateTime.utc(2026, 12, 3, 10),
      );
      expect(n.expiresAt!.isAtSameMomentAs(expires), isTrue);
    });

    test('falls back to the server send time plus the server timeout', () {
      final sent = DateTime.utc(2026, 12, 3, 10);
      final n = _push(
        'delivery_offer',
        data: {'timeout_secs': '20'},
        sentAt: sent,
      );
      expect(
        n.expiresAt!.isAtSameMomentAs(sent.add(const Duration(seconds: 20))),
        isTrue,
      );
    });

    test('has no expiry without server data', () {
      expect(_push('delivery_offer').expiresAt, isNull);
    });
  });

  group('inbox', () {
    test('drops duplicates and counts unread', () {
      final inbox = SauriNotificationInbox();
      expect(inbox.ingest(_push('chat_reply', id: 'a')), isTrue);
      expect(inbox.ingest(_push('chat_reply', id: 'a')), isFalse);
      expect(inbox.ingest(_push('chat_reply', id: 'b')), isTrue);
      expect(inbox.items.length, 2);
      expect(inbox.unreadCount, 2);
    });

    test('syncs history, marks read and pages', () async {
      final rows = [
        for (var i = 0; i < 5; i++)
          SauriNotification(
            id: '00000000-0000-0000-0000-00000000000$i',
            type: 'chat_reply',
            title: 't$i',
            body: 'b$i',
            createdAt: DateTime(2026, 12, 1, 10, i),
            read: i.isEven,
          ),
      ];
      final gateway = _Gateway(rows);
      final inbox = SauriNotificationInbox(pageSize: 3);
      inbox.attach(gateway);
      await inbox.refresh();
      expect(inbox.items.length, 3);
      expect(inbox.unreadCount, 2);
      expect(inbox.hasMore, isTrue);
      await inbox.loadMore();
      expect(inbox.items.length, 5);
      expect(inbox.hasMore, isFalse);

      await inbox.markRead(rows[1].id);
      expect(gateway.read, [rows[1].id]);
      expect(inbox.unreadCount, 1);

      await inbox.markAllRead();
      expect(gateway.readAll, 1);
      expect(inbox.unreadCount, 0);
      expect(inbox.items.every((n) => n.read), isTrue);
      // History items count as seen, so their push is not shown again.
      expect(inbox.ingest(rows[0]), isFalse);
    });

    test('reset clears the previous rider', () {
      final inbox = SauriNotificationInbox()..ingest(_push('chat_reply'));
      inbox.reset();
      expect(inbox.items, isEmpty);
      expect(inbox.unreadCount, 0);
      expect(inbox.ingest(_push('chat_reply')), isTrue);
    });
  });

  group('hub', () {
    late _Alerts alerts;
    late SauriNotificationHub hub;
    final now = DateTime(2026, 12, 3, 10);
    setUp(() {
      alerts = _Alerts();
      hub = SauriNotificationHub(alerts: alerts, clock: () => now);
    });

    SauriNotification offer(String id, {int seconds = 40}) => _push(
      'delivery_offer',
      id: id,
      data: {
        'delivery_id': 'd-$id',
        'expires_at': now
            .add(Duration(seconds: seconds))
            .toUtc()
            .toIso8601String(),
      },
    );

    test('a delivery request takes the overlay and rings until expiry', () {
      final first = offer('1');
      expect(hub.receive(first), isTrue);
      expect(hub.incoming, first);
      expect(alerts.started.single!.isAtSameMomentAs(first.expiresAt!), isTrue);
      expect(hub.receive(first), isFalse, reason: 'duplicate');
      expect(alerts.started, hasLength(1));
    });

    test('a second request moves the first into the banner stack', () {
      hub.receive(offer('1'));
      hub.receive(offer('2'));
      expect(hub.incoming!.id, '2');
      expect(hub.banners.map((n) => n.id), ['1']);
    });

    test('expired requests are recorded but do not ring', () {
      hub.receive(offer('old', seconds: -1));
      expect(hub.incoming, isNull);
      expect(alerts.started, isEmpty);
      expect(hub.inbox.items, hasLength(1));
    });

    test('priorities choose the presentation', () {
      hub.receive(_push('referral_reward'));
      expect(hub.banners, isEmpty, reason: 'low priority is center-only');
      hub.receive(_push('withdrawal_failed'));
      hub.receive(_push('chat_reply'));
      expect(hub.banners.map((n) => n.type), ['chat_reply', 'withdrawal_failed']);
      expect(hub.inbox.unreadCount, 3);
    });

    test('preferences silence in-app alerts but keep history', () {
      hub.updatePreferences(
        const NotificationPreferences(deliveryRequests: false),
      );
      hub.receive(offer('1'));
      expect(hub.incoming, isNull);
      expect(alerts.started, isEmpty);
      expect(hub.inbox.items, hasLength(1));
    });

    test('dismissing the overlay stops the ringtone', () {
      hub.receive(offer('1'));
      hub.dismissIncoming();
      expect(hub.incoming, isNull);
      expect(alerts.stopped, greaterThan(0));
    });

    test('a tap before the shell is ready is replayed to its router', () async {
      final opened = <String>[];
      final n = _push('delivery_assigned', id: 'x');
      await hub.open(n);
      expect(opened, isEmpty);
      hub.attachRouter((notification) async {
        opened.add(notification.id);
        return true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(opened, ['x']);
    });

    test('unhandled destinations fall back to the details page', () async {
      final details = <String>[];
      hub.attachDetailsOpener((n) => details.add(n.id));
      hub.attachRouter((_) async => false);
      await hub.open(_push('something_new', id: 'g'));
      expect(details, ['g']);
    });
  });

  group('preferences', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('load from the server, save, and roll back a failed save', () async {
      final gateway = _PrefsGateway(
        const NotificationPreferences(email: false, sms: true),
      );
      final hub = SauriNotificationHub();
      await hub.connectPreferences(gateway);
      expect(hub.preferences.email, isFalse);
      expect(hub.preferences.sms, isTrue);

      await hub.updatePreferences(hub.preferences.copyWith(email: true));
      expect(gateway.saved.single.email, isTrue);
      expect(hub.preferences.email, isTrue);

      gateway.fail = true;
      await expectLater(
        hub.updatePreferences(hub.preferences.copyWith(sms: false)),
        throwsA(isA<RiderApiException>()),
      );
      expect(hub.preferences.sms, isTrue, reason: 'restored after failure');

      hub.reset();
      expect(hub.preferences.sms, isFalse, reason: 'next rider gets defaults');
    });

    test('server gateway sends every key and parses the reply', () async {
      final session = _PrefsSession();
      final gateway = ServerPreferencesGateway(session);
      final loaded = await gateway.load();
      expect(loaded.sms, isTrue);
      expect(loaded.email, isTrue, reason: 'missing keys keep defaults');
      await gateway.save(const NotificationPreferences(email: false));
      expect(session.patched, {
        'delivery_requests': true,
        'delivery_updates': true,
        'earnings': true,
        'email': false,
        'sms': false,
      });
    });
  });

  group('widgets', () {
    Widget host(SauriNotificationHub hub) => MaterialApp(
      builder: (context, child) =>
          SauriNotificationHost(hub: hub, child: child!),
      home: const Scaffold(body: Text('Home')),
    );

    testWidgets('normal banners hide themselves; high ones stay', (
      tester,
    ) async {
      final hub = SauriNotificationHub();
      await tester.pumpWidget(host(hub));
      hub.receive(_push('chat_reply'));
      await tester.pump();
      expect(find.text('Title chat_reply'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Title chat_reply'), findsNothing);

      hub.receive(_push('withdrawal_failed'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Title withdrawal_failed'), findsOneWidget);
    });

    testWidgets('several banners stack and expand into a list', (tester) async {
      final hub = SauriNotificationHub();
      await tester.pumpWidget(host(hub));
      hub.receive(_push('withdrawal_failed'));
      hub.receive(_push('delivery_cancelled'));
      hub.receive(_push('security_alert'));
      await tester.pump();
      expect(find.text('+2 more'), findsOneWidget);
      expect(find.text('Title security_alert'), findsOneWidget);
      expect(find.text('Title withdrawal_failed'), findsNothing);
      await tester.tap(find.text('+2 more'));
      await tester.pumpAndSettle();
      expect(find.text('Title withdrawal_failed'), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('Title security_alert'), findsNothing);
    });

    testWidgets('a banner expands to show its action', (tester) async {
      final hub = SauriNotificationHub();
      await tester.pumpWidget(host(hub));
      hub.receive(_push('withdrawal_failed'));
      await tester.pump();
      expect(find.text('View payout'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Show more'));
      await tester.pumpAndSettle();
      expect(find.text('View payout'), findsOneWidget);
    });

    testWidgets('the incoming request overlay counts down and opens', (
      tester,
    ) async {
      final hub = SauriNotificationHub();
      final opened = <String>[];
      hub.attachRouter((n) async {
        opened.add(n.id);
        return true;
      });
      await tester.pumpWidget(host(hub));
      hub.receive(
        _push(
          'delivery_offer',
          id: 'o1',
          data: {
            'expires_at': DateTime.now()
                .add(const Duration(seconds: 25))
                .toUtc()
                .toIso8601String(),
            'pickup_distance_m': '850',
            'estimated_earnings': '18.5',
            'currency': 'GHS',
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('NEW DELIVERY REQUEST'), findsOneWidget);
      expect(find.text('850 m away'), findsOneWidget);
      expect(find.textContaining('18.50'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^2\d seconds left$')), findsOneWidget);
      await tester.tap(find.text('View request'));
      await tester.pump();
      expect(opened, ['o1']);
      expect(hub.incoming, isNull);
      hub.dispose();
    });

    testWidgets('the request card leads with pay and the route, with no placeholders', (
      tester,
    ) async {
      final hub = SauriNotificationHub();
      await tester.pumpWidget(host(hub));
      hub.receive(
        _push(
          'delivery_offer',
          id: 'o2',
          data: {
            'expires_at': DateTime.now()
                .add(const Duration(seconds: 25))
                .toUtc()
                .toIso8601String(),
            'pickup_distance_m': '523',
            'estimated_earnings': '10.01',
            'currency': 'GHS',
            'merchant': 'Kass Kitchen',
            'pickup_address': 'Kass Towers, Airport West',
            'delivery_address': 'Mirage Residence, Airport Residential',
            'trip_distance_m': '2400',
            'trip_duration_s': '540',
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('10.01'), findsOneWidget);
      expect(find.text('Kass Kitchen'), findsOneWidget);
      expect(find.text('523 m away'), findsOneWidget);
      expect(find.text('Kass Towers, Airport West'), findsOneWidget);
      expect(find.text('Mirage Residence, Airport Residential'), findsOneWidget);
      expect(find.text('2.4 km'), findsOneWidget);
      expect(find.text('9 min'), findsOneWidget);
      expect(find.text('See offer'), findsNothing);
      expect(find.text('Nearby'), findsNothing);
      hub.dispose();
    });

    testWidgets('a request without details shows its message instead of placeholders', (
      tester,
    ) async {
      final hub = SauriNotificationHub();
      await tester.pumpWidget(host(hub));
      hub.receive(_push('delivery_offer', id: 'o3', data: {
        'expires_at': DateTime.now().add(const Duration(seconds: 25)).toUtc().toIso8601String(),
      }));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Body delivery_offer'), findsOneWidget);
      expect(find.text('See offer'), findsNothing);
      expect(find.text('Nearby'), findsNothing);
      hub.dispose();
    });

    testWidgets('badge caps at 99+ and hides at zero', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Row(
            children: [
              SauriNotificationBadge(count: 0, child: Icon(Icons.abc)),
              SauriNotificationBadge(count: 150, child: Icon(Icons.abc)),
            ],
          ),
        ),
      );
      expect(find.text('99+'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });
  });
}
