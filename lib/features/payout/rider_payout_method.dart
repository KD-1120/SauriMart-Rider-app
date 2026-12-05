import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../services/rider_services.dart';
import 'payout_models.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526581);

enum _Step { overview, form, submitted }

/// Payout method setup. The rider enters the account and the holder's name,
/// and the details go to delivery-service for review. There is no account
/// lookup or provider confirmation: SauriMart pays out from its ledger
/// through the main SauriMart API.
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

  /// Defaults to delivery-service when signed in.
  final PayoutGateway? gateway;

  /// Called when the service reports an approved, active method.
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
  String? _code, _institution, _listError;
  bool _listLoading = false;
  final _lists = <PayoutType, List<PayoutInstitution>>{};
  final _number = TextEditingController();
  final _bank = TextEditingController();
  final _name = TextEditingController();
  PayoutMethod? _method;
  PayoutReview? _review;
  bool _busy = false;
  String? _error;

  late final PayoutGateway? _gateway = widget.gateway ??
      (RiderSession.instance.signedIn ? ServerPayoutGateway(RiderSession.instance) : null);

  static const _fallbackNetworks = ['MTN MoMo', 'Telecel Cash', 'AT Money'];

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    if (widget.country == 'NG') _type = PayoutType.bank;
    _loadStatus();
  }

  @override
  void dispose() {
    _number.dispose();
    _bank.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    final gateway = _gateway;
    if (gateway == null) return;
    try {
      final status = await gateway.status();
      if (!mounted) return;
      setState(() {
        _review = status.review;
        if (status.method != null) _method = status.method;
      });
      final method = status.method;
      if (method != null) widget.onSaved?.call(method);
    } catch (_) {
      // The overview still shows what the app already knows.
    }
  }

  String get _digits => _number.text.replaceAll(RegExp(r'\D'), '');
  String get _ghanaNumber {
    final digits = _digits;
    if (digits.startsWith('233') && digits.length == 12) return digits.substring(3);
    if (digits.startsWith('0') && digits.length == 10) return digits.substring(1);
    return digits;
  }

  List<PayoutInstitution>? get _options => _lists[_type];

  bool get _validForm {
    final named = _name.text.trim().length >= 2;
    final chosen = _gateway == null
        ? (_type == PayoutType.mobileMoney ? _institution != null : _bank.text.trim().isNotEmpty)
        : _code != null;
    final number = _type == PayoutType.mobileMoney
        ? _ghanaNumber.length == 9 && !_ghanaNumber.startsWith('0')
        : (widget.country == 'NG' ? _digits.length == 10 : _digits.length >= 6 && _digits.length <= 34);
    return named && chosen && number;
  }

  String get _minimum {
    final value = widget.minimumPesewas ?? (widget.country == 'NG' ? 1100000 : 10000);
    final currency = widget.country == 'NG' ? 'NGN' : 'GHS';
    return '${riderCurrencySymbol(currency)}${(value / 100).toStringAsFixed(value % 100 == 0 ? 0 : 2)}';
  }

  void _start() {
    setState(() {
      _step = _Step.form;
      _type = widget.country == 'NG' ? PayoutType.bank : PayoutType.mobileMoney;
      _clearForm();
    });
    _loadList();
  }

  void _clearForm() {
    _code = null;
    _institution = null;
    _number.clear();
    _bank.clear();
    _error = null;
  }

  Future<void> _loadList() async {
    final gateway = _gateway, type = _type;
    if (gateway == null || _lists.containsKey(type)) return;
    setState(() {
      _listLoading = true;
      _listError = null;
    });
    try {
      final list = await gateway.institutions(type);
      if (!mounted) return;
      setState(() {
        _lists[type] = list;
        if (list.isEmpty && _type == type) {
          _listError = type == PayoutType.bank
              ? 'No banks are currently available. Please try again.'
              : 'No Mobile Money networks are currently available. Please try again.';
        }
      });
    } catch (_) {
      if (mounted && _type == type) {
        setState(() => _listError = type == PayoutType.bank
            ? 'Couldn’t load banks. Check your connection and try again.'
            : 'Couldn’t load Mobile Money networks. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _listLoading = false);
    }
  }

  void _back() {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    switch (_step) {
      case _Step.overview:
      case _Step.submitted:
        Navigator.of(context).pop(_method);
      case _Step.form:
        setState(() {
          _step = _Step.overview;
          _clearForm();
        });
    }
  }

  Future<void> _submit() async {
    if (!_validForm || _busy) return;
    final gateway = _gateway;
    if (gateway == null) {
      setState(() => _error = 'Sign in to save your payout details.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final review = await gateway.submit(PayoutSubmission(
        type: _type,
        institution: _institution!,
        institutionCode: _code!,
        accountNumber: _type == PayoutType.mobileMoney ? '+233$_ghanaNumber' : _digits,
        accountName: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
      ));
      if (!mounted) return;
      setState(() {
        _review = review;
        _step = _Step.submitted;
      });
    } on RiderApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.statusCode == 429
            ? 'Too many changes in a short time. Please try again later.'
            : 'Could not save your payout details. Check them and try again.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save your payout details. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = !_busy && _step != _Step.form;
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
                    RiderHeaderControls(onBack: _busy ? null : _back),
                    const SizedBox(height: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          switch (_step) {
                            _Step.overview => 'Payout Method',
                            _Step.form => 'Payout Setup',
                            _Step.submitted => 'Details Submitted',
                          },
                          style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 25),
                        ),
                        if (_step == _Step.form)
                          Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Text(context.l10n.payoutMethodChooseHowYouDLike, style: TextStyle(color: _muted, fontSize: 14)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ...switch (_step) {
                      _Step.overview => _overview(),
                      _Step.form => _form(),
                      _Step.submitted => _submitted(),
                    },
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
        decoration: BoxDecoration(color: const Color(0xFFF8F3EF), borderRadius: BorderRadius.circular(14)),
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

  Widget _primary(String label, VoidCallback? onPressed, {IconData? icon}) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          icon: Icon(icon ?? Icons.arrow_forward_rounded),
          label: Text(label),
        ),
      );

  Widget _outlined(String label, VoidCallback onPressed) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: riderInk,
            side: const BorderSide(color: riderInk),
          ),
          icon: const Icon(Icons.edit_outlined),
          label: Text(label),
        ),
      );

  Widget _errorText() => _error == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(top: 12), child: RiderInlineNotice(message: _error!));

  /// The latest submission, while it is waiting or after it was refused.
  List<Widget> _reviewCard() {
    final review = _review;
    if (review == null) return const [];
    final (IconData icon, Color color, String title, String body) = switch (review.status) {
      PayoutReviewStatus.pending => (
          Icons.hourglass_top_rounded,
          riderAccentText,
          'Under review',
          '${review.label}. SauriMart is checking these details. ${_method == null ? 'Payouts start once they are approved.' : 'Your current method stays active until then.'}',
        ),
      PayoutReviewStatus.rejected => (
          Icons.error_outline_rounded,
          const Color(0xFFB3261E),
          'Not approved',
          '${review.label}. ${review.reason ?? 'Please check the details and submit them again.'}',
        ),
      _ => (Icons.check_circle_outline, const Color(0xFF168541), '', ''),
    };
    if (title.isEmpty) return const [];
    return [
      Container(
        key: const Key('payout-review'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: riderBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(body, style: const TextStyle(color: riderInk, fontSize: 13, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
    ];
  }

  List<Widget> _overview() {
    final method = _method;
    final pending = _review?.status == PayoutReviewStatus.pending;
    if (method == null && widget.hasExistingMethod) {
      return [
        Text(context.l10n.payoutMethodPayoutMethodConfigured,
            style: TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 20)),
        const SizedBox(height: 10),
        Text(context.l10n.payoutMethodAccountDetailsAreUnavailableRefresh, style: TextStyle(color: _muted)),
        const SizedBox(height: 18),
        ..._reviewCard(),
        _notice(),
        const SizedBox(height: 24),
        _outlined('Change Payout Method', _start),
      ];
    }
    if (method == null) {
      return [
        if (!pending) ...[
          const SizedBox(height: 30),
          Image.asset('assets/brand/payout-empty.webp', height: 210, fit: BoxFit.contain, excludeFromSemantics: true),
          const SizedBox(height: 18),
          Text(context.l10n.payoutMethodNoPayoutMethodSetUp,
              textAlign: TextAlign.center,
              style: TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 23)),
          const SizedBox(height: 10),
          Text(
            widget.country == 'NG'
                ? 'Set up a bank account to receive your earnings.'
                : 'Set up Mobile Money or a bank account to receive your earnings.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 26),
        ],
        ..._reviewCard(),
        if (pending)
          _outlined('Change Details', _start)
        else
          _primary('Set Up Payout Method', _start, icon: Icons.add_circle_outline_rounded),
        const SizedBox(height: 22),
        _notice(),
      ];
    }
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
              decoration: BoxDecoration(color: const Color(0xFFEAF0F6), borderRadius: BorderRadius.circular(12)),
              child: Icon(
                method.type == PayoutType.mobileMoney ? Icons.phone_android_rounded : Icons.account_balance_outlined,
                color: riderInk,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(method.type == PayoutType.mobileMoney ? 'Mobile Money' : 'Bank Account',
                      style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 18)),
                  Text(method.institution, style: const TextStyle(color: _muted)),
                  Text(displayMaskedPayoutAccount(method.maskedAccount),
                      style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Text(context.l10n.payoutMethodActive, style: TextStyle(color: Color(0xFF168541), fontSize: 12)),
          ],
        ),
      ),
      const SizedBox(height: 18),
      ..._reviewCard(),
      _notice(),
      const SizedBox(height: 24),
      _outlined('Change Payout Method', _start),
    ];
  }

  void _selectType(PayoutType type) {
    if (_busy || type == _type) return;
    setState(() {
      _type = type;
      _clearForm();
      _listError = null;
    });
    _loadList();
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
                border: Border.all(color: selected ? riderAccent : riderBorder, width: selected ? 1.5 : 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: selected ? riderAccent : riderInk, size: 23),
                      const Spacer(),
                      Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                          color: selected ? riderAccent : const Color(0xFFAAB7C5), size: 19),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(label, style: const TextStyle(color: riderInk, fontSize: 13, fontWeight: FontWeight.w500)),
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
        child: Text(text, style: const TextStyle(color: riderInk, fontSize: 13, fontWeight: FontWeight.w500)),
      );

  Widget _institutionPicker() {
    final mobile = _type == PayoutType.mobileMoney;
    final label = mobile ? 'Mobile Money provider' : 'Bank name';
    final icon = mobile ? Icons.phone_android_rounded : Icons.account_balance_outlined;
    if (_gateway == null) {
      // Signed out (previews): the form still shows; saving needs a session.
      if (!mobile) {
        return TextField(
          key: const Key('payout-bank'),
          controller: _bank,
          enabled: !_busy,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: context.l10n.payoutMethodEnterYourBankName, prefixIcon: Icon(icon, color: riderInk)),
          onChanged: (_) => setState(() => _error = null),
        );
      }
      return Semantics(
        label: label,
        child: RiderDropdown<String>(
          value: _institution,
          label: label,
          hint: context.l10n.payoutMethodSelectAProvider,
          icon: icon,
          options: [for (final n in _fallbackNetworks) RiderDropdownOption(value: n, label: n)],
          onChanged: _busy ? null : (value) => setState(() {
            _institution = value;
            _error = null;
          }),
        ),
      );
    }
    final options = _options ?? const <PayoutInstitution>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: label,
          child: RiderDropdown<String>(
            value: _code,
            label: label,
            hint: _listLoading ? 'Loading…' : (mobile ? 'Select a provider' : 'Select a bank'),
            icon: icon,
            options: [for (final o in options) RiderDropdownOption(value: o.code, label: o.name)],
            onChanged: _busy || _listLoading || options.isEmpty
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() {
                      _code = value;
                      _institution = options.firstWhere((o) => o.code == value).name;
                      _error = null;
                    });
                  },
          ),
        ),
        if (_listError != null) ...[
          const SizedBox(height: 8),
          RiderInlineNotice(message: _listError!),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _listLoading
                  ? null
                  : () {
                      _lists.remove(_type);
                      _loadList();
                    },
              child: Text(context.l10n.commonRetry),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _form() {
    final mobile = _type == PayoutType.mobileMoney;
    return [
      if (_gateway == null && widget.onManualReview != null) ...[
        TextButton.icon(
          onPressed: widget.onManualReview,
          icon: const Icon(Icons.support_agent),
          label: Text(context.l10n.commonContactSupport),
        ),
        const SizedBox(height: 16),
      ],
      Text(context.l10n.payoutMethodChooseAPayoutMethod,
          style: TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 20)),
      const SizedBox(height: 6),
      Text(context.l10n.payoutMethodSelectWhereYouWantYour, style: TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(height: 16),
      Row(
        children: [
          if (widget.country != 'NG') _methodChoice(PayoutType.mobileMoney, 'Mobile Money', Icons.phone_android_rounded),
          if (widget.country != 'NG') const SizedBox(width: 12),
          _methodChoice(PayoutType.bank, 'Bank', Icons.account_balance_outlined),
        ],
      ),
      const SizedBox(height: 28),
      Text(mobile ? 'Mobile Money details' : 'Bank details',
          style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 20)),
      const SizedBox(height: 18),
      _fieldLabel(mobile ? 'Mobile Money provider' : 'Bank name'),
      _institutionPicker(),
      const SizedBox(height: 18),
      _fieldLabel(mobile ? 'Mobile Money number' : 'Account number'),
      Semantics(
        label: mobile ? 'Mobile Money number' : 'Account number',
        child: TextField(
          key: const Key('payout-number'),
          controller: _number,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(mobile ? 12 : 34),
          ],
          decoration: InputDecoration(
            hintText: mobile ? null : 'Enter your account number',
            prefixIcon: Icon(mobile ? Icons.phone_outlined : Icons.numbers_rounded, color: riderInk),
          ),
          onChanged: (_) => setState(() => _error = null),
        ),
      ),
      const SizedBox(height: 18),
      _fieldLabel('Account holder name'),
      Semantics(
        label: context.l10n.payoutMethodAccountHolderName,
        child: TextField(
          key: const Key('payout-name'),
          controller: _name,
          enabled: !_busy,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(100)],
          decoration: InputDecoration(
            hintText: context.l10n.payoutMethodNameRegisteredOnTheAccount,
            prefixIcon: Icon(Icons.person_outline_rounded, color: riderInk),
          ),
          onChanged: (_) => setState(() => _error = null),
        ),
      ),
      const SizedBox(height: 9),
      Text(
        mobile
            ? 'Use the number and name registered with your provider. Never enter your Mobile Money PIN.'
            : 'Use the account number and name registered with your bank.',
        style: const TextStyle(color: _muted, fontSize: 12, height: 1.5),
      ),
      _errorText(),
      const SizedBox(height: 24),
      _notice(),
      const SizedBox(height: 22),
      _primary(_busy ? 'Saving…' : 'Save Payout Details', _validForm && !_busy ? _submit : null),
    ];
  }

  List<Widget> _submitted() => [
        const SizedBox(height: 36),
        const Center(
          child: CircleAvatar(
            radius: 38,
            backgroundColor: Color(0xFFFFF3E6),
            child: Icon(Icons.hourglass_top_rounded, size: 40, color: riderAccentText),
          ),
        ),
        const SizedBox(height: 22),
        Text(context.l10n.payoutMethodPayoutDetailsSubmitted,
            textAlign: TextAlign.center,
            style: TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 23)),
        const SizedBox(height: 10),
        Text(
          _method == null
              ? 'SauriMart will check these details. Payouts start once they are approved.'
              : 'SauriMart will check these details. Your current method stays active until then.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted),
        ),
        const SizedBox(height: 24),
        Container(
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
              Text(context.l10n.payoutMethodAccountHolder, style: TextStyle(color: _muted, fontSize: 13)),
              const SizedBox(height: 5),
              Text(_name.text.trim(),
                  style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 19)),
              const SizedBox(height: 5),
              if (_institution != null) Text(_institution!, style: const TextStyle(color: _muted)),
              Text(displayMaskedPayoutAccount(_digits), style: const TextStyle(color: _muted)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _primary('Done', () => setState(() {
              _step = _Step.overview;
              _clearForm();
              _name.clear();
            }), icon: Icons.check_rounded),
      ];
}
