import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../services/rider_services.dart';

import '../../shared/widgets/auth_city_footer.dart';

const _navy = riderInk;
const _orange = riderAccent;

class RiderResetPassword extends StatefulWidget {
  const RiderResetPassword({super.key, this.resetToken});
  final String? resetToken;

  @override
  State<RiderResetPassword> createState() => _RiderResetPasswordState();
}

class _RiderResetPasswordState extends State<RiderResetPassword> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (widget.resetToken != null) {
      setState(() => _busy = true);
      try {
        await RiderSession.instance.publicPost(
          '/rider/auth/forgot-password/reset',
          {'token': widget.resetToken, 'new_password': _password.text},
        );
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Password updated'),
            content: const Text('You can now sign in with your new password.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not reset password. Please try again.'),
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Password reset unavailable'),
        content: const Text(
          'This is a preview. Your password has not been changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String label, bool hidden, VoidCallback toggle) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFC4D0E1), width: 1.3),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF566A91)),
      prefixIcon: const Icon(Icons.lock_outline_rounded, color: _navy),
      suffixIcon: IconButton(
        tooltip: hidden ? 'Show $label' : 'Hide $label',
        onPressed: toggle,
        icon: Icon(
          hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: _navy,
        ),
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFD),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _navy, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                          child: Column(
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IconButton(
                                  tooltip: 'Back',
                                  onPressed: () => Navigator.maybePop(context),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _navy,
                                    minimumSize: const Size.square(46),
                                    side: const BorderSide(
                                      color: Color(0xFFDCE4EE),
                                    ),
                                  ),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Image.asset(
                                'assets/brand/auth-new-password.webp',
                                width: 190,
                                height: 145,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                              Semantics(
                                header: true,
                                child: const Text(
                                  'New Password',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _navy,
                                    fontSize: 30,
                                    height: 1.15,
                                    fontFamily: 'Boing',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Choose a new password for your account.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF526077),
                                  fontSize: 16,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 28),
                              AutofillGroup(
                                child: Form(
                                  key: _form,
                                  child: Column(
                                    children: [
                                      TextFormField(
                                        controller: _password,
                                        decoration: _decoration(
                                          'New password',
                                          _hidePassword,
                                          () => setState(
                                            () =>
                                                _hidePassword = !_hidePassword,
                                          ),
                                        ),
                                        obscureText: _hidePassword,
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        autofillHints: const [
                                          AutofillHints.newPassword,
                                        ],
                                        textInputAction: TextInputAction.next,
                                        validator: (value) {
                                          final password = value ?? '';
                                          if (password.length < 8 ||
                                              !RegExp(r'[A-Z]')
                                                  .hasMatch(password) ||
                                              !RegExp(r'[0-9]')
                                                  .hasMatch(password)) {
                                            return 'Use at least 8 characters, an uppercase letter and a number.';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        decoration: _decoration(
                                          'Confirm new password',
                                          _hideConfirmation,
                                          () => setState(
                                            () => _hideConfirmation =
                                                !_hideConfirmation,
                                          ),
                                        ),
                                        obscureText: _hideConfirmation,
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        autofillHints: const [
                                          AutofillHints.newPassword,
                                        ],
                                        textInputAction: TextInputAction.done,
                                        onFieldSubmitted: (_) => _submit(),
                                        validator: (value) =>
                                            value == _password.text &&
                                                (value ?? '').isNotEmpty
                                            ? null
                                            : 'Passwords do not match.',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8F3EF),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.verified_user_rounded,
                                      color: _orange,
                                    ),
                                    SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Password must:',
                                            style: TextStyle(
                                              color: _navy,
                                              fontWeight: FontWeight.w500,
                                              fontSize: 16,
                                            ),
                                          ),
                                          SizedBox(height: 8),
                                          Text(
                                            '✓  Be at least 8 characters long\n✓  Include an uppercase letter (A–Z)\n✓  Include a number (0–9)',
                                            style: TextStyle(
                                              color: _navy,
                                              height: 1.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: _submit,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(56),
                                    backgroundColor: _orange,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 19,
                                      fontFamily: 'Boing',
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  child: const Text('Reset Password'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 28),
                        const AuthCityFooter(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
