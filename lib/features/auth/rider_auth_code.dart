import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../services/rider_services.dart';

import '../home/server_rider_home.dart';
import '../onboarding/rider_onboarding.dart';
import 'rider_reset_password.dart';
import '../../shared/widgets/auth_city_footer.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _background = riderSurface;
final riderEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class RiderForgotPassword extends StatelessWidget {
  const RiderForgotPassword({super.key});

  @override
  Widget build(BuildContext context) => const _AuthCodeForm(verify: false);
}

class RiderVerifyCode extends StatelessWidget {
  const RiderVerifyCode({
    super.key,
    this.email,
    this.otpToken,
    this.registration = false,
    this.resetToken,
    this.country,
    this.emailSent = true,
  });

  final String? email;
  final String? otpToken;
  final String? resetToken;
  final bool registration;
  final String? country;
  final bool emailSent;

  @override
  Widget build(BuildContext context) => _AuthCodeForm(
    verify: true,
    email: email,
    otpToken: otpToken,
    resetToken: resetToken,
    registration: registration,
    country: country,
    emailSent: emailSent,
  );
}

class _AuthCodeForm extends StatefulWidget {
  const _AuthCodeForm({
    required this.verify,
    this.email,
    this.otpToken,
    this.resetToken,
    this.registration = false,
    this.country,
    this.emailSent = true,
  });

  final bool verify;
  final String? email;
  final String? otpToken;
  final String? resetToken;
  final bool registration;
  final String? country;
  final bool emailSent;

  @override
  State<_AuthCodeForm> createState() => _AuthCodeFormState();
}

