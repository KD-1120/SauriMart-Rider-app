import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/features/onboarding/rider_onboarding.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/shared/rider_money.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';
import 'package:saurimart_rider/services/rider_services.dart';

void main() {
  test('onboarding progress can be restored and cleared', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await RiderSession.instance.saveOnboardingProgress('NG', 4);
    final progress = await RiderSession.instance.readOnboardingProgress();
    expect(progress?.country, 'NG');
    expect(progress?.page, 4);
    await RiderSession.instance.clearOnboardingProgress();
    expect(await RiderSession.instance.readOnboardingProgress(), isNull);
  });
  testWidgets('registration allows choosing Nigeria', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderRegistration()));
    await tester.ensureVisible(find.byType(RiderDropdown<String>));
    await tester.tap(find.byType(RiderDropdown<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nigeria (+234)'));
    await tester.pumpAndSettle();
    expect(find.text('Nigeria (+234)'), findsOneWidget);
  });

  testWidgets('new rider can skip tour and each setup step', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderOnboarding(country: 'NG', onFinished: () => finished = true),
      ),
    );
    expect(find.text('Account created successfully!'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your identity'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Add your vehicle'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nigerian bank account'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('You’re ready to explore'), findsOneWidget);
    await tester.tap(find.text('Go to Home'));
    expect(finished, isTrue);
  });

  testWidgets('Nigeria payout form offers bank only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderPayoutMethod(country: 'NG')),
    );
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(find.text('Bank details'), findsOneWidget);
    expect(find.text('Mobile Money provider'), findsNothing);
    expect(find.text('Mobile Money'), findsNothing);
  });

  testWidgets('unverified riders are prompted and cannot go online', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RiderHome()));
    expect(find.text('Complete your profile'), findsOneWidget);
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Complete verification'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });

  test('currencies are localized without converting values', () {
    expect(riderCurrencySymbol('NGN'), '₦');
    expect(riderCurrencySymbol('GHS'), 'GH₵');
  });
}
