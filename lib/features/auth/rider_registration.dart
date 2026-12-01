import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../services/rider_services.dart';
import 'rider_auth_code.dart';

import 'package:flutter/services.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _border = Color(0xFFDADADA);
const _hint = Color(0xFF777777);

class RiderRegistration extends StatefulWidget {
  const RiderRegistration({super.key});

  @override
  State<RiderRegistration> createState() => _RiderRegistrationState();
}

class _RiderRegistrationState extends State<RiderRegistration> {
  bool _hidePassword = true;
  bool _accepted = false;
  String _firstName = '';
  String _lastName = '';
  String _email = '';
  String _phone = '';
  String _password = '';
  String _referralCode = '';
  String _country = 'GH';
  bool _busy = false;

  Future<void> _register() async {
    if (_busy || !_canContinue) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final localPhone = _phone.startsWith('0') ? _phone.substring(1) : _phone;
      final response = await RiderSession.instance.publicPost(
        '/rider/auth/register',
        {
          'name': '${_firstName.trim()} ${_lastName.trim()}',
          'email': _email.trim(),
          'phone': '${_country == 'GH' ? '+233' : '+234'}$localPhone',
          'password': _password,
          'country': _country,
          if (_referralCode.trim().isNotEmpty)
            'referral_code': _referralCode.trim(),
        },
      );
      if (mounted) {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => RiderVerifyCode(
              email: _email.trim(),
              otpToken: response['verify_token'] as String,
              registration: true,
              country: _country,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _showNotice(
          'Registration unavailable',
          'Could not create your account. Check your details and connection, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _canContinue =>
      _firstName.trim().isNotEmpty &&
      _lastName.trim().isNotEmpty &&
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.trim()) &&
      (_country == 'GH'
              ? RegExp(r'^0?[1-9][0-9]{8}$')
              : RegExp(r'^0?[1-9][0-9]{9}$'))
          .hasMatch(_phone) &&
      _password.trim().length >= 8 &&
      _accepted;

  Future<void> _showNotice(String title, String message) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String label, {Widget? suffix}) {
    const outline = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: _border),
    );
    return InputDecoration(
      hintText: label,
      hintStyle: const TextStyle(color: _hint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 15),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: _navy),
      ),
      suffixIcon: suffix,
    );
  }

  Widget _field(
    String label, {
    ValueChanged<String>? onChanged,
    String? autofillHint,
    TextInputType? keyboardType,
    bool password = false,
    bool digitsOnly = false,
  }) {
    return TextFormField(
      decoration: _decoration(
        label,
        suffix: password
            ? IconButton(
                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
      keyboardType: keyboardType,
      textInputAction: TextInputAction.next,
      obscureText: password && _hidePassword,
      autocorrect: !password && keyboardType != TextInputType.emailAddress,
      enableSuggestions: !password,
      autofillHints: autofillHint == null ? null : [autofillHint],
      inputFormatters: digitsOnly
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ]
          : null,
      onChanged: onChanged,
    );
  }

  Widget _countryCodeDropdown() => RiderDropdown<String>(
    value: _country,
    label: 'Country',
    options: const [
      RiderDropdownOption(value: 'GH', label: 'Ghana (+233)'),
      RiderDropdownOption(value: 'NG', label: 'Nigeria (+234)'),
    ],
    onChanged: _busy
        ? null
        : (value) {
            if (value != null) setState(() => _country = value);
          },
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 15, 24, 36),
                child: AutofillGroup(
                  // Cancel avoids offering to save credentials for this preview.
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      const Text(
                        "Let's get Started",
                        style: TextStyle(
                          fontSize: 26,
                          height: 1.18,
                          color: _navy,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 11),
                      const Text(
                        'Please input your information',
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFF626262),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: _field(
                              'First Name',
                              autofillHint: AutofillHints.givenName,
                              onChanged: (value) =>
                                  setState(() => _firstName = value),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _field(
                              'Last Name',
                              autofillHint: AutofillHints.familyName,
                              onChanged: (value) =>
                                  setState(() => _lastName = value),
                            ),
                          ),
                        ],
                      ),
                      gap,
                      _field(
                        'Email Address',
                        keyboardType: TextInputType.emailAddress,
                        autofillHint: AutofillHints.email,
                        onChanged: (value) => setState(() => _email = value),
                      ),
                      gap,
                      Row(
                        children: [
                          Expanded(flex: 35, child: _countryCodeDropdown()),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 65,
                            child: _field(
                              'Phone Number',
                              keyboardType: TextInputType.phone,
                              autofillHint:
                                  AutofillHints.telephoneNumberNational,
                              digitsOnly: true,
                              onChanged: (value) =>
                                  setState(() => _phone = value),
                            ),
                          ),
                        ],
                      ),
                      gap,
                      _field(
                        'Password',
                        password: true,
                        autofillHint: AutofillHints.newPassword,
                        onChanged: (value) => setState(() => _password = value),
                      ),
                      gap,
                      _field(
                        'Referral Code (Optional)',
                        onChanged: (value) => _referralCode = value,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 25,
                            height: 32,
                            child: Checkbox(
                              value: _accepted,
                              semanticLabel:
                                  'Agree to the terms and conditions',
                              onChanged: (value) =>
                                  setState(() => _accepted = value ?? false),
                              activeColor: _navy,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: Color(0xFF494949),
                                ),
                                children: [
                                  const TextSpan(
                                    text: 'By checking this box, you agree to our ',
                                  ),
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.baseline,
                                    baseline: TextBaseline.alphabetic,
                                    child: GestureDetector(
                                      onTap: () => _showNotice(
                                        'Terms & Conditions',
                                        'Official SauriMart rider terms are unavailable in this preview.',
                                      ),
                                      child: const Text(
                                        'Terms & Conditions',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _orange,
                                          fontWeight: FontWeight.w500,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const TextSpan(
                                    text: '. That all information provided is true and SauriMart or its representatives may contact me via any of the provided channels.',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _canContinue && !_busy ? _register : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFB3BBC6),
                          disabledForegroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 17,
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Continue'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
