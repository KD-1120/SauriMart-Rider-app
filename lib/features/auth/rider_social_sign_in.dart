import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../services/rider_services.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../home/server_rider_home.dart';
import '../onboarding/rider_onboarding.dart';
import 'rider_auth_code.dart';
import '../../l10n/l10n.dart';
import '../../shared/design/design.dart';

/// A verified provider assertion to send to `POST /rider/auth/social`.
class SocialCredential {
  const SocialCredential(this.provider, this.idToken, {this.nonce, this.authorizationCode});

  /// GOOGLE or APPLE.
  final String provider;
  final String idToken;

  /// Apple only: the raw nonce whose SHA-256 Apple signed into the token.
  final String? nonce;

  /// Apple only: the one-time authorization code. Account deletion sends it
  /// so the server can revoke SauriMart's Apple tokens.
  final String? authorizationCode;
}

/// Obtains Google and Apple ID tokens; tests supply a fake.
abstract class SocialIdentity {
  /// Null when the rider cancels.
  Future<SocialCredential?> google();
  Future<SocialCredential?> apple();
  bool get appleSupported;
}

/// Web OAuth client of Firebase project saurimart-dispatch. Google issues
/// the ID token for this audience on Android and iOS, so delivery-service
/// needs only `GOOGLE_OAUTH_WEB_CLIENT_ID` set to the same value.
const googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: '734155447543-8kgak571fj6ebudp90bti996p1a99cen.apps.googleusercontent.com',
);

/// iOS OAuth client (REVERSED_CLIENT_ID in GoogleService-Info.plist).
const googleIosClientId = String.fromEnvironment(
  'GOOGLE_IOS_CLIENT_ID',
  defaultValue: '734155447543-d66hdmim47ad9dogbfsmqmvg2cvdmmai.apps.googleusercontent.com',
);

// Android requires an Apple Services ID and an Apple-registered HTTPS callback.
const appleServicesId = String.fromEnvironment('APPLE_SERVICES_ID');
const appleRedirectUrl = String.fromEnvironment('APPLE_REDIRECT_URL');

class NativeSocialIdentity implements SocialIdentity {
  const NativeSocialIdentity();

  static Future<void>? _googleReady;

  @override
  bool get appleSupported => !kIsWeb && (Platform.isIOS ||
      (Platform.isAndroid && appleServicesId.isNotEmpty &&
          Uri.tryParse(appleRedirectUrl)?.scheme == 'https' &&
          Uri.tryParse(appleRedirectUrl)?.host.isNotEmpty == true));

