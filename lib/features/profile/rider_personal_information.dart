import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = Color(0xFF526077);

class PersonalInformation {
  const PersonalInformation({
    this.firstName = '',
    this.lastName = '',
    this.email = '',
    this.phone = '',
    this.city = '',
    this.country = '',
  });
  final String firstName, lastName, email, phone, city, country;
}

class RiderPersonalInformation extends StatefulWidget {
  const RiderPersonalInformation({
    super.key,
    required this.information,
    this.onSave,
  });
  final PersonalInformation information;
  final Future<void> Function(PersonalInformation)? onSave;

  @override
  State<RiderPersonalInformation> createState() =>
      _RiderPersonalInformationState();
}

class _RiderPersonalInformationState extends State<RiderPersonalInformation> {
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;
  bool _editing = false;
  bool _saving = false;
  late PersonalInformation _information;
  static const _labels = [
    'First Name',
    'Last Name',
    'Email Address',
    'Phone Number',
    'City',
    'Country',
  ];
  static const _icons = [
    Icons.person_outline_rounded,
    Icons.person_outline_rounded,
    Icons.mail_outline_rounded,
    Icons.phone_outlined,
    Icons.location_on_outlined,
    Icons.flag_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _information = widget.information;
    _controllers = [
      for (final value in _values(_information))
        TextEditingController(text: value),
    ];
  }

  List<String> _values(PersonalInformation info) => [
    info.firstName,
    info.lastName,
    info.email,
    info.phone,
    info.city,
    info.country,
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _cancel() {
    final original = _values(_information);
    for (var i = 0; i < _controllers.length; i++) {
      _controllers[i].text = original[i];
    }
    FocusScope.of(context).unfocus();
    setState(() => _editing = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final onSave = widget.onSave;
    if (onSave == null) {
      showRiderNotice(
        context,
        message: 'Account changes can be saved once your account is connected.',
      );
      return;
    }
    final updated = PersonalInformation(
      firstName: _controllers[0].text.trim(),
      lastName: _controllers[1].text.trim(),
      email: _controllers[2].text.trim(),
      phone: _controllers[3].text.trim(),
      city: _controllers[4].text.trim(),
      country: _controllers[5].text.trim(),
    );
    setState(() => _saving = true);
    try {
      await onSave(updated);
      if (!mounted) return;
      setState(() {
        _information = updated;
        _editing = false;
      });
      FocusScope.of(context).unfocus();
      showRiderNotice(
        context,
        type: RiderNoticeType.success,
        title: 'Information updated',
        message: 'Your account details have been updated.',
      );
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: 'Could not save changes',
          message: 'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = [
      if (_information.firstName.trim().isNotEmpty)
        _information.firstName.trim()[0],
      if (_information.lastName.trim().isNotEmpty)
        _information.lastName.trim()[0],
    ].join().toUpperCase();
    final displayInitials =
        _information.lastName.trim().isEmpty &&
            _information.firstName.trim().length <= 2
        ? _information.firstName.trim().toUpperCase()
        : initials;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFD),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 44),
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.maybePop(context),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFEDF1F5),
                              foregroundColor: _navy,
                              minimumSize: const Size.square(46),
                            ),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: 'Sauri'),
                                  TextSpan(
                                    text: 'Mart',
                                    style: TextStyle(color: _orange),
                                  ),
                                  TextSpan(text: ' Rider'),
                                ],
                              ),
                              style: TextStyle(
                                color: _navy,
                                fontSize: 21,
                                fontFamily: 'Boing',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      Semantics(
                        header: true,
                        child: const Text(
                          'Personal Information',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 29,
                            height: 1.15,
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Your account details.',
                        style: TextStyle(color: _muted, fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              radius: 52,
                              backgroundColor: const Color(0xFFF2EAE4),
                              child: Text(
                                displayInitials.isEmpty ? '?' : displayInitials,
                                style: const TextStyle(
                                  color: _navy,
                                  fontSize: 34,
                                  fontFamily: 'Boing',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -2,
                              child: IconButton.filled(
                                tooltip: 'Edit information',
                                onPressed: () =>
                                    setState(() => _editing = true),
                                style: IconButton.styleFrom(
                                  backgroundColor: _orange,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Form(
                        key: _form,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFFE0E6ED)),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < _labels.length; i++) ...[
                                if (i > 0)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    child: Divider(
                                      height: 1,
                                      color: Color(0xFFE3E8EF),
                                    ),
                                  ),
                                _editing
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 7,
                                        ),
                                        child: TextFormField(
                                          controller: _controllers[i],
                                          decoration: InputDecoration(
                                            labelText: _labels[i],
                                            prefixIcon: Icon(
                                              _icons[i],
                                              color: _orange,
                                            ),
                                            border: InputBorder.none,
                                          ),
                                          keyboardType: i == 2
                                              ? TextInputType.emailAddress
                                              : i == 3
                                              ? TextInputType.phone
                                              : TextInputType.text,
                                          validator: (value) {
                                            final text = value?.trim() ?? '';
                                            if (i == 0 && text.isEmpty) {
                                              return 'Enter your first name.';
                                            }
                                            if (i == 2 &&
                                                !RegExp(
                                                  r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                                ).hasMatch(text)) {
                                              return 'Enter a valid email address.';
                                            }
                                            return null;
                                          },
                                        ),
                                      )
                                    : Material(
                                        color: Colors.transparent,
                                        child: ListTile(
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 18,
                                                vertical: 5,
                                              ),
                                          leading: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8F3EF),
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                            ),
                                            child: Icon(
                                              _icons[i],
                                              color: _orange,
                                            ),
                                          ),
                                          title: Text(
                                            _labels[i],
                                            style: const TextStyle(
                                              color: _muted,
                                              fontSize: 14,
                                            ),
                                          ),
                                          subtitle: Text(
                                            _controllers[i].text.trim().isEmpty
                                                ? '–'
                                                : _controllers[i].text.trim(),
                                            style: const TextStyle(
                                              color: _navy,
                                              fontWeight: FontWeight.w500,
                                              fontSize: 16,
                                            ),
                                          ),
                                          trailing: const Icon(
                                            Icons.chevron_right_rounded,
                                            color: _muted,
                                          ),
                                          onTap: () =>
                                              setState(() => _editing = true),
                                        ),
                                      ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : (_editing
                                  ? _save
                                  : () => setState(() => _editing = true)),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: _orange,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(
                            fontSize: 18,
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: Icon(
                          _editing ? Icons.check_rounded : Icons.edit_outlined,
                        ),
                        label: Text(
                          _saving
                              ? 'Saving...'
                              : _editing
                              ? 'Save Changes'
                              : 'Edit Information',
                        ),
                      ),
                      if (_editing)
                        TextButton(
                          onPressed: _saving ? null : _cancel,
                          child: const Text('Cancel'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
