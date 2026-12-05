import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_sign_in.dart';
import 'package:saurimart_rider/l10n/l10n.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

import 'support/stub_delivery_server.dart';

/// Device smoke test: password sign-in → email code → home, against the
/// in-process stub server. Build it pointed at the stub:
///
///   flutter test integration_test \
///     --dart-define=DELIVERY_API_URL=http://127.0.0.1:8787
///
/// The stub runs inside the app process, so 127.0.0.1 is the device itself
/// (emulator or phone); no host networking is involved.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const stubPort = 8787;
  final pointedAtStub = RiderSession.baseUrl == 'http://127.0.0.1:$stubPort';

  testWidgets('a rider signs in with an email code and reaches home', (tester) async {
    final server = await StubDeliveryServer.start(port: stubPort);
    addTearDown(server.close);
    await RiderSession.instance.clear();

    await tester.pumpWidget(MaterialApp(
      theme: riderTheme,
      localizationsDelegates: riderLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const RiderSignIn(),
    ));
    await tester.pumpAndSettle();

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'ama@example.com');
    await tester.enterText(fields.at(1), 'secret-pass-1');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(server.requests.map((r) => r.path), contains('/rider/auth/login'));

    // The code screen has one field per digit.
    final digits = find.byType(EditableText);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(digits.at(i), '123456'[i]);
      await tester.pump();
    }
    if (find.text('Verify').evaluate().isNotEmpty) {
      await tester.tap(find.text('Verify'));
    } else {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(RiderSession.instance.signedIn, isTrue);
    expect(RiderSession.instance.riderId, 'rider-smoke');
    // Home loaded its data with the new token.
    final authed = server.requests.where((r) => r.path == '/rider/me' && r.auth != null);
    expect(authed, isNotEmpty);
    await RiderSession.instance.clear();
  }, skip: !pointedAtStub);
}
