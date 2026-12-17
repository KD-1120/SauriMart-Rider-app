import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/features/delivery_flow/active_delivery_screen.dart';
import 'package:saurimart_rider/features/delivery_flow/customer_unreachable_screen.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_code_screen.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_flow_gateway.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_flow_widgets.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_issue_screen.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_job.dart';
import 'package:saurimart_rider/features/delivery_flow/geofence_monitor.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/widgets/sauri_map.dart';
import 'package:saurimart_rider/shared/widgets/rider_page_header.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

final _pickup = NavigationPoint(5.55, -0.20);
final _dropoff = NavigationPoint(5.6037, -0.187);

DeliveryStop stopAt(
  String status, {
  DateTime? arrivedPickupAt,
  DateTime? arrivedDropoffAt,
  List<DeliveryOrderItem> items = const [],
}) => DeliveryStop(
  id: '1',
  status: status,
  orderNumber: 'ON-7',
  pickupAddress: 'Shop',
  dropoffAddress: 'Home',
  pickup: _pickup,
  dropoff: _dropoff,
  customerName: 'Ama',
  customerPhone: '+233200000000',
  items: items,
  earnings: 18.5,
  arrivedPickupAt: arrivedPickupAt,
  arrivedDropoffAt: arrivedDropoffAt,
);

class FakeGateway implements DeliveryFlowGateway {
  DeliveryStop stop = stopAt('ASSIGNED');
  String? code;
  DeliveryActionException? reject;
  bool revoked = false;
  bool offline = false;
  WaitStatus wait = const WaitStatus();
  CodeOverride overrideState = const CodeOverride();
  final contacts = <String>[];
  final failures = <String>[];
  int loads = 0;
  List<(double, double)> routePoints = const [];

  /// When set, returned instead of a single-stop job (batches).
  DeliveryJob? job;

  @override
  Future<DeliveryFlowConfig> config() async => const DeliveryFlowConfig();

  @override
  Future<List<(double, double)>> route(DeliveryStop _) async => routePoints;

  @override
  Future<DeliveryJob> loadJob(String deliveryId) async {
    loads++;
    if (offline) throw TimeoutException('offline');
    if (revoked) throw RiderApiException('Forbidden', statusCode: 403);
    return job ?? DeliveryJob([stop]);
  }

  void _maybeReject() {
    final error = reject;
    if (error != null) throw error;
  }

  @override
  Future<void> arrivedAtPickup(DeliveryStop _) async {
    _maybeReject();
    stop = stopAt(
      'ASSIGNED',
      arrivedPickupAt: DateTime.now(),
      items: stop.items,
    );
  }

  @override
  Future<void> confirmPickup(DeliveryJob job, DeliveryStop _) async {
    _maybeReject();
    stop = stopAt('PICKED_UP');
  }

  @override
  Future<void> arrivedAtDropoff(DeliveryStop _) async {
    _maybeReject();
    stop = stopAt('IN_TRANSIT', arrivedDropoffAt: DateTime.now());
  }

  @override
  Future<void> complete(DeliveryStop _, String pin, {String? photoKey}) async {
    _maybeReject();
    code = pin;
    stop = stopAt('DELIVERED');
  }

  @override
  Future<void> fail(DeliveryStop _, String reason, String reasonCode) async {
    failures.add(reasonCode);
    stop = stopAt('FAILED');
  }

