import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';
import 'package:saurimart_rider/features/auth/rider_reset_password.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/identity/rider_identity_verification.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';
import 'package:saurimart_rider/features/reviews/rider_reviews.dart';
import 'package:saurimart_rider/features/support/rider_support_tickets.dart';
import 'package:saurimart_rider/features/vehicle/rider_vehicle.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';
import 'package:saurimart_rider/shared/widgets/rider_page_header.dart';

void main() {
  testWidgets('account entry screens share the rider header', (tester) async {
    for (final screen in <Widget>[
      const RiderRegistration(),
      const RiderForgotPassword(),
      const RiderVerifyCode(),
      const RiderResetPassword(),
    ]) {
      await tester.pumpWidget(MaterialApp(home: screen));
      expect(
        find.byType(RiderHeaderControls),
        findsOneWidget,
        reason: '$screen',
      );
      expect(
        find.byType(ShellCornerPattern),
        findsOneWidget,
        reason: '$screen',
      );
      expect(find.byTooltip('Back'), findsOneWidget, reason: '$screen');
      final scroll = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView).first,
      );
      expect(scroll.clipBehavior, Clip.hardEdge, reason: '$screen');
      if (screen is RiderRegistration) {
        expect(
          tester.widget<Text>(find.text("Let's get Started")).style?.fontFamily,
          'Boing',
        );
      }
    }
  });

  testWidgets('rider detail pages use the shared navigation decoration', (
    tester,
  ) async {
    const screens = <Widget>[
      RiderSupportTickets(tickets: []),
      RiderPersonalInformation(information: PersonalInformation()),
      RiderPayoutMethod(),
      RiderReviews(),
      RiderIdentityVerification(verified: true),
      RiderVehicle(vehicles: []),
    ];
    for (final screen in screens) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      expect(
        find.byType(RiderHeaderControls),
        findsOneWidget,
        reason: '$screen',
      );
      expect(
        find.byType(ShellCornerPattern),
        findsOneWidget,
        reason: '$screen',
      );
      expect(find.byTooltip('Back'), findsOneWidget, reason: '$screen');
    }
  });

  testWidgets('settings headers align the same pattern at the screen edge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<Rect> patternRect(double inset) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
              child: RiderPageHeader(
                title: 'Settings',
                subtitle: 'Preferences',
                horizontalInset: inset,
                onBack: () {},
              ),
            ),
          ),
        ),
      );
      final pattern = find.descendant(
        of: find.byType(ShellCornerPattern),
        matching: find.byType(CustomPaint),
      );
      return tester.getRect(pattern);
    }

    expect(await patternRect(18), await patternRect(20));
  });
  testWidgets('shell corner is present on each tab and scrolls with content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: RiderHome()));
    for (final tab in ['Home', 'Earnings', 'Deliveries', 'Account']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ShellCornerPattern), findsOneWidget, reason: tab);
      expect(
        tester.getBottomLeft(find.byType(ShellCornerPattern)).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byTooltip('Notifications')).dy,
        ),
      );
    }
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.byType(ShellCornerPattern), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('home content is clipped between system and navigation bars', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(const MaterialApp(home: RiderHome()));
    final list = find.byType(ListView).first;
    expect(tester.widget<ListView>(list).clipBehavior, Clip.hardEdge);
    final bounds = tester.getRect(list);
    expect(bounds.top, greaterThanOrEqualTo(24));
    expect(
      bounds.bottom,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(NavigationBar)).dy),
    );
    await tester.drag(list, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.widget<ListView>(list).clipBehavior, Clip.hardEdge);
  });
  testWidgets('settings uses the same corner pattern', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderHome()));
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Account'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
  });
}
