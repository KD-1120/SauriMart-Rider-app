import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_sign_in.dart';
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';
import 'package:saurimart_rider/features/auth/rider_reset_password.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';
import 'package:saurimart_rider/features/referrals/rider_referrals.dart';
import 'package:saurimart_rider/features/earnings/rider_delivery_log.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

void main() {
  testWidgets('navigation uses filled icons and no selected background', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: riderTheme, home: const RiderHome()),
    );
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.indicatorColor, Colors.transparent);
    final destinations = bar.destinations.cast<NavigationDestination>();
    expect(destinations.map((item) => (item.selectedIcon as Icon).icon), [
      Icons.home,
      Icons.account_balance_wallet,
      Icons.calendar_month,
      Icons.person,
    ]);
    for (final label in ['Earnings', 'Deliveries', 'Account', 'Home']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
  });
  testWidgets('main screens fit a small phone with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget app(Widget home) => MaterialApp(
      theme: riderTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.25)),
        child: child!,
      ),
      home: home,
    );
    await tester.pumpWidget(app(const RiderHome()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Home');
    for (final label in ['Earnings', 'Deliveries', 'Account']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    await tester.pumpWidget(app(const RiderSignIn()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  final detailScreens = <String, Widget>{
    'Registration': const RiderRegistration(),
    'Forgot password': const RiderForgotPassword(),
    'Verification': const RiderVerifyCode(),
    'Reset password': const RiderResetPassword(),
    'Personal information': const RiderPersonalInformation(
      information: PersonalInformation(
        firstName: 'KD',
        email: 'kd@example.com',
      ),
    ),
    'Referrals': const RiderReferrals(),
    'Delivery log': const RiderDeliveryLog(entries: []),
  };
  for (final entry in detailScreens.entries) {
    testWidgets('${entry.key} fits a compact phone with enlarged text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: riderTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.25)),
            child: child!,
          ),
          home: entry.value,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: entry.key);
      if (find.byType(ListView).evaluate().isNotEmpty) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -900));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: entry.key);
      }
    });
  }
}
