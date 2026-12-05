import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526581);

/// Two-step verification state (`GET /rider/auth/2fa`).
class TwoFactorStatus {
  const TwoFactorStatus({
    required this.enabled,
    this.confirmedAt,
    this.recoveryCodesRemaining = 0,
    this.passwordRequired = true,
  });

  static TwoFactorStatus fromJson(Object? json) {
    if (json is! Map) return const TwoFactorStatus(enabled: false);
    return TwoFactorStatus(
      enabled: json['enabled'] == true,
      confirmedAt: json['confirmed_at'] is String ? DateTime.tryParse(json['confirmed_at'] as String)?.toLocal() : null,
      recoveryCodesRemaining: (json['recovery_codes_remaining'] as num?)?.toInt() ?? 0,
      passwordRequired: json['password_required'] != false,
    );
  }

  final bool enabled;
  final DateTime? confirmedAt;
  final int recoveryCodesRemaining;

  /// Turning it off or replacing codes also asks for the account password.
  final bool passwordRequired;
}

/// A started enrolment: the secret to add to an authenticator app.
class TwoFactorSetup {
  const TwoFactorSetup({required this.secret, required this.otpauthUri});
  final String secret, otpauthUri;
}

/// delivery-service `/rider/auth/2fa` endpoints. Tests supply a fake.
abstract class TwoFactorGateway {
  Future<TwoFactorStatus> status();
  Future<TwoFactorSetup> setup();

  /// Confirms with the first code and returns the recovery codes (shown once).
  Future<List<String>> confirm(String code);
  Future<void> disable({String? code, String? recoveryCode, String? password});
  Future<List<String>> regenerate({String? code, String? recoveryCode, String? password});
}

class ServerTwoFactorGateway implements TwoFactorGateway {
  ServerTwoFactorGateway(this.session);
  final RiderSession session;

  List<String> _codes(Object? body) {
    final codes = body is Map ? body['recovery_codes'] : null;
    return [if (codes is List) for (final c in codes) if (c is String) c];
  }

  Map<String, dynamic> _proof(String? code, String? recoveryCode, String? password) => {
    if (code != null && code.isNotEmpty) 'otp': code,
    if (recoveryCode != null && recoveryCode.isNotEmpty) 'recovery_code': recoveryCode,
    if (password != null && password.isNotEmpty) 'password': password,
  };

  @override
  Future<TwoFactorStatus> status() async => TwoFactorStatus.fromJson(await session.get('/rider/auth/2fa'));

  @override
  Future<TwoFactorSetup> setup() async {
    final body = await session.post('/rider/auth/2fa/setup', {});
    if (body is! Map || body['secret'] is! String || body['otpauth_uri'] is! String) {
      throw const FormatException('Invalid 2FA setup');
    }
    return TwoFactorSetup(secret: body['secret'] as String, otpauthUri: body['otpauth_uri'] as String);
  }

  @override
  Future<List<String>> confirm(String code) async =>
      _codes(await session.post('/rider/auth/2fa/confirm', {'otp': code}));

  @override
  Future<void> disable({String? code, String? recoveryCode, String? password}) async {
    // Turning 2FA off ends every session; the service signs this device in
    // again with fresh tokens so the rider stays signed in here.
    await session.adoptTokens(
      await session.post('/rider/auth/2fa/disable', _proof(code, recoveryCode, password)),
    );
  }

  @override
  Future<List<String>> regenerate({String? code, String? recoveryCode, String? password}) async =>
      _codes(await session.post('/rider/auth/2fa/recovery-codes', _proof(code, recoveryCode, password)));
}

/// Rider-facing text for a 2FA error.
String twoFactorErrorMessage(Object error) {
  if (error is RiderApiException) {
    switch (error.code) {
      case 'INVALID_TOTP':
        return 'That code isn’t right. Check your authenticator app and try again.';
      case 'TOTP_REUSED':
        return 'That code was already used. Wait for the next code.';
      case 'TOTP_LOCKED':
        return 'Too many attempts. Wait 15 minutes, then try again.';
      case 'INVALID_RECOVERY_CODE':
        return 'That recovery code isn’t valid or was already used.';
      case 'INVALID_PASSWORD':
        return 'Your password is incorrect.';
    }
  }
  return riderErrorMessage(error, fallback: 'Something went wrong. Please try again.');
}