  @override
  Future<SocialCredential?> google() async {
    final signIn = GoogleSignIn.instance;
    await (_googleReady ??= signIn.initialize(
      clientId: !kIsWeb && Platform.isIOS ? googleIosClientId : null,
      serverClientId: googleServerClientId,
    ));
    try {
      final account = await signIn.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw StateError('Google returned no ID token');
      return SocialCredential('GOOGLE', token);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<SocialCredential?> apple() async {
    final random = Random.secure();
    final raw = base64Url.encode(List<int>.generate(32, (_) => random.nextInt(256))).replaceAll('=', '');
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: sha256.convert(utf8.encode(raw)).toString(),
        webAuthenticationOptions: !kIsWeb && Platform.isAndroid
            ? WebAuthenticationOptions(clientId: appleServicesId, redirectUri: Uri.parse(appleRedirectUrl))
            : null,
      );
      final token = credential.identityToken;
      if (token == null || token.isEmpty) throw StateError('Apple returned no identity token');
      return SocialCredential('APPLE', token, nonce: raw, authorizationCode: credential.authorizationCode);
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}

/// Runs a provider sign-in and routes the rider: home when signed in, the
/// authenticator screen when 2FA is on, the email step for a new link.
Future<void> runSocialSignIn(
  BuildContext context, {
  required bool apple,
  SocialIdentity identity = const NativeSocialIdentity(),
  RiderSession? session,
}) async {
  final api = session ?? RiderSession.instance;
  final navigator = Navigator.of(context);
  final providerName = apple ? 'Apple' : 'Google';
  try {
    final credential = apple ? await identity.apple() : await identity.google();
    if (credential == null) return;
    final result = await api.socialSignIn(credential.provider, credential.idToken, nonce: credential.nonce);
    if (!context.mounted) return;
    switch (result) {
      case SocialSignedIn():
        navigator.pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(builder: (_) => const ServerRiderHome()),
          (_) => false,
        );
      case SocialSecondFactor(:final otpToken):
        navigator.push<void>(MaterialPageRoute<void>(
          builder: (_) => RiderVerifyCode(otpToken: otpToken, authenticator: true),
        ));
      case SocialEmailRequired():
        navigator.push<void>(MaterialPageRoute<void>(
          builder: (_) => RiderSocialEmail(start: result, providerName: providerName, session: api),
        ));
    }
  } catch (error) {
    if (!context.mounted) return;
    showRiderNotice(
      context,
      type: RiderNoticeType.error,
      title: context.l10n.socialSignInCouldNotContinueWith(providerName),
      message: riderErrorMessage(
        error,
        unauthorized: 'Your $providerName sign-in could not be verified. Please try again.',
        fallback: 'Please check your connection and try again.',
      ),
    );
  }
}

/// "Continue with Google / Apple" buttons, shown on sign-in and registration.
class RiderSocialButtons extends StatelessWidget {
  const RiderSocialButtons({super.key, this.identity = const NativeSocialIdentity()});
  final SocialIdentity identity;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Row(
        children: [
          Expanded(child: Divider()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('or', style: TextStyle(color: RiderColors.inkSlate)),
          ),
          Expanded(child: Divider()),
        ],
      ),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: () => runSocialSignIn(context, apple: false, identity: identity),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1F1F1F),
          side: const BorderSide(color: Color(0xFF747775)),
        ),
        icon: Image.asset('assets/brand/google-sign-in.png', width: 20, height: 20, fit: BoxFit.contain, excludeFromSemantics: true),
        label: Text(context.l10n.socialSignInContinueWithGoogle),
      ),
      if (identity.appleSupported) ...[
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => runSocialSignIn(context, apple: true, identity: identity),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.apple),
          label: Text(context.l10n.socialSignInContinueWithApple),
        ),
      ],
    ],
  );
}

/// Links a Google/Apple sign-in to an account by email: confirm the address
/// with a code; a new account also gives a phone number and country.
class RiderSocialEmail extends StatefulWidget {
  const RiderSocialEmail({
    super.key,
    required this.start,
    required this.providerName,
    this.session,
  });
  final SocialEmailRequired start;
  final String providerName;
  final RiderSession? session;

  @override
  State<RiderSocialEmail> createState() => _RiderSocialEmailState();
}

class _RiderSocialEmailState extends State<RiderSocialEmail> {
  late final _email = TextEditingController(text: widget.start.email ?? '');
  final _code = TextEditingController();
  final _phone = TextEditingController();
  bool _codeSent = false, _needsPhone = false, _busy = false;
  String _country = 'GH';

  RiderSession get _api => widget.session ?? RiderSession.instance;

