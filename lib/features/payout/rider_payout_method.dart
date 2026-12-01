import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../services/rider_services.dart';
import 'payout_models.dart';

const _muted = Color(0xFF526581);

enum _Step { overview, form, confirmation, otp, success }

class RiderPayoutMethod extends StatefulWidget {
  const RiderPayoutMethod({
    super.key,
    this.initialMethod,
    this.hasExistingMethod = false,
    this.gateway,
    this.onSaved,
    this.minimumPesewas,
    this.onManualReview,
    this.country = 'GH',
  });
  final PayoutMethod? initialMethod;
  final bool hasExistingMethod;
  final PayoutGateway? gateway;
  final ValueChanged<PayoutMethod>? onSaved;
  final int? minimumPesewas;
  final VoidCallback? onManualReview;
  final String country;

  @override
  State<RiderPayoutMethod> createState() => _RiderPayoutMethodState();
}

class _RiderPayoutMethodState extends State<RiderPayoutMethod> {
  _Step _step = _Step.overview;
  PayoutType _type = PayoutType.mobileMoney;
  String? _provider;
  String? _bankCode, _bankListError;
  bool _banksLoading = false;
  List<RiderDropdownOption<String>> _banks = [];
  final _number = TextEditingController();
  final _bank = TextEditingController();
  final _otp = TextEditingController();
  PayoutMethod? _method;
  PayoutAccountMatch? _account;
  PayoutChallenge? _challenge;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    if (widget.country == 'NG') _type = PayoutType.bank;
  }

  @override
  void dispose() {
    _number.dispose();
    _bank.dispose();
    _otp.dispose();
    super.dispose();
  }

  String get _digits => _number.text.replaceAll(RegExp(r'\D'), '');
  String get _ghanaNumber {
    final digits = _digits;
    if (digits.startsWith('233') && digits.length == 12) {
      return digits.substring(3);
    }
    if (digits.startsWith('0') && digits.length == 10) {
      return digits.substring(1);
    }
    return digits;
  }

  bool get _validForm => _type == PayoutType.mobileMoney
      ? _provider != null &&
            _ghanaNumber.length == 9 &&
            !_ghanaNumber.startsWith('0')
      : _bank.text.trim().isNotEmpty &&
            (!RiderSession.instance.signedIn || _bankCode != null) &&
            (widget.country == 'NG'
                ? _digits.length == 10
                : _digits.length >= 6 && _digits.length <= 34);
  bool get _validOtp {
    final code = _otp.text.trim();
    final length = _challenge?.codeLength;
    return RegExp(r'^\d+$').hasMatch(code) &&
        (length == null
            ? code.isNotEmpty && code.length <= 12
            : code.length == length);
  }

  String get _minimum {
    final value = widget.minimumPesewas ?? 10000;
    final currency = widget.country == 'NG' ? 'NGN' : 'GHS';
    return '${riderCurrencySymbol(currency)}${(value / 100).toStringAsFixed(value % 100 == 0 ? 0 : 2)}';
  }

  void _start() {
    setState(() {
      _step = _Step.form;
      _type = widget.country == 'NG' ? PayoutType.bank : PayoutType.mobileMoney;
      _provider = null;
      _number.clear();
      _bank.clear();
      _bankCode = null;
      _error = null;
      _account = null;
      _challenge = null;
      _otp.clear();
    });
    if (RiderSession.instance.signedIn) _loadBanks();
  }

  Future<void> _loadBanks() async {
    setState(() {
      _banksLoading = true;
      _bankListError = null;
    });
    try {
      final response = await RiderSession.instance.get(
        '/rider/payout-banks?account_type=bank',
      );
      final rows = (response as Map)['banks'] as List;
      final options = <RiderDropdownOption<String>>[];
      final seen = <String>{};
      for (final row in rows) {
        if (row is! Map) continue;
        final code = row['code']?.toString().trim() ?? '';
        final name = row['name']?.toString().trim() ?? '';
        if (code.isNotEmpty && name.isNotEmpty && seen.add(code)) {
          options.add(RiderDropdownOption(value: code, label: name));
        }
      }
      options.sort((a, b) => a.label.compareTo(b.label));
      if (mounted) {
        setState(() {
          _banks = options;
          if (options.isEmpty) {
            _bankListError =
                'No banks are currently available. Please try again.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _bankListError =
              'Couldn’t load banks. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _banksLoading = false);
    }
  }

  void _back() {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    switch (_step) {
      case _Step.overview:
      case _Step.success:
        Navigator.of(context).pop(_method);
        break;
      case _Step.form:
        setState(() {
          _step = _Step.overview;
          _number.clear();
          _bank.clear();
          _provider = null;
          _error = null;
        });
        break;
      case _Step.confirmation:
        setState(() {
          _step = _Step.form;
          _error = null;
        });
        break;
      case _Step.otp:
        setState(() {
          _step = _Step.confirmation;
          _otp.clear();
          _error = null;
        });
        break;
    }
  }

  Future<void> _lookup() async {
    if (!_validForm || _busy) return;
    final gateway = widget.gateway;
    if (gateway == null) {
      setState(
        () => _error = 'Account confirmation is not available until the payment service is connected.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final match = await gateway.lookupAccount(
        PayoutDraft(
          type: _type,
          institution: _type == PayoutType.mobileMoney
              ? _provider!
              : _bank.text.trim(),
          accountNumber: _type == PayoutType.mobileMoney
              ? '+233$_ghanaNumber'
              : _digits,
          bankCode: _type == PayoutType.bank ? _bankCode : null,
        ),
      );
      if (!mounted) return;
      if (match.holderName.trim().isEmpty ||
          match.token.isEmpty ||
          displayMaskedPayoutAccount(match.maskedAccount) !=
              maskPayoutAccount(_digits)) {
        setState(
          () => _error = 'We could not confirm this account. Check the details and try again.',
        );
        return;
      }
      setState(() {
        _account = PayoutAccountMatch(
          holderName: match.holderName.trim(),
          maskedAccount: displayMaskedPayoutAccount(match.maskedAccount),
          token: match.token,
        );
        _step = _Step.confirmation;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'We could not confirm this account. Check the details and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestOtp() async {
    if (_busy || _account == null || widget.gateway == null) return;
    final gateway = widget.gateway;
    if (gateway is! PayoutConfirmationGateway) {
      setState(
        () => _error = 'Account confirmation is not available until the payment service is connected.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await gateway.confirmAccount(_account!);
      if (!mounted) return;
      if (result.type != _type ||
          result.holderName.trim().toLowerCase() !=
              _account!.holderName.trim().toLowerCase() ||
          displayMaskedPayoutAccount(result.maskedAccount) !=
              displayMaskedPayoutAccount(_account!.maskedAccount) ||
          result.institution.trim().isEmpty) {
        setState(
          () => _error =
              'We could not confirm the saved account. Please try again.',
        );
        return;
      }
      final method = PayoutMethod(
        type: result.type,
        institution: result.institution,
        maskedAccount: displayMaskedPayoutAccount(result.maskedAccount),
        holderName: result.holderName,
      );
      _number.clear();
      _bank.clear();
      setState(() {
        _method = method;
        _account = null;
        _step = _Step.success;
      });
      widget.onSaved?.call(method);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save the payout method. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (!_validOtp || _busy || _challenge == null || widget.gateway == null) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.gateway!.verifyOtp(
        _challenge!,
        _otp.text.trim(),
      );
      if (!mounted) return;
      if (result.type != _type ||
          result.holderName.trim().toLowerCase() !=
              _account?.holderName.trim().toLowerCase() ||
          displayMaskedPayoutAccount(result.maskedAccount) !=
              displayMaskedPayoutAccount(_account?.maskedAccount) ||
          result.institution.trim().isEmpty ||
          result.holderName.trim().isEmpty ||
          displayMaskedPayoutAccount(result.maskedAccount) == 'Not added') {
        setState(
          () => _error =
              'We could not confirm the saved account. Please try again.',
        );
        return;
      }
      final method = PayoutMethod(
        type: result.type,
        institution: result.institution,
        maskedAccount: displayMaskedPayoutAccount(result.maskedAccount),
        holderName: result.holderName,
      );
      _number.clear();
      _bank.clear();
      _otp.clear();
      setState(() {
        _method = method;
        _step = _Step.success;
        _challenge = null;
        _account = null;
      });
      widget.onSaved?.call(method);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The code could not be verified. Check it and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop =
        !_busy && (_step == _Step.overview || _step == _Step.success);
    return PopScope<PayoutMethod>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: riderSurface,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: _busy ? null : _back,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFEDF1F5),
                            foregroundColor: riderInk,
                            minimumSize: const Size.square(46),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _step == _Step.overview
                                    ? 'Payout Method'
                                    : _step == _Step.confirmation
                                    ? 'Confirm Account'
                                    : _step == _Step.otp
                                    ? 'Verify Payout Method'
                                    : _step == _Step.success
                                    ? 'Payout Method Ready'
                                    : 'Payout Setup',
                                style: const TextStyle(
                                  color: riderInk,
                                  fontFamily: 'Boing',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 25,
                                ),
                              ),
                              if (_step == _Step.form)
                                const Padding(
                                  padding: EdgeInsets.only(top: 5),
                                  child: Text(
                                    'Choose how you’d like to receive your earnings.',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (_step == _Step.overview) ..._overview(),
                    if (_step == _Step.form) ..._form(),
                    if (_step == _Step.confirmation) ..._confirmation(),
                    if (_step == _Step.otp) ..._verification(),
                    if (_step == _Step.success) ..._success(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notice() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF8F3EF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, color: riderAccentText),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.country == 'NG' && widget.minimumPesewas == null
                ? 'Payouts to your saved method begin when your balance reaches the minimum for your account.'
                : 'Minimum automatic payout is $_minimum. Payouts to your saved method begin when your balance reaches the minimum.',
            style: const TextStyle(color: riderInk, fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
  Widget _primary(String label, VoidCallback? onPressed, {IconData? icon}) =>
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          icon: Icon(icon ?? Icons.arrow_forward_rounded),
          label: Text(label),
        ),
      );
  Widget _errorText() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RiderInlineNotice(message: _error!),
        );
  Widget _image(String path, double height) => Image.asset(
    path,
    height: height,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );

  List<Widget> _overview() {
    if (_method == null && widget.hasExistingMethod) {
      return [
        const Text(
          'Payout method configured',
          style: TextStyle(
            color: riderInk,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Account details are unavailable. Refresh your account to view them.',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 18),
        _notice(),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _start,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: riderInk,
              side: const BorderSide(color: riderInk),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Change Payout Method'),
          ),
        ),
      ];
    }
    if (_method == null) {
      return [
        const SizedBox(height: 30),
        _image('assets/brand/payout-empty.webp', 210),
        const SizedBox(height: 18),
        const Text(
          'No payout method set up yet',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: riderInk,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
            fontSize: 23,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.country == 'NG'
              ? 'Set up a bank account to receive your earnings.'
              : 'Set up Mobile Money or a bank account to receive your earnings.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 26),
        _primary(
          'Set Up Payout Method',
          _start,
          icon: Icons.add_circle_outline_rounded,
        ),
        const SizedBox(height: 22),
        _notice(),
      ];
    }
    final method = _method!;
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: riderBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0F6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                method.type == PayoutType.mobileMoney
                    ? Icons.phone_android_rounded
                    : Icons.account_balance_outlined,
                color: riderInk,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    method.type == PayoutType.mobileMoney
                        ? 'Mobile Money'
                        : 'Bank Account',
                    style: const TextStyle(
                      color: riderInk,
                      fontFamily: 'Boing',
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    method.institution,
                    style: const TextStyle(color: _muted),
                  ),
                  Text(
                    displayMaskedPayoutAccount(method.maskedAccount),
                    style: const TextStyle(
                      color: riderInk,
                      fontFamily: 'Boing',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'Active',
              style: TextStyle(color: Color(0xFF168541), fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _notice(),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _start,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: riderInk,
            side: const BorderSide(color: riderInk),
          ),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Change Payout Method'),
        ),
      ),
    ];
  }

  void _selectType(PayoutType type) {
    if (_busy || type == _type) return;
    setState(() {
      _type = type;
      _number.clear();
      _provider = null;
      _bank.clear();
      _error = null;
    });
  }

  Widget _methodChoice(PayoutType type, String label, IconData icon) {
    final selected = _type == type;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? const Color(0xFFFFF8F2) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: _busy ? null : () => _selectType(type),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? riderAccent : riderBorder,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        icon,
                        color: selected ? riderAccent : riderInk,
                        size: 23,
                      ),
                      const Spacer(),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: selected ? riderAccent : const Color(0xFFAAB7C5),
                        size: 19,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      color: riderInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        color: riderInk,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  List<Widget> _form() => [
    if (widget.gateway == null && widget.onManualReview != null) ...[
      const RiderInlineNotice(
        message: 'Automatic account verification is unavailable. Contact support to request a manual review before adding payout details.',
      ),
      TextButton.icon(
        onPressed: widget.onManualReview,
        icon: const Icon(Icons.support_agent),
        label: const Text('Contact support'),
      ),
      const SizedBox(height: 16),
    ],
    const Text(
      'Choose a payout method',
      style: TextStyle(
        color: riderInk,
        fontFamily: 'Boing',
        fontWeight: FontWeight.w700,
        fontSize: 20,
      ),
    ),
    const SizedBox(height: 6),
    const Text(
      'Select where you want your earnings sent.',
      style: TextStyle(color: _muted, fontSize: 13),
    ),
    const SizedBox(height: 16),
    Row(
      children: [
        if (widget.country != 'NG')
          _methodChoice(
            PayoutType.mobileMoney,
            'Mobile Money',
            Icons.phone_android_rounded,
          ),
        if (widget.country != 'NG') const SizedBox(width: 12),
        _methodChoice(PayoutType.bank, 'Bank', Icons.account_balance_outlined),
      ],
    ),
    const SizedBox(height: 28),
    Text(
      _type == PayoutType.mobileMoney ? 'Mobile Money details' : 'Bank details',
      style: const TextStyle(
        color: riderInk,
        fontFamily: 'Boing',
        fontWeight: FontWeight.w700,
        fontSize: 20,
      ),
    ),
    const SizedBox(height: 18),
    if (_type == PayoutType.mobileMoney) ...[
      _fieldLabel('Mobile Money provider'),
      Semantics(
        label: 'Mobile Money provider',
        child: RiderDropdown<String>(
          value: _provider,
          label: 'Mobile Money provider',
          hint: 'Select a provider',
          icon: Icons.phone_android_rounded,
          options: const [
            RiderDropdownOption(value: 'MTN MoMo', label: 'MTN MoMo'),
            RiderDropdownOption(value: 'Telecel Cash', label: 'Telecel Cash'),
            RiderDropdownOption(value: 'AT Money', label: 'AT Money'),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _provider = value;
                  _error = null;
                }),
        ),
      ),
    ] else ...[
      _fieldLabel('Bank name'),
      if (RiderSession.instance.signedIn) ...[
        RiderDropdown<String>(
          value: _bankCode,
          label: 'Bank name',
          hint: _banksLoading ? 'Loading banks...' : 'Select a bank',
          icon: Icons.account_balance_outlined,
          options: _banks,
          onChanged: _busy || _banksLoading || _banks.isEmpty
              ? null
              : (value) {
                  if (value == null) return;
                  final bank = _banks.firstWhere(
                    (entry) => entry.value == value,
                  );
                  setState(() {
                    _bankCode = value;
                    _bank.text = bank.label;
                    _error = null;
                  });
                },
        ),
        if (_bankListError != null) ...[
          const SizedBox(height: 8),
          RiderInlineNotice(message: _bankListError!),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _banksLoading ? null : _loadBanks,
              child: const Text('Retry'),
            ),
          ),
        ],
      ] else
        Semantics(
          label: 'Bank name',
          child: TextField(
            key: const Key('payout-bank'),
            controller: _bank,
            enabled: !_busy,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Enter your bank name',
              prefixIcon: Icon(Icons.account_balance_outlined, color: riderInk),
            ),
            onChanged: (_) => setState(() => _error = null),
          ),
        ),
    ],
    const SizedBox(height: 18),
    _fieldLabel(
      _type == PayoutType.mobileMoney
          ? 'Mobile Money number'
          : 'Account number',
    ),
    Semantics(
      label: _type == PayoutType.mobileMoney
          ? 'Mobile Money number'
          : 'Account number',
      child: TextField(
        key: const Key('payout-number'),
        controller: _number,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(
            _type == PayoutType.mobileMoney ? 12 : 34,
          ),
        ],
        decoration: InputDecoration(
          hintText: _type == PayoutType.mobileMoney
              ? 'e.g. 059 155 1652'
              : 'Enter your account number',
          prefixIcon: Icon(
            _type == PayoutType.mobileMoney
                ? Icons.phone_outlined
                : Icons.numbers_rounded,
            color: riderInk,
          ),
        ),
        onChanged: (_) => setState(() => _error = null),
      ),
    ),
    const SizedBox(height: 9),
    Text(
      _type == PayoutType.mobileMoney
          ? 'Use the number registered with your provider. Never enter your Mobile Money PIN.'
          : 'Use the account number registered with your bank.',
      style: const TextStyle(color: _muted, fontSize: 12, height: 1.5),
    ),
    _errorText(),
    const SizedBox(height: 24),
    _notice(),
    const SizedBox(height: 22),
    _primary(
      _busy ? 'Checking account...' : 'Save Payout Details',
      _validForm && !_busy ? _lookup : null,
    ),
  ];

  List<Widget> _confirmation() => [
    const SizedBox(height: 12),
    const Text(
      'Confirm the account holder before continuing.',
      style: TextStyle(color: _muted, fontSize: 15),
    ),
    const SizedBox(height: 20),
    _summaryCard(
      'Registered account holder',
      _account?.holderName ?? '',
      displayMaskedPayoutAccount(_account?.maskedAccount),
      institution: _type == PayoutType.mobileMoney
          ? _provider
          : _bank.text.trim(),
    ),
    _errorText(),
    const SizedBox(height: 24),
    _primary(
      _busy ? 'Saving...' : 'Confirm payout method',
      _busy ? null : _requestOtp,
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: _busy ? null : _back,
      child: const Text('Change details'),
    ),
  ];
  List<Widget> _verification() => [
    const SizedBox(height: 12),
    const Text(
      'Enter the verification code sent to authorize this payout method.',
      style: TextStyle(color: _muted, fontSize: 15),
    ),
    const SizedBox(height: 20),
    _summaryCard(
      'Account holder',
      _account?.holderName ?? '',
      displayMaskedPayoutAccount(_account?.maskedAccount),
      institution: _type == PayoutType.mobileMoney
          ? _provider
          : _bank.text.trim(),
    ),
    const SizedBox(height: 20),
    TextField(
      controller: _otp,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(_challenge?.codeLength ?? 12),
      ],
      decoration: const InputDecoration(
        labelText: 'Verification code',
        prefixIcon: Icon(Icons.lock_outline_rounded),
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: (_) => _verify(),
    ),
    const SizedBox(height: 8),
    const Text(
      'This is an authorization code. Never enter your Mobile Money PIN.',
      style: TextStyle(color: _muted, fontSize: 12),
    ),
    _errorText(),
    const SizedBox(height: 22),
    _primary(
      _busy ? 'Verifying...' : 'Verify Payout Method',
      _validOtp && !_busy ? _verify : null,
    ),
  ];
  List<Widget> _success() => [
    const SizedBox(height: 36),
    const Center(
      child: CircleAvatar(
        radius: 38,
        backgroundColor: Color(0xFFE8F5EB),
        child: Icon(Icons.check_rounded, size: 42, color: Color(0xFF168541)),
      ),
    ),
    const SizedBox(height: 22),
    const Text(
      'Payout method configured',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: riderInk,
        fontFamily: 'Boing',
        fontWeight: FontWeight.w700,
        fontSize: 23,
      ),
    ),
    const SizedBox(height: 10),
    const Text(
      'Your verified payout method is ready to receive earnings.',
      textAlign: TextAlign.center,
      style: TextStyle(color: _muted),
    ),
    const SizedBox(height: 24),
    _summaryCard(
      'Account holder',
      _method?.holderName ?? '',
      displayMaskedPayoutAccount(_method?.maskedAccount),
    ),
    const SizedBox(height: 24),
    _primary(
      'View Payout Method',
      () => setState(() => _step = _Step.overview),
      icon: Icons.check_rounded,
    ),
  ];
  Widget _summaryCard(
    String label,
    String holder,
    String masked, {
    String? institution,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(height: 5),
        Text(
          holder,
          style: const TextStyle(
            color: riderInk,
            fontFamily: 'Boing',
            fontWeight: FontWeight.w700,
            fontSize: 19,
          ),
        ),
        const SizedBox(height: 5),
        if (institution != null && institution.isNotEmpty)
          Text(institution, style: const TextStyle(color: _muted)),
        Text(masked, style: const TextStyle(color: _muted)),
      ],
    ),
  );
}
