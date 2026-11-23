import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'rider_home.dart';

const _navy = Color(0xFF10283F);
final riderEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class RiderForgotPassword extends StatelessWidget {
  const RiderForgotPassword({super.key});

  @override
  Widget build(BuildContext context) => const _AuthCodeForm(verify: false);
}

class RiderVerifyCode extends StatelessWidget {
  const RiderVerifyCode({super.key, this.previewHome = false});

  final bool previewHome;

  @override
  Widget build(BuildContext context) =>
      _AuthCodeForm(verify: true, previewHome: previewHome);
}

class _AuthCodeForm extends StatefulWidget {
  const _AuthCodeForm({required this.verify, this.previewHome = false});

  final bool verify;
  final bool previewHome;

  @override
  State<_AuthCodeForm> createState() => _AuthCodeFormState();
}

class _AuthCodeFormState extends State<_AuthCodeForm> {
  final _form = GlobalKey<FormState>();

  void _submit() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (!widget.verify) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RiderVerifyCode()),
      );
      return;
    }
    if (widget.previewHome) {
      Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(builder: (_) => const RiderHome()),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verification unavailable'),
        content: const Text(
          'Code verification requires a connection to SauriMart.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verify = widget.verify;
    const outline = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: Color(0xFFDADADA)),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 15, 24, 32),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.maybePop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFF2F3F4),
                        foregroundColor: _navy,
                        minimumSize: const Size.square(40),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Semantics(
                    header: true,
                    child: Text(
                      verify ? 'Verify Code' : 'Forgot Password',
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 26,
                        height: 1.18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    verify ? 'Enter your six-digit verification code.' : "Enter the email address linked to your account and we'll send you a verification code.",
                    style: const TextStyle(
                      color: Color(0xFF626262),
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                  if (verify) ...[
                    const SizedBox(height: 8),
                    const Text('Preview mode. No code was sent.'),
                  ],
                  const SizedBox(height: 28),
                  Form(
                    key: _form,
                    child: TextFormField(
                      decoration: InputDecoration(
                        hintText: verify ? '6-digit code' : 'Email Address',
                        hintStyle: const TextStyle(color: Color(0xFF777777)),
                        border: outline,
                        enabledBorder: outline,
                        focusedBorder: outline.copyWith(
                          borderSide: const BorderSide(color: _navy),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 19,
                          vertical: 15,
                        ),
                      ),
                      keyboardType: verify
                          ? TextInputType.number
                          : TextInputType.emailAddress,
                      autofillHints: verify
                          ? const [AutofillHints.oneTimeCode]
                          : const [AutofillHints.email],
                      inputFormatters: verify
                          ? [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ]
                          : null,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) {
                        final input = value?.trim() ?? '';
                        if (verify) {
                          return input.length == 6
                              ? null
                              : 'Enter all six digits.';
                        }
                        return riderEmailPattern.hasMatch(input)
                            ? null
                            : 'Enter a valid email address.';
                      },
                    ),
                  ),
                  const SizedBox(height: 30),
                  FilledButton(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(verify ? 'Verify' : 'Send Code'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
