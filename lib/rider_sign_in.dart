import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'rider_auth_code.dart';

const _navy = Color(0xFF10283F);
const _orange = Color(0xFFFF7033);
const _background = Color(0xFFF8FAFC);

class RiderSignIn extends StatefulWidget {
  const RiderSignIn({super.key});

  @override
  State<RiderSignIn> createState() => _RiderSignInState();
}

class _RiderSignInState extends State<RiderSignIn> {
  final _form = GlobalKey<FormState>();
  bool _hidePassword = true;
  bool _attemptedSignIn = false;

  void _submit() {
    setState(() => _attemptedSignIn = true);
    if (!_form.currentState!.validate()) return;
    _open(const RiderVerifyCode(previewHome: true));
  }

  void _open(Widget screen) {
    FocusScope.of(context).unfocus();
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  InputDecoration _fieldDecoration(
    String label,
    IconData icon, {
    Widget? trailing,
  }) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFD7DFE7)),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF4E6173)),
      prefixIcon: Icon(icon, size: 21, color: _navy),
      suffixIcon: trailing,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _navy, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.maybePop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _navy,
                          minimumSize: const Size.square(48),
                          side: const BorderSide(color: Color(0xFFD7DFE7)),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 22),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const _RiderBanner(),
                    const SizedBox(height: 25),
                    Semantics(
                      header: true,
                      child: Text(
                        'Welcome back',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: _navy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Sign in to your rider account.',
                      style: TextStyle(fontSize: 16, color: Color(0xFF4E6173)),
                    ),
                    const SizedBox(height: 24),
                    AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Form(
                        key: _form,
                        autovalidateMode: _attemptedSignIn
                            ? AutovalidateMode.onUserInteraction
                            : AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              decoration: _fieldDecoration(
                                'Email address',
                                Icons.mail_outline_rounded,
                              ),
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.username,
                                AutofillHints.email,
                              ],
                              autocorrect: false,
                              validator: (value) =>
                                  riderEmailPattern.hasMatch(
                                    value?.trim() ?? '',
                                  )
                                  ? null
                                  : 'Enter a valid email address.',
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              decoration: _fieldDecoration(
                                'Password',
                                Icons.lock_outline_rounded,
                                trailing: IconButton(
                                  tooltip: _hidePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => setState(
                                    () => _hidePassword = !_hidePassword,
                                  ),
                                  icon: Icon(
                                    _hidePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              obscureText: _hidePassword,
                              keyboardType: TextInputType.visiblePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              autocorrect: false,
                              enableSuggestions: false,
                              validator: (value) => (value ?? '').isEmpty
                                  ? 'Enter your password.'
                                  : null,
                              onFieldSubmitted: (_) => _submit(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(foregroundColor: _navy),
                        onPressed: () => _open(const RiderForgotPassword()),
                        child: const Text(
                          'Forgot password?',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RiderBanner extends StatelessWidget {
  const _RiderBanner();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: _navy,
        child: SizedBox(
          height: 148,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: .58,
                  heightFactor: 1,
                  child: Image.asset(
                    'assets/brand/rider-hero.jpg',
                    fit: BoxFit.cover,
                    alignment: const Alignment(.5, -.78),
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_navy, _navy, Color(0x0010283F)],
                    stops: [0, .40, .91],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: .57,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.asset(
                          'assets/brand/cart-mark.png',
                          width: 38,
                          height: 34,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(height: 7),
                        const Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: 'Sauri'),
                                  TextSpan(
                                    text: 'Mart',
                                    style: TextStyle(color: _orange),
                                  ),
                                  TextSpan(text: '\nRider'),
                                ],
                              ),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                height: 1.05,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
