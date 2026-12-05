import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_country_flag.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../services/rider_country_catalog.dart';
import '../../shared/widgets/rider_page_header.dart';
import 'country_change.dart';
import '../../l10n/l10n.dart';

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
    this.loadCountries,
    this.countryChange,
  });
  final PersonalInformation information;

  /// Sends country changes for review; without it they are refused.
  final CountryChangeGateway? countryChange;
  final Future<void> Function(PersonalInformation)? onSave;
  final Future<List<RiderCountry>> Function()? loadCountries;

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
  List<RiderCountry> _countries = [];
  bool _loadingCountries = false, _countryLoadFailed = false;
  CountryChangeRequest? _countryRequest;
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
    if (widget.loadCountries != null) _loadCountries();
    widget.countryChange?.current().then((r) {
      if (mounted) setState(() => _countryRequest = r);
    }, onError: (_) {});
  }

  /// The country field changed: ask why, send it for review, and put the
  /// field back, since the country only changes once approved.
  Future<void> _requestCountryChange(String toCountry) async {
    final gateway = widget.countryChange!;
    setState(() => _controllers[5].text = _information.country);
    if (_countryRequest?.pending ?? false) {
      showRiderNotice(
        context,
        type: RiderNoticeType.warning,
        title: context.l10n.personalInformationRequestAlreadyWaiting,
        message: context.l10n.personalInformationWithdrawYourCurrentCountryChange,
      );
      return;
    }
    final reason = await askCountryChangeReason(context, toCountry);
    if (reason == null || !mounted) return;
    try {
      final request = await gateway.request(toCountry, reason);
      if (!mounted) return;
      setState(() => _countryRequest = request);
      showRiderNotice(
        context,
        type: RiderNoticeType.success,
        title: context.l10n.personalInformationRequestSent,
        message: context.l10n.personalInformationSupportWillReviewYourCountry,
      );
    } catch (error) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.personalInformationRequestNotSent,
          message: countryChangeError(error),
        );
      }
    }
  }

  Future<void> _cancelCountryChange() async {
    try {
      await widget.countryChange!.cancel();
      if (mounted) setState(() => _countryRequest = null);
    } catch (error) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.personalInformationCouldNotWithdrawTheRequest,
          message: riderErrorMessage(error),
        );
      }
    }
  }

  Future<void> _loadCountries() async {
    setState(() {
      _loadingCountries = true;
      _countryLoadFailed = false;
    });
    try {
      final countries = await widget.loadCountries!();
      if (mounted) setState(() => _countries = countries);
    } catch (_) {
      if (mounted) setState(() => _countryLoadFailed = true);
    } finally {
      if (mounted) setState(() => _loadingCountries = false);
    }
  }

  RiderCountry? get _currentCountry => _countries
      .where((c) => c.code == _controllers[5].text.trim().toUpperCase())
      .firstOrNull;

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
    final requestedCountry = _controllers[5].text.trim().toUpperCase();
    if (requestedCountry != _information.country.trim().toUpperCase()) {
      if (widget.countryChange != null &&
          countryChangeMarkets.containsKey(requestedCountry)) {
        await _requestCountryChange(requestedCountry);
        return;
      }
      showRiderNotice(
        context,
        type: RiderNoticeType.warning,
        title: context.l10n.personalInformationCountryChangeRequiresReview,
        message: context.l10n.personalInformationCountryChangeRequestsAreNot,
      );
      return;
    }
    final onSave = widget.onSave;
    if (onSave == null) {
      showRiderNotice(
        context,
        message: context.l10n.personalInformationAccountChangesCanBeSaved,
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
        title: context.l10n.personalInformationInformationUpdated,
        message: context.l10n.personalInformationYourAccountDetailsHaveBeen,
      );
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.personalInformationCouldNotSaveChanges,
          message: context.l10n.personalInformationPleaseTryAgain,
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
                      RiderHeaderControls(
                        onBack: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        header: true,
                        child: Text(
                          context.l10n.personalInformationPersonalInformation,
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
                      Text(
                        context.l10n.personalInformationYourAccountDetails,
                        style: TextStyle(color: _muted, fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                      if (_countryRequest != null)
                        CountryChangeStatusCard(
                          request: _countryRequest!,
                          onCancel: _cancelCountryChange,
                        ),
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
                                tooltip: context.l10n.personalInformationEditInformation,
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
                                _editing && i == 5
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 7,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            RiderDropdown<String>(
                                              value: _currentCountry?.code,
                                              label: context.l10n.commonCountry,
                                              hint: _loadingCountries
                                                  ? 'Loading countries…'
                                                  : _countryLoadFailed
                                                  ? 'Countries unavailable'
                                                  : 'Select country',
                                              options: [
                                                for (final country
                                                    in _countries)
                                                  RiderDropdownOption(
                                                    value: country.code,
                                                    label: country.name,
                                                    leading: RiderCountryFlag(
                                                      country: country.code,
                                                      imageUrl: country.flagUrl,
                                                    ),
                                                  ),
                                              ],
                                              onChanged:
                                                  _loadingCountries ||
                                                      _countryLoadFailed ||
                                                      _saving
                                                  ? null
                                                  : (value) {
                                                      if (value != null) {
                                                        setState(
                                                          () =>
                                                              _controllers[5]
                                                                      .text =
                                                                  value,
                                                        );
                                                      }
                                                    },
                                            ),
                                            if (_countryLoadFailed &&
                                                widget.loadCountries != null)
                                              TextButton(
                                                onPressed: _loadCountries,
                                                child: Text(
                                                  context.l10n.personalInformationRetryCountries,
                                                ),
                                              ),
                                          ],
                                        ),
                                      )
                                    : _editing
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 7,
                                        ),
                                        child: TextFormField(
                                          controller: _controllers[i],
                                          decoration: InputDecoration(
                                            labelText: _labels[i],
                                            prefixIcon:
                                                i == 5 &&
                                                    _controllers[i].text
                                                        .trim()
                                                        .isNotEmpty
                                                ? Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          12,
                                                        ),
                                                    child: RiderCountryFlag(
                                                      country: _controllers[i]
                                                          .text
                                                          .trim()
                                                          .toUpperCase(),
                                                      imageUrl: _currentCountry
                                                          ?.flagUrl,
                                                    ),
                                                  )
                                                : Icon(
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
                                            child:
                                                i == 5 &&
                                                    _controllers[i].text
                                                        .trim()
                                                        .isNotEmpty
                                                ? Center(
                                                    child: RiderCountryFlag(
                                                      country: _controllers[i]
                                                          .text
                                                          .trim()
                                                          .toUpperCase(),
                                                      imageUrl: _currentCountry
                                                          ?.flagUrl,
                                                    ),
                                                  )
                                                : Icon(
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
                                            i == 5 && _currentCountry != null
                                                ? _currentCountry!.name
                                                : _controllers[i].text
                                                      .trim()
                                                      .isEmpty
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
                          child: Text(context.l10n.commonCancel),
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
