import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../auth/rider_social_sign_in.dart';

const _muted = RiderColors.inkMuted;

/// How this account can confirm deletion (`GET /rider/auth/account/deletion-options`).
class AccountDeletionOptions {
  const AccountDeletionOptions({
    required this.methods,
    this.totpRequired = false,
    this.emailHint,
  });

  factory AccountDeletionOptions.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    final methods = map['methods'];
    return AccountDeletionOptions(
      methods: {
        if (methods is List)
          for (final m in methods)
            if (m is String) m,
      },
      totpRequired: map['totp_required'] == true,
      emailHint: map['email_hint'] as String?,
    );
  }

  /// Any of: password, google, apple, email_code.
  final Set<String> methods;
  final bool totpRequired;
  final String? emailHint;
}

/// The proof sent with `DELETE /rider/auth/account`: exactly one of a
/// password, a fresh provider credential or an emailed code, plus the
/// authenticator code when two-step verification is on.
class AccountDeletionProof {
  const AccountDeletionProof({
    this.password,
    this.credential,
    this.emailCode,
    this.totpCode,
  });
  final String? password, emailCode, totpCode;
  final SocialCredential? credential;

  Map<String, dynamic> toJson() => {
    'password': ?password,
    if (credential != null) ...{
      'provider': credential!.provider,
      'id_token': credential!.idToken,
      'nonce': ?credential!.nonce,
      'authorization_code': ?credential!.authorizationCode,
    },
    'email_code': ?emailCode,
    'totp_code': ?totpCode,
  };
}

/// delivery-service account deletion endpoints. Tests supply a fake.
abstract class AccountDeletionGateway {
  Future<AccountDeletionOptions> options();
  Future<void> sendCode();
  Future<void> delete(AccountDeletionProof proof);
}

class ServerAccountDeletionGateway implements AccountDeletionGateway {
  ServerAccountDeletionGateway(this.session);
  final RiderSession session;

  @override
  Future<AccountDeletionOptions> options() async =>
      AccountDeletionOptions.fromJson(
        await session.get('/rider/auth/account/deletion-options'),
      );

  @override
  Future<void> sendCode() =>
      session.post('/rider/auth/account/deletion-code', {});

  @override
  Future<void> delete(AccountDeletionProof proof) =>
      session.request('DELETE', '/rider/auth/account', body: proof.toJson());
}

/// Deletes the rider's account after they confirm it is them. Shown from
/// Settings; [onDeleted] signs the device out.
class RiderDeleteAccount extends StatefulWidget {
  const RiderDeleteAccount({
    super.key,
    required this.gateway,
    required this.onDeleted,
    this.identity = const NativeSocialIdentity(),
  });
  final AccountDeletionGateway gateway;
  final Future<void> Function() onDeleted;
  final SocialIdentity identity;

  @override
  State<RiderDeleteAccount> createState() => _RiderDeleteAccountState();
}

class _RiderDeleteAccountState extends State<RiderDeleteAccount> {
  late Future<AccountDeletionOptions> _options = widget.gateway.options();
  final _password = TextEditingController();
  final _emailCode = TextEditingController();
  final _totp = TextEditingController();
  String? _method;
  bool _understood = false, _busy = false, _codeSent = false;

  @override
  void dispose() {
    _password.dispose();
    _emailCode.dispose();
    _totp.dispose();
    super.dispose();
  }

  List<String> _available(AccountDeletionOptions options) => [
    for (final m in const ['password', 'google', 'apple', 'email_code'])
      if (options.methods.contains(m) &&
          (m != 'apple' || widget.identity.appleSupported))
        m,
  ];

  String _label(BuildContext context, String method) => switch (method) {
    'password' => context.l10n.deleteAccountMethodPassword,
    'google' => context.l10n.deleteAccountMethodGoogle,
    'apple' => context.l10n.deleteAccountMethodApple,
    _ => context.l10n.deleteAccountMethodEmail,
  };

  bool _ready(AccountDeletionOptions options) {
    if (!_understood || _busy || _method == null) return false;
    if (options.totpRequired && _totp.text.trim().length != 6) return false;
    return switch (_method) {
      'password' => _password.text.isNotEmpty,
      'email_code' => _codeSent && _emailCode.text.trim().length == 6,
      _ => true,
    };
  }

