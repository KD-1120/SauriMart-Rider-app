// Renders the main rider screens to PNG for design review.
//
//   flutter test --dart-define=DESIGN_GALLERY=true test/design_gallery_test.dart
//
// Images go to build/design_gallery/ (384 x 853 logical px at 2x, the size of
// the riders' Samsung A05). Skipped in normal runs: it is a review tool, not
// a golden comparison, so font rendering differences between machines never
// fail CI.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/features/auth/rider_sign_in.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_offer.dart';
import 'package:saurimart_rider/features/earnings/rider_delivery_log.dart';
import 'package:saurimart_rider/features/home/rider_dashboard.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/identity/rider_identity_verification.dart';
import 'package:saurimart_rider/features/onboarding/rider_launch.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';
import 'package:saurimart_rider/features/referrals/rider_referrals.dart';
import 'package:saurimart_rider/features/reviews/rider_reviews.dart';
import 'package:saurimart_rider/features/support/rider_support_tickets.dart';
import 'package:saurimart_rider/features/vehicle/rider_vehicle.dart';
import 'package:saurimart_rider/shared/app_theme.dart';
import 'package:saurimart_rider/shared/widgets/sauri_map.dart';

const _enabled = bool.fromEnvironment('DESIGN_GALLERY');
const _out = 'build/design_gallery';

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  Future<void> family(String name, List<String> paths) async {
    final loader = FontLoader(name);
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await family('Poppins', [
    'assets/fonts/Poppins-Regular.ttf',
    'assets/fonts/Poppins-Medium.ttf',
  ]);
  await family('Boing', ['Boing/Boing-Bold.ttf']);
  if (root != null) {
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    await family('MaterialIcons', ['$fonts/materialicons-regular.otf']);
    await family('Roboto', [
      for (final w in ['regular', 'medium', 'bold']) '$fonts/roboto-$w.ttf',
    ]);
  }
}

final _boundary = GlobalKey();

Future<void> _snap(WidgetTester tester, String name) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _show(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(384 * 2, 853 * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 30 * 2, bottom: 24 * 2);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: riderTheme,
        home: home,
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    SauriMap.debugBuilder = (context, map) => const ColoredBox(
      color: Color(0xFFE6EAEE),
      child: Center(child: Text('Map')),
    );
  });

  final screens = <String, Widget>{
    'auth_01_welcome': const RiderWelcome(),
    'auth_02_sign_in': const RiderSignIn(),
    'auth_03_registration': const RiderRegistration(),
    'auth_04_verify_code': const RiderVerifyCode(),
    'account_personal_information': const RiderPersonalInformation(
      information: PersonalInformation(firstName: 'Kofi', email: 'kofi@example.com'),
    ),
    'account_payout_method': const RiderPayoutMethod(),
    'account_reviews': const RiderReviews(),
    'account_identity_verified': const RiderIdentityVerification(verified: true),
    'account_vehicle_empty': const RiderVehicle(vehicles: []),
    'money_referrals': const RiderReferrals(),
    'money_delivery_log_empty': const RiderDeliveryLog(entries: []),
    'support_tickets_empty': const RiderSupportTickets(tickets: []),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets(name, skip: !_enabled, (tester) async {
      await _show(tester, screen);
      await _snap(tester, name);
    });
  }

  testWidgets('delivery offer', skip: !_enabled, (tester) async {
    const r = DeliveryRequest(
      merchant: 'SauriMart Supermarket',
      pickup: 'Osu, Accra',
      dropoff: '14 Oxford Street, Osu',
      pickupDistance: '2.4 km',
      dropoffDistance: '5.8 km',
      duration: '24 min',
      distance: '6.2 km',
      amount: '18.50',
      icon: Icons.shopping_cart_outlined,
    );
    await _show(
      tester,
      RiderDeliveryOffer(
        request: DeliveryRequest(
          merchant: r.merchant,
          pickup: r.pickup,
          dropoff: r.dropoff,
          pickupDistance: r.pickupDistance,
          dropoffDistance: r.dropoffDistance,
          duration: r.duration,
          distance: r.distance,
          amount: r.amount,
          icon: r.icon,
          expiresAt: DateTime.now().add(const Duration(seconds: 45)),
        ),
      ),
    );
    await tester.pump();
    await _snap(tester, 'delivery_offer');
    await tester.tap(find.text('Decline'));
    await _snap(tester, 'delivery_offer_decline');
  });

  testWidgets('home tabs', skip: !_enabled, (tester) async {
    await _show(tester, const RiderHome());
    await _snap(tester, 'home_1_home');
    for (final (i, tab) in ['Earnings', 'Deliveries', 'Account'].indexed) {
      await tester.tap(
        find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)),
      );
      await _snap(tester, 'home_${i + 2}_${tab.toLowerCase()}');
    }
  });
}
