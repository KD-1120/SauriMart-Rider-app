import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/settings/rider_two_factor.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class FakeTwoFactor implements TwoFactorGateway {
  TwoFactorStatus current = const TwoFactorStatus(enabled: false);
  String? confirmedWith;
  ({String? code, String? recoveryCode, String? password})? disabledWith;
  bool rejectConfirm = false;

  @override
  Future<TwoFactorStatus> status() async => current;

  @override
  Future<TwoFactorSetup> setup() async =>
      const TwoFactorSetup(secret: 'JBSWY3DPEHPK3PXP', otpauthUri: 'otpauth://totp/SauriMart%20Rider:ama?secret=JBSWY3DPEHPK3PXP');

  @override
  Future<List<String>> confirm(String code) async {
    if (rejectConfirm) throw RiderApiException('x', statusCode: 401, code: 'INVALID_TOTP');
    confirmedWith = code;
    current = TwoFactorStatus(enabled: true, confirmedAt: DateTime(2026, 12, 4), recoveryCodesRemaining: 10);
    return [for (var i = 0; i < 10; i++) 'AAAAA-BBBB$i'];
  }

  @override
  Future<void> disable({String? code, String? recoveryCode, String? password}) async {
    disabledWith = (code: code, recoveryCode: recoveryCode, password: password);
    current = const TwoFactorStatus(enabled: false);
  }

  @override
  Future<List<String>> regenerate({String? code, String? recoveryCode, String? password}) async =>
      [for (var i = 0; i < 10; i++) 'CCCCC-DDDD$i'];
}

void main() {
  Future<void> pump(WidgetTester tester, FakeTwoFactor gateway) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: RiderTwoFactorScreen(gateway: gateway)));
    await tester.pumpAndSettle();
  }

  testWidgets('sets up the authenticator: QR, code, recovery codes that must be acknowledged', (tester) async {
    final gateway = FakeTwoFactor();
    await pump(tester, gateway);
    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.text('Set up authenticator app'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Authenticator QR code'), findsOneWidget);
    expect(find.text('JBSW Y3DP EHPK 3PXP'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('totp-confirm-field')), '123456');
    await tester.pump();
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(gateway.confirmedWith, '123456');
    expect(find.text('AAAAA-BBBB0'), findsOneWidget);
    // Done stays disabled until the rider confirms they saved the codes.
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Done')).onPressed, isNull);
    await tester.tap(find.text('I’ve saved my recovery codes'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('a wrong first code keeps 2FA off and explains why', (tester) async {
    final gateway = FakeTwoFactor()..rejectConfirm = true;
    await pump(tester, gateway);
    await tester.tap(find.text('Set up authenticator app'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('totp-confirm-field')), '000000');
    await tester.pump();
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(find.text('That code isn’t right. Check your authenticator app and try again.'), findsOneWidget);
  });

  testWidgets('turning it off asks for the password and a current code', (tester) async {
    final gateway = FakeTwoFactor()..current = const TwoFactorStatus(enabled: true, recoveryCodesRemaining: 2);
    await pump(tester, gateway);
    expect(find.text('Only 2 recovery codes left. Consider creating new ones.'), findsOneWidget);
    await tester.tap(find.text('Turn off two-step verification'));
    await tester.pumpAndSettle();
    final turnOff = find.widgetWithText(FilledButton, 'Turn off');
    expect(tester.widget<FilledButton>(turnOff).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'secret pass');
    await tester.enterText(find.widgetWithText(TextField, '6-digit code from your app'), '654321');
    await tester.pump();
    await tester.tap(turnOff);
    await tester.pumpAndSettle();
    expect(gateway.disabledWith, (code: '654321', recoveryCode: null, password: 'secret pass'));
    expect(find.text('Off'), findsOneWidget);
  });

  test('maps server 2FA errors to guidance', () {
    expect(twoFactorErrorMessage(RiderApiException('x', statusCode: 401, code: 'TOTP_LOCKED')), contains('15 minutes'));
    expect(twoFactorErrorMessage(RiderApiException('x', statusCode: 401, code: 'TOTP_REUSED')), contains('already used'));
  });
}