/// Security › Two-step verification: status, set-up and management.
class RiderTwoFactorScreen extends StatefulWidget {
  const RiderTwoFactorScreen({super.key, required this.gateway});
  final TwoFactorGateway gateway;

  @override
  State<RiderTwoFactorScreen> createState() => _RiderTwoFactorScreenState();
}

class _RiderTwoFactorScreenState extends State<RiderTwoFactorScreen> {
  TwoFactorStatus? _status;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await widget.gateway.status();
      if (mounted) setState(() => (_status = status, _error = null));
    } catch (error) {
      if (mounted) setState(() => _error = twoFactorErrorMessage(error));
    }
  }

  Future<void> _setUp() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _TwoFactorSetupScreen(gateway: widget.gateway)),
    );
    if (changed == true) await _load();
  }

  Future<void> _manage({required bool disable}) async {
    final status = _status;
    if (status == null) return;
    final proof = await showModalBottomSheet<_Proof>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProofSheet(
        title: disable ? 'Turn off two-step verification' : 'Create new recovery codes',
        action: disable ? 'Turn off' : 'Create codes',
        passwordRequired: status.passwordRequired,
      ),
    );
    if (proof == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (disable) {
        await widget.gateway.disable(code: proof.code, recoveryCode: proof.recoveryCode, password: proof.password);
        if (mounted) {
          showRiderNotice(context, type: RiderNoticeType.success, title: context.l10n.twoFactorTwoStepVerificationIsOff, message: context.l10n.twoFactorSignInUsesEmailedCodes);
        }
      } else {
        final codes = await widget.gateway.regenerate(code: proof.code, recoveryCode: proof.recoveryCode, password: proof.password);
        if (mounted) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => RecoveryCodesScreen(codes: codes, replaced: true)),
          );
        }
      }
      await _load();
    } catch (error) {
      if (mounted) {
        showRiderNotice(context, type: RiderNoticeType.error, title: context.l10n.twoFactorCouldnTConfirmItS, message: twoFactorErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      backgroundColor: riderSurface,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              RiderPageHeader(
                title: context.l10n.twoFactorTwoStepVerification,
                subtitle: context.l10n.twoFactorUseAnAuthenticatorAppAs,
                onBack: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 20),
              if (status == null && _error == null)
                const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: riderAccent)))
              else if (status == null)
                Column(children: [RiderInlineNotice(message: _error!), TextButton(onPressed: _load, child: Text(context.l10n.commonTryAgain))])
              else ...[
                _StatusCard(status: status),
                const SizedBox(height: 18),
                if (!status.enabled) ...[
                  const _Point(Icons.phone_android_rounded, 'Install an authenticator app such as Google Authenticator or Microsoft Authenticator.'),
                  const _Point(Icons.qr_code_scanner_rounded, 'Scan the QR code SauriMart shows you, then enter the 6-digit code.'),
                  const _Point(Icons.key_rounded, 'Save your recovery codes somewhere safe in case you lose your phone.'),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _setUp,
                    style: FilledButton.styleFrom(backgroundColor: riderAccent, minimumSize: const Size.fromHeight(52)),
                    child: Text(context.l10n.twoFactorSetUpAuthenticatorApp),
                  ),
                ] else ...[
                  if (status.recoveryCodesRemaining <= 3)
                    RiderInlineNotice(
                      message: status.recoveryCodesRemaining == 0
                          ? 'You have no recovery codes left. Create new ones so you can still sign in if you lose your phone.'
                          : 'Only ${status.recoveryCodesRemaining} recovery code${status.recoveryCodesRemaining == 1 ? '' : 's'} left. Consider creating new ones.',
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _manage(disable: false),
                    icon: const Icon(Icons.key_rounded),
                    label: Text(context.l10n.twoFactorCreateNewRecoveryCodes),
                    style: OutlinedButton.styleFrom(foregroundColor: riderInk, minimumSize: const Size.fromHeight(50)),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : () => _manage(disable: true),
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFAF322B), minimumSize: const Size.fromHeight(46)),
                    child: Text(context.l10n.twoFactorTurnOffTwoStepVerification),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});
  final TwoFactorStatus status;

  @override
  Widget build(BuildContext context) {
    final on = status.enabled;
    final since = status.confirmedAt;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFE8F6EC) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on ? const Color(0xFFB7E0C3) : riderBorder),
      ),
      child: Row(
        children: [
          Icon(on ? Icons.verified_user_rounded : Icons.shield_outlined, color: on ? const Color(0xFF11783D) : riderAccent, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(on ? 'On' : 'Off', style: const TextStyle(fontFamily: 'Boing', fontSize: 20, color: riderInk)),
                Text(
                  on
                      ? 'Sign-in asks for a code from your authenticator app${since == null ? '' : ' (since ${since.day}/${since.month}/${since.year})'}. ${status.recoveryCodesRemaining} recovery codes left.'
                      : 'Sign-in uses a code sent to your email.',
                  style: const TextStyle(color: _muted, fontSize: 13, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: riderAccent),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(color: riderInk, height: 1.35))),
      ],
    ),
  );
}

