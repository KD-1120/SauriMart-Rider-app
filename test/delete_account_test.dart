import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_social_sign_in.dart';
import 'package:saurimart_rider/features/settings/delete_account.dart';

class _Gateway implements AccountDeletionGateway {
  _Gateway(this._options);
  final AccountDeletionOptions _options;
  AccountDeletionProof? deleted;
  int codesSent = 0;
  @override
  Future<AccountDeletionOptions> options() async => _options;
  @override
  Future<void> sendCode() async => codesSent++;
  @override
  Future<void> delete(AccountDeletionProof proof) async => deleted = proof;
}

class _Identity implements SocialIdentity {
  _Identity({this.appleSupported = false});
  @override
  final bool appleSupported;
  int googleCalls = 0, appleCalls = 0;
  @override
  Future<SocialCredential?> google() async {
    googleCalls++;
    return const SocialCredential('GOOGLE', 'fresh-google-token');
  }

  @override
  Future<SocialCredential?> apple() async {
    appleCalls++;
    return const SocialCredential('APPLE', 'fresh-apple-token', nonce: 'raw', authorizationCode: 'auth-code');
  }
}

void main() {
  Future<({_Gateway gateway, _Identity identity, List<bool> deleted})> open(
    WidgetTester tester,
    AccountDeletionOptions options, {
    bool appleSupported = false,
  }) async {
    final gateway = _Gateway(options);
    final identity = _Identity(appleSupported: appleSupported);
    final deleted = <bool>[];
    await tester.pumpWidget(MaterialApp(
      home: RiderDeleteAccount(gateway: gateway, identity: identity, onDeleted: () async => deleted.add(true)),
    ));
    await tester.pumpAndSettle();
    return (gateway: gateway, identity: identity, deleted: deleted);
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('delete-understood')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-understood')));
    await tester.pump();
  }

  FilledButton button(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('delete-confirm')));

  testWidgets('a Google-only rider confirms with a fresh Google sign-in instead of a password', (tester) async {
    final t = await open(tester, const AccountDeletionOptions(methods: {'google', 'email_code'}, emailHint: 'a•••@example.com'));
    expect(find.text('Enter my password'), findsNothing);
    expect(find.text('Sign in with Google again'), findsOneWidget);

    await confirm(tester);
    await tester.ensureVisible(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();

    expect(t.identity.googleCalls, 1);
    expect(t.gateway.deleted!.toJson(), {'provider': 'GOOGLE', 'id_token': 'fresh-google-token'});
    expect(t.deleted, [true]);
  });

  testWidgets('the emailed code works when the provider is not available', (tester) async {
    final t = await open(tester, const AccountDeletionOptions(methods: {'apple', 'email_code'}, emailHint: 'a•••@example.com'));
    // Apple sign-in is not available on this device, so only the email code is offered.
    expect(find.text('Sign in with Apple again'), findsNothing);
    expect(find.textContaining('a•••@example.com'), findsOneWidget);

    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(t.gateway.codesSent, 1);
    await tester.enterText(find.byKey(const Key('delete-email-code')), '123456');
    await confirm(tester);
    // The "code sent" notice may sit over the button, so press it directly.
    expect(button(tester).onPressed, isNotNull);
    button(tester).onPressed!();
    await tester.pumpAndSettle();

    expect(t.gateway.deleted!.toJson(), {'email_code': '123456'});
  });

  testWidgets('Apple confirmation sends the authorization code so Apple tokens can be revoked', (tester) async {
    final t = await open(tester, const AccountDeletionOptions(methods: {'apple'}), appleSupported: true);
    await confirm(tester);
    await tester.ensureVisible(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(t.identity.appleCalls, 1);
    expect(t.gateway.deleted!.toJson(), {'provider': 'APPLE', 'id_token': 'fresh-apple-token', 'nonce': 'raw', 'authorization_code': 'auth-code'});
  });

  testWidgets('the authenticator code is required when two-step verification is on', (tester) async {
    final t = await open(tester, const AccountDeletionOptions(methods: {'password'}, totpRequired: true));
    await tester.enterText(find.byKey(const Key('delete-password')), 'CorrectHorse1');
    await confirm(tester);
    expect(button(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('delete-totp')), '654321');
    await tester.pump();
    expect(button(tester).onPressed, isNotNull);
    await tester.ensureVisible(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(t.gateway.deleted!.toJson(), {'password': 'CorrectHorse1', 'totp_code': '654321'});
  });

  testWidgets('nothing is deleted until the rider ticks that they understand', (tester) async {
    await open(tester, const AccountDeletionOptions(methods: {'password'}));
    await tester.enterText(find.byKey(const Key('delete-password')), 'CorrectHorse1');
    await tester.pump();
    expect(button(tester).onPressed, isNull);
  });

  testWidgets('an account with no usable method is told to contact support', (tester) async {
    await open(tester, const AccountDeletionOptions(methods: {'apple'}));
    expect(find.textContaining('Contact support'), findsOneWidget);
  });
}