  @override
  void initState() {
    super.initState();
    for (final c in [_email, _code, _phone]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _phoneValid => (_country == 'GH'
          ? RegExp(r'^0?[1-9][0-9]{8}$')
          : RegExp(r'^0?[1-9][0-9]{9}$'))
      .hasMatch(_phone.text.trim());

  String get _e164 {
    final local = _phone.text.trim();
    return '${_country == 'GH' ? '+233' : '+234'}${local.startsWith('0') ? local.substring(1) : local}';
  }

  bool get _canSubmit => !_busy && (!_codeSent
      ? riderEmailPattern.hasMatch(_email.text.trim())
      : RegExp(r'^\d{6}$').hasMatch(_code.text.trim()) && (!_needsPhone || _phoneValid));

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _busy = true);
    try {
      if (!_codeSent) {
        await _api.socialRequestEmail(widget.start.signupToken, _email.text.trim());
        if (mounted) setState(() => _codeSent = true);
        return;
      }
      final result = await _api.socialComplete(
        widget.start.signupToken,
        _email.text.trim(),
        _code.text.trim(),
        phone: _needsPhone ? _e164 : null,
        country: _needsPhone ? _country : null,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      switch (result) {
        case SocialSecondFactor(:final otpToken):
          navigator.pushReplacement<void, void>(MaterialPageRoute<void>(
            builder: (_) => RiderVerifyCode(otpToken: otpToken, authenticator: true),
          ));
        default:
          if (_needsPhone) {
            try {
              await _api.saveOnboardingProgress(_country, 0);
            } catch (_) {/* Setup stays available from home. */}
          }
          navigator.pushAndRemoveUntil<void>(
            MaterialPageRoute<void>(
              builder: (_) => _needsPhone ? RiderOnboarding(country: _country) : const ServerRiderHome(),
            ),
            (_) => false,
          );
      }
    } on RiderApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'PHONE_REQUIRED') {
        setState(() => _needsPhone = true);
        return;
      }
      showRiderNotice(
        context,
        type: RiderNoticeType.error,
        title: context.l10n.socialSignInCouldNotContinue,
        message: switch (error.code) {
          'PHONE_IN_USE' => 'This phone number is already on a SauriMart Rider account. Sign in to that account with its email instead.',
          _ => riderErrorMessage(
            error,
            unauthorized: _codeSent
                ? 'The code may be incorrect or expired. Check it and try again.'
                : 'Your sign-in expired. Go back and continue with ${widget.providerName} again.',
            fallback: 'Please check your connection and try again.',
          ),
        },
      );
    } catch (error) {
      if (mounted) {
        showRiderNotice(context, type: RiderNoticeType.error, title: context.l10n.socialSignInCouldNotContinue,
            message: context.l10n.commonPleaseCheckYourConnectionAnd);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const RiderHeaderBar(),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            _needsPhone ? 'Create your rider account' : 'Confirm your email',
            style: const TextStyle(fontFamily: 'Boing', fontSize: 30),
          ),
          const SizedBox(height: 8),
          Text(
            _needsPhone
                ? 'Add the phone number customers and dispatch can reach you on.'
                : _codeSent
                ? 'Enter the 6-digit code we sent to ${_email.text.trim()}.'
                : 'We’ll email you a code to connect ${widget.providerName} to your SauriMart Rider account.',
            style: const TextStyle(color: RiderColors.inkSecondary),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _email,
            enabled: !_codeSent && !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(labelText: context.l10n.socialSignInEmailAddress, prefixIcon: Icon(Icons.mail_outline)),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              enabled: !_busy && !_needsPhone,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(labelText: context.l10n.socialSignInVerificationCode, prefixIcon: Icon(Icons.pin_outlined), counterText: ''),
            ),
          ],
          if (_needsPhone) ...[
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'GH', label: Text(context.l10n.socialSignInGhana)),
                ButtonSegment(value: 'NG', label: Text(context.l10n.socialSignInNigeria)),
              ],
              selected: {_country},
              onSelectionChanged: _busy ? null : (v) => setState(() => _country = v.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _phone,
              enabled: !_busy,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.l10n.socialSignInPhoneNumber,
                prefixText: _country == 'GH' ? '+233 ' : '+234 ',
                prefixIcon: const Icon(Icons.phone_outlined),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canSubmit ? _submit : null,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            child: Text(_busy ? 'Please wait…' : !_codeSent ? 'Send code' : _needsPhone ? 'Create account' : 'Continue'),
          ),
          if (_codeSent && !_needsPhone)
            TextButton(
              onPressed: _busy ? null : () => setState(() {
                _codeSent = false;
                _code.clear();
              }),
              child: Text(context.l10n.socialSignInUseADifferentEmail),
            ),
        ],
      ),
    ),
  );
}
