import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const _navy = Color(0xFF10283F);
const _orange = Color(0xFFD45C2C);
const _border = Color(0xFFDADADA);
const _hint = Color(0xFF777777);
const _cities = [
  'Accra',
  'Cape Coast',
  'Koforidua',
  'Kumasi',
  'Takoradi',
  'Tamale',
  'Tema',
];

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
  String? _city;

  bool get _canContinue =>
      _firstName.trim().isNotEmpty &&
      _lastName.trim().isNotEmpty &&
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.trim()) &&
      RegExp(r'^0?[1-9][0-9]{8}$').hasMatch(_phone) &&
      _password.trim().length >= 8 &&
      _city != null &&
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

  Future<String?> _pick(String title, List<String> options) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final option in options)
              ListTile(
                title: Text(option),
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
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
              LengthLimitingTextInputFormatter(10),
            ]
          : null,
      onChanged: onChanged,
    );
  }

  Widget _choice(String value, IconData icon, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: _navy,
        side: const BorderSide(color: _border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        minimumSize: const Size(0, 51),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                color: value == 'City' ? _hint : _navy,
                fontSize: 15,
              ),
            ),
          ),
          Icon(icon, size: 19),
        ],
      ),
    );
  }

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
                          fontWeight: FontWeight.w700,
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
                          Expanded(
                            flex: 35,
                            child: _choice(
                              '🇬🇭 +233',
                              Icons.expand_more,
                              () async {
                                await _pick('Country code', [
                                  '🇬🇭 Ghana (+233)',
                                ]);
                              },
                            ),
                          ),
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
                      _choice(_city ?? 'City', Icons.chevron_right, () async {
                        FocusScope.of(context).unfocus();
                        final city = await Navigator.of(context).push<String>(
                          MaterialPageRoute<String>(
                            builder: (context) => const _SelectCity(),
                          ),
                        );
                        if (mounted && city != null) {
                          setState(() => _city = city);
                        }
                      }),
                      gap,
                      _field('Referral Code (Optional)'),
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
                                          fontWeight: FontWeight.w700,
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
                        onPressed: _canContinue
                            ? () {
                                FocusScope.of(context).unfocus();
                                _showNotice(
                                  'Registration',
                                  'Account creation will be available when SauriMart registration is connected.',
                                );
                              }
                            : null,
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

class _SelectCity extends StatefulWidget {
  const _SelectCity();

  @override
  State<_SelectCity> createState() => _SelectCityState();
}

class _SelectCityState extends State<_SelectCity> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = _cities
        .where((city) => city.toLowerCase().contains(_query))
        .toList();
    const outline = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: _border),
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 15, 24, 24),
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
                    child: const Text(
                      'Select City',
                      style: TextStyle(
                        fontSize: 26,
                        height: 1.18,
                        color: _navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  const Text(
                    'Search for the city you ride in.',
                    style: TextStyle(fontSize: 15, color: Color(0xFF626262)),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    textInputAction: TextInputAction.search,
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search city',
                      hintStyle: const TextStyle(color: _hint),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 19,
                        vertical: 15,
                      ),
                      suffixIcon: const Icon(
                        Icons.search,
                        color: _navy,
                        size: 23,
                      ),
                      border: outline,
                      enabledBorder: outline,
                      focusedBorder: outline.copyWith(
                        borderSide: const BorderSide(color: _navy),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    if (matches.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No cities found.',
                          style: TextStyle(color: _hint),
                        ),
                      ),
                    for (final city in matches)
                      ListTile(
                        title: Text(city),
                        onTap: () => Navigator.of(context).pop(city),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
