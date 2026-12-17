import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../services/rider_services.dart';

import 'rider_auth_code.dart';
import '../../shared/widgets/auth_city_footer.dart';
import 'rider_social_sign_in.dart';
import '../../l10n/l10n.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _background = riderSurface;

class RiderSignIn extends StatefulWidget {
  const RiderSignIn({super.key});

  @override
  State<RiderSignIn> createState() => _RiderSignInState();
}

class _RiderSignInState extends State<RiderSignIn> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  bool _attemptedSignIn = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _attemptedSignIn = true);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final challenge = await RiderSession.instance.loginChallenge(
        _email.text.trim(),
        _password.text,
      );
      if (mounted) {
        _open(
          RiderVerifyCode(
            email: _email.text.trim(),
            otpToken: challenge.token,
            authenticator: challenge.authenticator,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.signInCouldNotSignIn,
          message: riderErrorMessage(
            error,
            unauthorized:
                'Check your email address and password, then try again.',
            fallback: 'We couldn’t sign you in. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
      borderSide: BorderSide(color: RiderColors.borderStrong, width: 1.3),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: RiderColors.inkBlueGrey),
      prefixIcon: Icon(icon, size: 24, color: _navy),
      suffixIcon: trailing,
      filled: true,
      fillColor: RiderColors.surfaceCool,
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
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _background,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _RiderBanner(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 30, 24, 32),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(34),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              context.l10n.signInWelcomeBack,
                              style: TextStyle(
                                fontSize: 34,
                                fontFamily: 'Boing',
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                                color: _navy,
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            context.l10n.signInSignInToYourRider,
                            style: TextStyle(
                              fontSize: 16,
                              color: RiderColors.inkSlate,
                            ),
                          ),
                          const SizedBox(height: 28),
                          AutofillGroup(
                            onDisposeAction: AutofillContextAction.cancel,
                            child: Form(
                              key: _form,
                              autovalidateMode: _attemptedSignIn
                                  ? AutovalidateMode.onUserInteraction
                                  : AutovalidateMode.disabled,
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller: _email,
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
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: _password,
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
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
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
                              style: TextButton.styleFrom(
                                foregroundColor: riderAccent,
                              ),
                              onPressed: () =>
                                  _open(const RiderForgotPassword()),
                              child: Text(
                                context.l10n.signInForgotPassword,
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _submit,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(56),
                              backgroundColor: _orange,
                              foregroundColor: Colors.white,
                              textStyle: const TextStyle(
                                fontSize: 19,
                                fontFamily: 'Boing',
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(context.l10n.signInSignIn),
                                SizedBox(width: 12),
                                Icon(Icons.arrow_forward_rounded),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          const RiderSocialButtons(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const AuthCityFooter(),
                ],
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
    return SizedBox(
      height: 290 + MediaQuery.paddingOf(context).top,
      child: ClipPath(
        clipper: _BannerClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/brand/sign-in-rider.webp',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              excludeFromSemantics: true,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xDD082440),
                    Color(0x66082440),
                    Color(0x00082440),
                  ],
                  stops: [0, .4, .75],
                ),
              ),
            ),
            const CustomPaint(painter: _BannerRibbonPainter()),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 12,
              left: 24,
              child: IconButton(
                tooltip: context.l10n.commonBack,
                onPressed: () => Navigator.maybePop(context),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0x663F7198),
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0x668FB0CE)),
                  minimumSize: const Size.square(46),
                ),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            Positioned(
              left: 34,
              top: MediaQuery.paddingOf(context).top + 91,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(
                    'assets/brand/cart-mark.png',
                    width: 42,
                    height: 38,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 5),
                  const Text.rich(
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
                      fontSize: 27,
                      height: 1.05,
                      fontFamily: 'Boing',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: 46,
                    height: 3,
                    decoration: BoxDecoration(
                      color: _orange,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 26)
    ..quadraticBezierTo(
      size.width * .2,
      size.height - 90,
      size.width * .48,
      size.height - 35,
    )
    ..quadraticBezierTo(
      size.width * .8,
      size.height + 15,
      size.width,
      size.height - 35,
    )
    ..lineTo(size.width, 0)
    ..close();
  @override
  bool shouldReclip(_BannerClipper oldClipper) => false;
}

class _BannerRibbonPainter extends CustomPainter {
  const _BannerRibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _orange;
    final ribbon = Path()
      ..moveTo(0, size.height - 42)
      ..quadraticBezierTo(
        size.width * .20,
        size.height - 105,
        size.width * .48,
        size.height - 35,
      )
      ..quadraticBezierTo(
        size.width * .20,
        size.height - 90,
        0,
        size.height - 26,
      )
      ..close();
    canvas.drawPath(ribbon, paint);
    final corner = Path()
      ..moveTo(size.width * .85, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * .25)
      ..quadraticBezierTo(
        size.width * .97,
        size.height * .10,
        size.width * .85,
        0,
      )
      ..close();
    canvas.drawPath(corner, paint);
  }

  @override
  bool shouldRepaint(_BannerRibbonPainter oldDelegate) => false;
}
