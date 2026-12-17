import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_social_sign_in.dart';

class _Identity implements SocialIdentity {
  _Identity(this.appleSupported);
  @override
  final bool appleSupported;
  @override
  Future<SocialCredential?> google() async => null;
  @override
  Future<SocialCredential?> apple() async => null;
}

void main() {
  testWidgets('uses the Google brand asset and offers Apple when supported', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RiderSocialButtons(identity: _Identity(true)))));
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Apple'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, 'assets/brand/google-sign-in.png');
    await tester.tap(find.text('Continue with Apple'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides Apple when unavailable', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RiderSocialButtons(identity: _Identity(false)))));
    expect(find.text('Continue with Apple'), findsNothing);
  });
}