  Future<void> _sendCode() async {
    setState(() => _busy = true);
    try {
      await widget.gateway.sendCode();
      if (!mounted) return;
      setState(() => _codeSent = true);
      showRiderNotice(
        context,
        type: RiderNoticeType.success,
        message: context.l10n.deleteAccountCodeSent,
      );
    } catch (error) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          message: riderErrorMessage(error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(AccountDeletionOptions options) async {
    setState(() => _busy = true);
    try {
      SocialCredential? credential;
      if (_method == 'google' || _method == 'apple') {
        // A fresh sign-in, so the server can tell the rider is present now.
        credential = _method == 'google'
            ? await widget.identity.google()
            : await widget.identity.apple();
        if (credential == null) return;
      }
      final totp = options.totpRequired ? _totp.text.trim() : null;
      await widget.gateway.delete(
        AccountDeletionProof(
          password: _method == 'password' ? _password.text : null,
          credential: credential,
          emailCode: _method == 'email_code' ? _emailCode.text.trim() : null,
          totpCode: totp,
        ),
      );
      if (!mounted) return;
      showRiderNotice(
        context,
        type: RiderNoticeType.success,
        message: context.l10n.deleteAccountDone,
      );
      await widget.onDeleted();
    } catch (error) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.deleteAccountFailedTitle,
          message: riderErrorMessage(
            error,
            fallback: context.l10n.deleteAccountFailed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: FutureBuilder<AccountDeletionOptions>(
                future: _options,
                builder: (context, snapshot) {
                  final header = RiderPageHeader(
                    title: context.l10n.deleteAccountTitle,
                    subtitle: context.l10n.deleteAccountSubtitle,
                    onBack: () => Navigator.of(context).pop(),
                  );
                  if (snapshot.connectionState != ConnectionState.done) {
                    return Column(
                      children: [
                        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: header),
                        const Expanded(
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ],
                    );
                  }
                  if (snapshot.hasError) {
                    return Column(
                      children: [
                        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: header),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Text(
                                riderErrorMessage(snapshot.error!),
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: () => setState(
                                  () => _options = widget.gateway.options(),
                                ),
                                child: Text(context.l10n.deleteAccountRetry),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  final options = snapshot.requireData;
                  final methods = _available(options);
                  if (_method == null && methods.isNotEmpty) {
                    _method = methods.first;
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      header,
                      const SizedBox(height: 24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.deleteAccountWhatHappens,
                            style: const TextStyle(
                              color: riderInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final line in [
                            context.l10n.deleteAccountErased,
                            context.l10n.deleteAccountBalance,
                            context.l10n.deleteAccountRecordsKept,
                            context.l10n.deleteAccountPermanent,
                          ])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '•  ',
                                    style: TextStyle(color: _muted),
                                  ),
                                  Expanded(
                                    child: Text(
                                      line,
                                      style: const TextStyle(color: _muted),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 20),
                          Text(
                            context.l10n.deleteAccountConfirmItsYou,
                            style: const TextStyle(
                              color: riderInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (methods.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                context.l10n.deleteAccountNoMethod,
                                style: const TextStyle(color: _muted),
                              ),
                            ),
                          RadioGroup<String>(
                            groupValue: _method,
                            onChanged: (value) =>
                                setState(() => _method = value),
                            child: Column(
                              children: [
                                for (final m in methods)
                                  RadioListTile<String>(
                                    value: m,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(_label(context, m)),
                                  ),
                              ],
                            ),
                          ),
                          if (_method == 'password') ...[
                            const SizedBox(height: 8),
                            TextField(
                              key: const Key('delete-password'),
                              controller: _password,
                              obscureText: true,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText:
                                    context.l10n.deleteAccountPasswordLabel,
                              ),
                            ),
                          ],
                          if (_method == 'email_code') ...[
                            const SizedBox(height: 8),
                            Text(
                              context.l10n.deleteAccountCodeHint(
                                options.emailHint ?? '',
                              ),
                              style: const TextStyle(color: _muted),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const Key('delete-email-code'),
                                    controller: _emailCode,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: context
                                          .l10n
                                          .deleteAccountEmailCodeLabel,
                                      counterText: '',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                TextButton(
                                  onPressed: _busy ? null : _sendCode,
                                  child: Text(
                                    _codeSent
                                        ? context.l10n.deleteAccountResendCode
                                        : context.l10n.deleteAccountSendCode,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (options.totpRequired) ...[
                            const SizedBox(height: 16),
                            TextField(
                              key: const Key('delete-totp'),
                              controller: _totp,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: context.l10n.deleteAccountTotpLabel,
                                counterText: '',
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          CheckboxListTile(
                            key: const Key('delete-understood'),
                            value: _understood,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (value) =>
                                setState(() => _understood = value ?? false),
                            title: Text(context.l10n.deleteAccountUnderstand),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: FilledButton(
                              key: const Key('delete-confirm'),
                              style: FilledButton.styleFrom(
                                backgroundColor: RiderColors.danger6,
                              ),
                              onPressed: _ready(options)
                                  ? () => _delete(options)
                                  : null,
                              child: Text(
                                _busy
                                    ? context.l10n.deleteAccountDeleting
                                    : context.l10n.deleteAccountButton,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
            ),
          ),
        ),
      ),
    );
  }
}