/// QR code and setup key, then the first code to confirm.
class _TwoFactorSetupScreen extends StatefulWidget {
  const _TwoFactorSetupScreen({required this.gateway});
  final TwoFactorGateway gateway;
  @override
  State<_TwoFactorSetupScreen> createState() => _TwoFactorSetupScreenState();
}

class _TwoFactorSetupScreenState extends State<_TwoFactorSetupScreen> {
  late final Future<TwoFactorSetup> _setup = widget.gateway.setup();
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_code.text.length != 6 || _busy) return;
    setState(() => (_busy = true, _error = null));
    try {
      final codes = await widget.gateway.confirm(_code.text);
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => RecoveryCodesScreen(codes: codes)));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = twoFactorErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    appBar: AppBar(backgroundColor: riderSurface, title: Text(context.l10n.twoFactorSetUpAuthenticator)),
    body: FutureBuilder<TwoFactorSetup>(
      future: _setup,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(color: riderAccent));
        }
        if (snapshot.hasError) {
          return Padding(padding: const EdgeInsets.all(20), child: RiderInlineNotice(message: twoFactorErrorMessage(snapshot.error!)));
        }
        final setup = snapshot.requireData;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(context.l10n.twoFactor1ScanThisQrCode, style: TextStyle(fontFamily: 'Boing', fontSize: 17, color: riderInk)),
            const SizedBox(height: 4),
            Text(context.l10n.twoFactorInYourAuthenticatorAppAdd, style: TextStyle(color: _muted)),
            const SizedBox(height: 14),
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: riderBorder)),
                child: QrImageView(data: setup.otpauthUri, size: 200, semanticsLabel: context.l10n.twoFactorAuthenticatorQrCode),
              ),
            ),
            const SizedBox(height: 14),
            Text(context.l10n.twoFactorCanTScanEnterThis, style: TextStyle(color: _muted)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    _grouped(setup.secret),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 15, color: riderInk, letterSpacing: 1),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.twoFactorCopySetupKey,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: setup.secret));
                    showRiderNotice(context, message: context.l10n.twoFactorSetupKeyCopied);
                  },
                  icon: const Icon(Icons.copy_rounded, color: riderAccent),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(context.l10n.twoFactor2EnterThe6Digit, style: TextStyle(fontFamily: 'Boing', fontSize: 17, color: riderInk)),
            const SizedBox(height: 8),
            TextField(
              key: const Key('totp-confirm-field'),
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofillHints: const [AutofillHints.oneTimeCode],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _confirm(),
              decoration: InputDecoration(labelText: context.l10n.twoFactorCodeFromYourApp, border: OutlineInputBorder(), counterText: ''),
            ),
            if (_error != null) ...[const SizedBox(height: 8), RiderInlineNotice(message: _error!)],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _code.text.length != 6 ? null : _confirm,
              style: FilledButton.styleFrom(backgroundColor: riderAccent, minimumSize: const Size.fromHeight(52)),
              child: Text(_busy ? 'Checking…' : 'Turn on'),
            ),
          ],
        );
      },
    ),
  );

  static String _grouped(String secret) =>
      [for (var i = 0; i < secret.length; i += 4) secret.substring(i, i + 4 > secret.length ? secret.length : i + 4)].join(' ');
}