class _AuthCodeFormState extends State<_AuthCodeForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  String _code = '';
  bool _busy = false;
  bool _emailSent = true;

  @override
  void initState() {
    super.initState();
    _emailSent = widget.emailSent;
  }

  Future<void> _resend() async {
    final token = widget.otpToken;
    if (_busy || token == null) return;
    setState(() => _busy = true);
    try {
      await RiderSession.instance.publicPost('/rider/auth/resend-email-code', {
        'token': token,
      });
      if (mounted) {
        setState(() => _emailSent = true);
        showRiderNotice(
          context,
          title: 'Code sent',
          message: 'Check your email for a new verification code.',
        );
      }
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: 'Could not send code',
          message: 'Please try again. If the verification session expired, start again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (!widget.verify) {
      setState(() => _busy = true);
      try {
        final response = await RiderSession.instance.publicPost(
          '/rider/auth/forgot-password',
          {'email': _email.text.trim()},
        );
        if (mounted) {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => RiderVerifyCode(
                email: _email.text.trim(),
                resetToken: response['reset_token'] as String,
              ),
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          showRiderNotice(
            context,
            type: RiderNoticeType.error,
            title: 'Could not send code',
            message: 'Please check your connection and try again.',
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (widget.resetToken != null) {
      setState(() => _busy = true);
      try {
        final result = await RiderSession.instance.publicPost(
          '/rider/auth/forgot-password/verify',
          {'token': widget.resetToken, 'otp': _code},
        );
        if (mounted) {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => RiderResetPassword(
                resetToken: result['reset_token'] as String,
              ),
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          showRiderNotice(
            context,
            type: RiderNoticeType.error,
            title: 'Could not verify code',
            message: 'The code may be incorrect or expired. Please try again.',
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (widget.otpToken != null) {
      setState(() => _busy = true);
      try {
        if (widget.registration) {
          await RiderSession.instance.verifyRegistration(
            widget.otpToken!,
            _code,
          );
          try {
            await RiderSession.instance.saveOnboardingProgress(
              widget.country ?? 'GH',
              0,
            );
          } catch (_) {
            /* Setup remains accessible from home. */
          }
        } else {
          await RiderSession.instance.verify(widget.otpToken!, _code);
        }
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil<void>(
            MaterialPageRoute<void>(
              builder: (_) => widget.registration
                  ? RiderOnboarding(country: widget.country ?? 'GH')
                  : const ServerRiderHome(),
            ),
            (_) => false,
          );
        }
      } catch (error) {
        if (mounted) {
          showRiderNotice(
            context,
            type: RiderNoticeType.error,
            title: 'Could not verify code',
            message: riderErrorMessage(
              error,
              unauthorized: 'This code may be incorrect or expired. Check it and try again.',
              fallback: 'We couldn’t verify the code. Please try again.',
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
        title: const Text('Verification unavailable'),
        content: const Text(
          'Code verification requires a connection to SauriMart.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verify = widget.verify;
    const outline = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFC4D0E1), width: 1.3),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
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
                                      onPressed: () =>
                                          Navigator.maybePop(context),
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: _navy,
                                        minimumSize: const Size.square(46),
                                        side: const BorderSide(
                                          color: Color(0xFFDCE4EE),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Image.asset(
                                    verify
                                        ? 'assets/brand/auth-shield.webp'
                                        : 'assets/brand/auth-envelope.webp',
                                    height: 145,
                                    width: 190,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                  ),
                                  const SizedBox(height: 8),
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      verify
                                          ? 'OTP Verification'
                                          : 'Forgot Password?',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _navy,
                                        fontSize: 30,
                                        height: 1.15,
                                        fontFamily: 'Boing',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    verify
                                        ? (!_emailSent
                                              ? 'We could not send your code. Try sending it again.'
                                              : widget.email == null ||
                                                    widget.email!.isEmpty
                                              ? 'Enter your six-digit verification code.'
                                              : 'Enter the verification code for ${widget.email}.')
                                        : "Enter the email address linked to your account and we’ll send you a verification code.",
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF526077),
                                      fontSize: 16,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  if (verify && widget.otpToken != null)
                                    TextButton(
                                      onPressed: _busy ? null : _resend,
                                      child: const Text('Resend email code'),
                                    ),
                                  Form(
                                    key: _form,
                                    child: verify
                                        ? _VerificationCodeInput(
                                            onSubmitted: _submit,
                                            onChanged: (code) => _code = code,
                                          )
                                        : TextFormField(
                                            controller: _email,
                                            decoration: InputDecoration(
                                              labelText: 'Email Address',
                                              labelStyle: const TextStyle(
                                                color: Color(0xFF566A91),
                                              ),
                                              prefixIcon: const Icon(
                                                Icons.mail_outline_rounded,
                                                color: _navy,
                                              ),
                                              filled: true,
                                              fillColor: const Color(
                                                0xFFF8FAFD,
                                              ),
                                              border: outline,
                                              enabledBorder: outline,
                                              focusedBorder: outline.copyWith(
                                                borderSide: const BorderSide(
                                                  color: _navy,
                                                  width: 2,
                                                ),
                                              ),
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 19,
                                                  ),
                                            ),
                                            keyboardType:
                                                TextInputType.emailAddress,
                                            autofillHints: const [
                                              AutofillHints.email,
                                            ],
                                            autocorrect: false,
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) => _submit(),
                                            validator: (value) =>
                                                riderEmailPattern.hasMatch(
                                                  value?.trim() ?? '',
                                                )
                                                ? null
                                                : 'Enter a valid email address.',
                                          ),
                                  ),
                                  const SizedBox(height: 28),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      onPressed: _submit,
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size.fromHeight(56),
                                        backgroundColor: _orange,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 19,
                                          fontFamily: 'Boing',
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      child: Text(
                                        verify ? 'Verify' : 'Send Code',
                                      ),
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
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerificationCodeInput extends StatefulWidget {
  const _VerificationCodeInput({
    required this.onSubmitted,
    required this.onChanged,
  });

  final VoidCallback onSubmitted;
  final ValueChanged<String> onChanged;

  @override
  State<_VerificationCodeInput> createState() => _VerificationCodeInputState();
}

class _VerificationCodeInputState extends State<_VerificationCodeInput> {
  static const _length = 6;
  final _digits = List.generate(_length, (_) => TextEditingController());
  final _focusNodes = List.generate(_length, (_) => FocusNode());

  @override
  void dispose() {
    for (final controller in _digits) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _selectDigit(int index) {
    final controller = _digits[index];
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  void _focusDigit(int index) {
    _focusNodes[index].requestFocus();
    _selectDigit(index);
  }

  void _updateCode(FormFieldState<String> field, int index, String input) {
    // A full code from autofill or the clipboard replaces all six digits.
    final start = input.length == _length ? 0 : index;
    if (input.isNotEmpty) {
      for (
        var offset = 0;
        offset < input.length && start + offset < _length;
        offset++
      ) {
        _digits[start + offset].text = input[offset];
      }
    }
    final code = _digits.map((controller) => controller.text).join();
    field.didChange(code);
    widget.onChanged(code);
    final next = start + input.length;
    if (input.isEmpty && index > 0) {
      _focusDigit(index - 1);
    } else if (input.isNotEmpty && next < _length) {
      _focusDigit(next);
    } else if (input.isNotEmpty) {
      _focusDigit(_length - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    const outline = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFC4D0E1), width: 1.3),
    );
    return FormField<String>(
      validator: (code) =>
          code?.length == _length ? null : 'Enter all six digits.',
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Row(
              spacing: 8,
              children: [
                for (var index = 0; index < _length; index++)
                  Expanded(
                    child: Semantics(
                      label: 'Digit ${index + 1} of $_length',
                      child: TextField(
                        controller: _digits[index],
                        focusNode: _focusNodes[index],
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 20,
                          ),
                          enabledBorder: outline,
                          focusedBorder: outline.copyWith(
                            borderSide: const BorderSide(
                              color: _orange,
                              width: 2,
                            ),
                          ),
                        ),
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        autocorrect: false,
                        enableSuggestions: false,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(_length),
                        ],
                        textInputAction: index == _length - 1
                            ? TextInputAction.done
                            : TextInputAction.next,
                        onTap: () => _selectDigit(index),
                        onChanged: (input) => _updateCode(field, index, input),
                        onEditingComplete: () {
                          if (index == _length - 1) {
                            widget.onSubmitted();
                          } else {
                            _focusDigit(index + 1);
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (field.errorText case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