  @override
  Future<void> recordContact(DeliveryStop _, String channel) async =>
      contacts.add(channel);
  @override
  Future<WaitStatus> waitStatus(DeliveryStop _) async => wait;
  @override
  Future<CodeOverride> overrideStatus(DeliveryStop _) async => overrideState;
  @override
  Future<String> uploadPhoto(Uint8List bytes, String contentType) async =>
      'deliveries/pod_1.jpeg';
  @override
  Future<CodeOverride> requestOverride(
    DeliveryStop stop, {
    required String reason,
    String? note,
    required String photoKey,
  }) async =>
      overrideState = const CodeOverride(status: OverrideStatus.pending);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingAnnouncer implements RiderAnnouncer {
  final said = <String>[];
  @override
  Future<void> say(String text) async => said.add(text);
}

class SupportEmailSession extends RiderSession {
  @override
  Future<String?> readSupportEmail() async => 'help@example.com';
}

class RecoveryGateway extends ServerDeliveryFlowGateway {
  RecoveryGateway(this.fake) : super(SupportEmailSession());
  final FakeGateway fake;
  @override
  Future<({DeliveryJob job, DateTime confirmedAt})?> recovery() async => null;
  @override
  Future<DeliveryJob> loadJob(String id) => fake.loadJob(id);
  @override
  Future<DeliveryFlowConfig> config() => fake.config();
  @override
  Future<List<(double, double)>> route(DeliveryStop stop) => fake.route(stop);
}

Position fix(double lat, double lng, {double speed = 0, DateTime? timestamp}) =>
    Position(
      latitude: lat,
      longitude: lng,
      timestamp: timestamp ?? DateTime.now(),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: speed,
      speedAccuracy: 0,
    );

Future<void> slide(WidgetTester tester) async {
  await tester.ensureVisible(find.byIcon(Icons.double_arrow_rounded));
  await settle(tester);
  await tester.drag(
    find.byIcon(Icons.double_arrow_rounded),
    const Offset(600, 0),
  );
  await settle(tester);
}

void main() {
  setUp(
    () => SauriMap.debugBuilder = (_, map) =>
        ColoredBox(color: Colors.grey, child: Text('map ${map.pins.length}')),
  );
  tearDown(() => SauriMap.debugBuilder = null);

  Future<FakeGateway> pump(
    WidgetTester tester, {
    FakeGateway? gateway,
    Stream<Position>? fixes,
    RiderAnnouncer? announcer,
    Stream<SauriNotification>? pushes,
  }) async {
    final g = gateway ?? FakeGateway();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ActiveDeliveryScreen(
          deliveryId: '1',
          gateway: g,
          fixes: fixes ?? const Stream.empty(),
          announcer: announcer ?? RecordingAnnouncer(),
          notifications: pushes ?? const Stream.empty(),
          launcher: (_) async => true,
        ),
      ),
    );
    await settle(tester);
    return g;
  }

  test(
    'delivery contract accepts decimal strings and uses server earnings',
    () {
      final stop = DeliveryStop.fromJson({
        'id': '1',
        'status': 'ASSIGNED',
        'pickup_latitude': '5.5',
        'pickup_longitude': '-0.2',
        'quoted_price': '100',
        'rider_earning': '81.00',
      });
      expect(stop.pickup?.latitude, 5.5);
      expect(stop.earnings, 81);
      expect(
        DeliveryStop.fromJson({'id': '2', 'quoted_price': '100'}).earnings,
        isNull,
      );
    },
  );

  testWidgets(
    'runs the whole lifecycle: arrive, check items, pick up, arrive, code, delivered',
    (tester) async {
      final gateway = FakeGateway()
        ..stop = stopAt(
          'ASSIGNED',
          items: const [DeliveryOrderItem('Jollof', 2)],
        );
      await pump(tester, gateway: gateway);
      expect(find.text('Heading to pickup'), findsOneWidget);
      expect(
        find.text('map 2'),
        findsOneWidget,
        reason: 'pickup and drop-off pins',
      );
      await slide(tester);
      expect(find.text('At pickup'), findsOneWidget);
      expect(find.text('Waiting at pickup'), findsOneWidget);

      // Pickup stays locked until every item is ticked.
      expect(find.text('Tick every item to confirm pickup'), findsOneWidget);
      await slide(tester);
      expect(find.text('At pickup'), findsOneWidget);
      await tester.tap(find.text('2 × Jollof'));
      await tester.pump();
      await slide(tester);
      expect(find.text('Heading to customer'), findsOneWidget);

      await slide(tester);
      expect(find.text('At drop-off'), findsOneWidget);
      expect(find.text('Customer wait time left'), findsOneWidget);

      await tester.tap(find.text('Enter delivery code'));
      await settle(tester);
      expect(find.byType(DeliveryCodeScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('delivery-code-field')),
        '4821',
      );
      await settle(tester);
      expect(gateway.code, '4821');
      expect(find.text('Delivered!'), findsOneWidget);
      expect(find.text('GH₵18.50'), findsOneWidget);
    },
  );

  testWidgets('collapsed sheet is a card above the system navigation bar', (tester) async {
    tester.view.padding = FakeViewPadding(bottom: 48 * tester.view.devicePixelRatio);
    tester.view.viewPadding = FakeViewPadding(bottom: 48 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await pump(tester);
    await tester.drag(find.text('Heading to pickup'), const Offset(0, 700));
    await settle(tester);

    final chevron = find.byTooltip('Show delivery details');
    expect(chevron, findsOneWidget);
    final card = tester.getRect(
      find.ancestor(of: find.text('Heading to pickup'), matching: find.byType(Material)).first,
    );
    // Clear of the 48 px navigation bar, with side margins.
    expect(card.bottom, lessThanOrEqualTo(900 - 48 - 8));
    expect(card.left, greaterThan(0));
    expect(card.right, lessThan(420));
    // The whole summary row fits inside the card.
    expect(tester.getRect(chevron).bottom, lessThanOrEqualTo(card.bottom));
    expect(find.text('GH₵18.50'), findsOneWidget);

    await tester.tap(chevron);
    await settle(tester);
    expect(find.byTooltip('Show delivery details'), findsNothing);
  });

  testWidgets('shows server refusals without advancing', (tester) async {
    final gateway = FakeGateway()
      ..reject = DeliveryActionException(
        'TOO_FAR',
        'You are 2.0 km away. Move within 150 m and try again.',
      );
    await pump(tester, gateway: gateway);
    await slide(tester);
    expect(
      find.text('You are 2.0 km away. Move within 150 m and try again.'),
      findsOneWidget,
    );
    expect(find.text('Heading to pickup'), findsOneWidget);
  });

  testWidgets('a failed refresh disables stage actions until status is confirmed', (tester) async {
    final gateway = FakeGateway();
    final pushes = StreamController<SauriNotification>.broadcast();
    addTearDown(pushes.close);
    await pump(tester, gateway: gateway, pushes: pushes.stream);
    gateway.offline = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.textContaining('Last confirmed:'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    await settle(tester);
    expect(find.text('Delivery actions are unavailable until the current status is confirmed.'), findsOneWidget);
    gateway.offline = false;
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 500));
    await settle(tester);
    await tester.tap(find.text('Refresh delivery'));
    await settle(tester);
    expect(find.textContaining('Last confirmed:'), findsNothing);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    await settle(tester);
    expect(find.byType(SlideToConfirm), findsOneWidget);
  });

  testWidgets('offline support opens the configured email address', (tester) async {
    final fake = FakeGateway();
    Uri? opened;
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: ActiveDeliveryScreen(
      deliveryId: '1', gateway: RecoveryGateway(fake), fixes: const Stream.empty(),
      announcer: RecordingAnnouncer(), notifications: const Stream.empty(),
      launcher: (uri) async { opened = uri; return true; },
    )));
    await settle(tester);
    fake.offline = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    await tester.tap(find.text('Contact support'));
    await settle(tester);
    expect(opened?.scheme, 'mailto');
    expect(opened?.path, 'help@example.com');
    expect(find.text('Your email app needs a connection to send your message.'), findsOneWidget);
  });

  testWidgets(
    'geofence disables the slide when far and announces arrival once',
    (tester) async {
      final fixes = StreamController<Position>.broadcast();
      final announcer = RecordingAnnouncer();
      final gateway = FakeGateway();
      await pump(
        tester,
        gateway: gateway,
        fixes: fixes.stream,
        announcer: announcer,
      );

      fixes.add(fix(5.60, -0.20)); // ~5.6 km from pickup
      await tester.pump();
      await tester.ensureVisible(find.byType(SlideToConfirm));
      await settle(tester);
      expect(find.text('Get within 150 m to continue'), findsOneWidget);
      await slide(tester);
      expect(
        find.text('Heading to pickup'),
        findsOneWidget,
        reason: 'disabled slider does nothing',
      );

      fixes.add(fix(5.5585, -0.20)); // ~950 m
      await tester.pump();
      fixes.add(fix(5.5503, -0.20)); // ~35 m
      fixes.add(fix(5.5502, -0.20));
      await tester.pump();
      expect(find.text('You’re here', findRichText: true), findsNothing);
      expect(find.textContaining('You’re here'), findsOneWidget);
      expect(announcer.said, [
        'You are approaching the pickup.',
        'You have arrived at the pickup.',
      ]);
      expect(find.text('Get within 150 m to continue'), findsNothing);
      await fixes.close();
    },
  );

  testWidgets(
    'wrong code shows attempts left and keeps the rider on the code screen',
    (tester) async {
      final gateway = FakeGateway()
        ..stop = stopAt('IN_TRANSIT', arrivedDropoffAt: DateTime.now())
        ..reject = DeliveryActionException(
          'INVALID_PIN',
          'That code isn’t right. 4 attempts left.',
        );
      await pump(tester, gateway: gateway);
      await tester.tap(find.text('Enter delivery code'));
      await settle(tester);
      await tester.enterText(
        find.byKey(const Key('delivery-code-field')),
        '0000',
      );
      await settle(tester);
      expect(
        find.text('That code isn’t right. 4 attempts left.'),
        findsOneWidget,
      );
      expect(find.byType(DeliveryCodeScreen), findsOneWidget);
    },
  );

  testWidgets('a locked code shows a countdown and disables entry', (
    tester,
  ) async {
    final gateway = FakeGateway()
      ..stop = stopAt('IN_TRANSIT', arrivedDropoffAt: DateTime.now())
      ..reject = DeliveryActionException(
        'PIN_LOCKED',
        'Too many wrong codes.',
        details: {'retry_after_s': 300},
      );
    await pump(tester, gateway: gateway);
    await tester.tap(find.text('Enter delivery code'));
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('delivery-code-field')),
      '1111',
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.textContaining('Too many wrong codes. Try again in 04:5'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('delivery-code-field')))
          .enabled,
      isFalse,
    );
  });

  testWidgets('camera failure offers settings on delivery code screen', (tester) async {
    final gateway = FakeGateway()..stop = stopAt('IN_TRANSIT');
    await tester.pumpWidget(MaterialApp(home: DeliveryCodeScreen(
      stop: gateway.stop,
      gateway: gateway,
      pickImage: () async => throw StateError('camera denied'),
    )));
    await tester.ensureVisible(find.text('Add handover photo (optional)'));
    await tester.tap(find.text('Add handover photo (optional)'));
    await tester.pump();
    expect(find.textContaining('Check camera access'), findsOneWidget);
    expect(find.text('Open app settings'), findsOneWidget);
  });

  testWidgets(
    'customer unavailable: contact, then request support once the wait is over',
    (tester) async {
      final gateway = FakeGateway()
        ..stop = stopAt(
          'IN_TRANSIT',
          arrivedDropoffAt: DateTime.now().subtract(
            const Duration(minutes: 11),
          ),
        )
        ..wait = WaitStatus(
          waitUntil: DateTime.now().subtract(const Duration(minutes: 1)),
        );
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: CustomerUnreachableScreen(
            stop: gateway.stop,
            gateway: gateway,
            launcher: (_) async => true,
            pickImage: () async => null,
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text(
          'These options unlock after the timer ends and you’ve tried to contact the customer.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Mark delivery as failed'),
            )
            .onPressed,
        isNull,
      );

      gateway.wait = WaitStatus(
        waitUntil: DateTime.now().subtract(const Duration(minutes: 1)),
        contactAttempts: 1,
        canReportNoShow: true,
      );
      await tester.tap(find.text('Call'));
      await tester.pump();
      await tester.pump();
      expect(gateway.contacts, ['call']);
      expect(find.text('Contact attempts: 1'), findsOneWidget);

      await tester.ensureVisible(find.text('Mark delivery as failed'));
      await tester.tap(find.text('Mark delivery as failed'));
      await settle(tester);
      await tester.tap(find.text('Customer isn’t answering'));
      await settle(tester);
      expect(gateway.failures, ['CUSTOMER_UNREACHABLE']);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a pending support review blocks other options', (tester) async {
    final gateway = FakeGateway()
      ..stop = stopAt('IN_TRANSIT', arrivedDropoffAt: DateTime.now())
      ..wait = const WaitStatus(contactAttempts: 1, canReportNoShow: true)
      ..overrideState = const CodeOverride(status: OverrideStatus.pending);
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerUnreachableScreen(stop: gateway.stop, gateway: gateway),
      ),
    );
    await tester.pump();
    expect(
      find.text(
        'Support is reviewing your request. Stay at the drop-off; this updates automatically.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reporting an issue at pickup fails with the chosen reason', (
    tester,
  ) async {
    final gateway = FakeGateway();
    await pump(tester, gateway: gateway);
    await tester.tap(find.byTooltip('Can’t complete delivery'));
    await settle(tester);
    expect(find.byType(RiderPageHeader), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
    expect(find.text('Order isn’t ready'), findsOneWidget);
    expect(
      find.text('Customer refused the order'),
      findsNothing,
      reason: 'drop-off reasons hidden at pickup',
    );
    await tester.tap(find.text('Store is closed'));
    await tester.pump();
    await tester.tap(find.text('Continue  →'));
    await settle(tester);
    await tester.tap(find.text('Report'));
    await settle(tester);
    expect(gateway.failures, ['RESTAURANT_CLOSED']);
    expect(find.text('Problem reported'), findsOneWidget);
  });

  test('issue reasons depend on the stage', () {
    for (final stage in DeliveryStage.values) {
      final issues = issuesFor(stage);
      expect(issues, hasLength(6));
      expect(issues.last.code, 'OTHER');
    }
    expect(
      issuesFor(DeliveryStage.atPickup).map((i) => i.code),
      contains('RESTAURANT_NOT_READY'),
    );
    expect(
      issuesFor(DeliveryStage.toDropoff).map((i) => i.code),
      contains('WRONG_ADDRESS'),
    );
    expect(
      issuesFor(DeliveryStage.atDropoff).map((i) => i.code),
      isNot(contains('CUSTOMER_NOT_HOME')),
    );
  });

  testWidgets(
    'a push about this delivery refreshes it; reassignment ends the flow',
    (tester) async {
      final pushes = StreamController<SauriNotification>.broadcast();
      final gateway = FakeGateway();
      await pump(tester, gateway: gateway, pushes: pushes.stream);
      final before = gateway.loads;
      gateway.revoked = true;
      pushes.add(
        SauriNotification.fromPush(
          data: {
            'type': 'delivery_revoked',
            'delivery_id': '1',
            'notification_id': 'n',
          },
        ),
      );
      await settle(tester);
      expect(gateway.loads, greaterThan(before));
      expect(find.text('Delivery reassigned'), findsOneWidget);
      await pushes.close();
    },
  );

  test('decodes Google polylines at precision 5', () {
    // Google's documented example.
    expect(decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@'), [
      (38.5, -120.2),
      (40.7, -120.95),
      (43.252, -126.453),
    ]);
    expect(() => decodePolyline('_p~iF~ps|U_'), throwsFormatException);
  });

  testWidgets('shows the road route on the map before guidance', (tester) async {
    List<(double, double)> drawn = const [];
    SauriMap.debugBuilder = (_, map) {
      drawn = map.route;
      return const SizedBox.expand();
    };
    final gateway = FakeGateway()..routePoints = const [(5.55, -0.20), (5.57, -0.19), (5.6037, -0.187)];
    await pump(tester, gateway: gateway);
    expect(drawn, gateway.routePoints);
  });

  testWidgets('a batch stop handed over shows Delivered, then continues to the next stop', (tester) async {
    DeliveryStop batchStop(String id, int seq, String status, {DateTime? arrivedDropoffAt}) => DeliveryStop(
      id: id,
      status: status,
      orderNumber: 'ON-$id',
      pickupAddress: 'Shop',
      dropoffAddress: 'Home $id',
      pickup: _pickup,
      dropoff: _dropoff,
      batchId: 'b1',
      batchSequence: seq,
      earnings: 10,
      arrivedDropoffAt: arrivedDropoffAt,
    );
    final gateway = FakeGateway()
      ..job = DeliveryJob([
        batchStop('a', 1, 'IN_TRANSIT', arrivedDropoffAt: DateTime.now()),
        batchStop('b', 2, 'PICKED_UP'),
      ], batchId: 'b1');
    await pump(tester, gateway: gateway);
    expect(find.text('Stop 1 of 2'), findsOneWidget);

    gateway.job = DeliveryJob([batchStop('a', 1, 'DELIVERED'), batchStop('b', 2, 'PICKED_UP')], batchId: 'b1');
    await tester.pump(const Duration(seconds: 15));
    await settle(tester);
    expect(find.text('Delivered!'), findsOneWidget);
    expect(find.text('Next stop: Home b'), findsOneWidget);
    await tester.tap(find.text('Next stop: Home b'));
    await settle(tester);
    expect(find.text('Heading to customer'), findsOneWidget);
    expect(find.text('Stop 2 of 2'), findsOneWidget);
  });

  testWidgets('a cancellation while guidance is open closes guidance, says so, and leaves no stale screen', (tester) async {
    final pushes = StreamController<SauriNotification>.broadcast();
    final announcer = RecordingAnnouncer();
    final gateway = FakeGateway()..stop = stopAt('PICKED_UP');
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      home: const Scaffold(body: Text('Home')),
    ));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => ActiveDeliveryScreen(
        deliveryId: '1',
        gateway: gateway,
        fixes: const Stream.empty(),
        announcer: announcer,
        notifications: pushes.stream,
        launcher: (_) async => true,
      ),
    ));
    await settle(tester);
    expect(find.text('Heading to customer'), findsOneWidget);

    // Stand-in for turn-by-turn guidance opened from the delivery screen.
    navigatorKey.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Guidance')),
    ));
    await settle(tester);
    expect(find.text('Guidance'), findsOneWidget);

    gateway.stop = stopAt('CANCELLED');
    pushes.add(SauriNotification.fromPush(
      data: {'type': 'delivery_cancelled', 'delivery_id': '1', 'notification_id': 'c1'},
    ));
    await settle(tester);

    expect(find.text('Guidance'), findsNothing);
    expect(find.text('Delivery cancelled'), findsOneWidget);
    expect(announcer.said, contains('This delivery was cancelled.'));

    // Done goes back home, not to a stale delivery screen.
    navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(ActiveDeliveryScreen), findsNothing);
    await pushes.close();
  });

  group('DeliveryActionException.fromApi', () {
    test('maps coded errors to rider guidance', () {
      DeliveryActionException? map(
        String code, [
        Map<String, dynamic> d = const {},
      ]) => DeliveryActionException.fromApi(
        RiderApiException('x', statusCode: 422, code: code, details: d),
      );
      expect(
        map('TOO_FAR', {'distance_m': 2050, 'allowed_m': 170})!.message,
        'You are 2.0 km away. Move within 170 m and try again.',
      );
      expect(
        map('INVALID_PIN', {'attempts_remaining': 1})!.message,
        'That code isn’t right. 1 attempt left.',
      );
      expect(
        map('PIN_LOCKED', {'retry_after_s': 300})!.message,
        'Too many wrong codes. Try again in 5 minutes.',
      );
      expect(
        DeliveryActionException.fromApi(
          RiderApiException('x', statusCode: 500),
        ),
        isNull,
      );
    });
  });

  group('GeofenceMonitor', () {
    test('switches target from pickup to drop-off and speaks each cue once per leg', () async {
      final fixes = StreamController<Position>();
      final announcer = RecordingAnnouncer();
      final monitor = GeofenceMonitor(fixes: fixes.stream, announcer: announcer)
        ..track(stopAt('ASSIGNED'));
      fixes.add(fix(5.5502, -0.20));
      fixes.add(fix(5.5502, -0.20));
      await Future<void>.delayed(Duration.zero);
      expect(monitor.zone, GeofenceZone.arrived);
      expect(announcer.said, ['You have arrived at the pickup.']);

      monitor.track(stopAt('PICKED_UP'));
      expect(monitor.distanceMeters, greaterThan(1000));
      fixes.add(
        fix(5.6037 - 0.006, -0.187, speed: 8),
      ); // ~670 m at 8 m/s ≈ 1.4 min
      await Future<void>.delayed(Duration.zero);
      expect(monitor.zone, GeofenceZone.approaching);
      expect(announcer.said.skip(1), [
        'You are approaching the drop-off.',
        'About 1 minute to the customer.',
      ]);
      monitor.dispose();
      await fixes.close();
    });

    test('uses the latest fix immediately when a target is attached', () {
      final monitor = GeofenceMonitor(
        fixes: const Stream.empty(),
        initial: fix(5.5502, -0.20),
      );
      monitor.track(stopAt('ASSIGNED'));
      expect(monitor.zone, GeofenceZone.arrived);
      expect(monitor.distanceMeters, lessThan(100));
      monitor.dispose();
    });

    test('does not calculate distance from a stale location', () {
      final monitor = GeofenceMonitor(
        fixes: const Stream.empty(),
        initial: fix(
          5.5502,
          -0.20,
          timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
        ),
      );
      monitor.track(stopAt('ASSIGNED'));
      expect(monitor.distanceMeters, isNull);
      expect(monitor.zone, GeofenceZone.unknown);
      monitor.dispose();
    });

    test(
      'recalculates if the server changes coordinates for the same stop',
      () {
        final monitor = GeofenceMonitor(
          fixes: const Stream.empty(),
          initial: fix(5.5502, -0.20),
        );
        monitor.track(stopAt('ASSIGNED'));
        expect(monitor.zone, GeofenceZone.arrived);
        monitor.track(
          DeliveryStop(
            id: '1',
            status: 'ASSIGNED',
            pickupAddress: 'New shop',
            dropoffAddress: 'Home',
            pickup: _dropoff,
          ),
        );
        expect(monitor.distanceMeters, greaterThan(1000));
        monitor.dispose();
      },
    );

    test('mirrors the server proximity allowance', () {
      const config = DeliveryFlowConfig();
      expect(config.allowedDistance(30), 180);
      expect(config.allowedDistance(5000), 250);
    });
  });
}

/// Bounded settle: the delivery screens tick every second while waiting, so
/// pumpAndSettle would never return.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