/// Shows recovery codes once; the rider must confirm they saved them.
class RecoveryCodesScreen extends StatefulWidget {
  const RecoveryCodesScreen({super.key, required this.codes, this.replaced = false});
  final List<String> codes;
  final bool replaced;
  @override
  State<RecoveryCodesScreen> createState() => _RecoveryCodesScreenState();
}

class _RecoveryCodesScreenState extends State<RecoveryCodesScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _saved,
    child: Scaffold(
      backgroundColor: riderSurface,
      appBar: AppBar(backgroundColor: riderSurface, automaticallyImplyLeading: false, title: Text(context.l10n.twoFactorRecoveryCodes)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            widget.replaced ? 'Your new recovery codes' : 'Two-step verification is on',
            style: const TextStyle(fontFamily: 'Boing', fontSize: 22, color: riderInk),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.replaced ? 'Your old codes no longer work. ' : ''}If you lose your phone, each of these codes lets you sign in once. Save them somewhere safe: they won’t be shown again.',
            style: const TextStyle(color: _muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: riderBorder)),
            child: Wrap(
              spacing: 18,
              runSpacing: 10,
              children: [
                for (final code in widget.codes)
                  SizedBox(
                    width: 130,
                    child: Text(code, style: const TextStyle(fontFamily: 'monospace', fontSize: 15, color: riderInk)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.codes.join('\n')));
              showRiderNotice(context, message: context.l10n.twoFactorRecoveryCodesCopied);
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(context.l10n.twoFactorCopyAllCodes),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _saved,
            activeColor: riderAccent,
            contentPadding: EdgeInsets.zero,
            onChanged: (v) => setState(() => _saved = v ?? false),
            title: Text(context.l10n.twoFactorIVeSavedMyRecovery),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _saved ? () => Navigator.of(context).pop() : null,
            style: FilledButton.styleFrom(backgroundColor: riderAccent, minimumSize: const Size.fromHeight(52)),
            child: Text(context.l10n.twoFactorDone),
          ),
        ],
      ),
    ),
  );
}

class _Proof {
  const _Proof({this.code, this.recoveryCode, this.password});
  final String? code, recoveryCode, password;
}

/// Asks for a current code (or recovery code) and, when required, the password.
class _ProofSheet extends StatefulWidget {
  const _ProofSheet({required this.title, required this.action, required this.passwordRequired});
  final String title, action;
  final bool passwordRequired;
  @override
  State<_ProofSheet> createState() => _ProofSheetState();
}

class _ProofSheetState extends State<_ProofSheet> {
  final _code = TextEditingController(), _password = TextEditingController();
  bool _recovery = false;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid {
    final code = _code.text.replaceAll(RegExp(r'[\s-]'), '');
    final codeOk = _recovery ? code.length == 10 : RegExp(r'^\d{6}$').hasMatch(code);
    return codeOk && (!widget.passwordRequired || _password.text.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: const TextStyle(fontFamily: 'Boing', fontSize: 19, color: riderInk)),
        const SizedBox(height: 4),
        Text(context.l10n.twoFactorConfirmItSYou, style: TextStyle(color: _muted)),
        const SizedBox(height: 14),
        if (widget.passwordRequired) ...[
          TextField(
            controller: _password,
            obscureText: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: context.l10n.twoFactorPassword, border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _code,
          keyboardType: _recovery ? TextInputType.text : TextInputType.number,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: _recovery ? 'Recovery code' : '6-digit code from your app',
            border: const OutlineInputBorder(),
          ),
        ),
        TextButton(
          onPressed: () => setState(() {
            _recovery = !_recovery;
            _code.clear();
          }),
          child: Text(_recovery ? 'Use authenticator code instead' : 'Use a recovery code'),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.of(context).pop(
                  _Proof(
                    code: _recovery ? null : _code.text.trim(),
                    recoveryCode: _recovery ? _code.text.trim() : null,
                    password: widget.passwordRequired ? _password.text : null,
                  ),
                )
              : null,
          style: FilledButton.styleFrom(backgroundColor: riderAccent, minimumSize: const Size.fromHeight(50)),
          child: Text(widget.action),
        ),
      ],
    ),
  );
}
