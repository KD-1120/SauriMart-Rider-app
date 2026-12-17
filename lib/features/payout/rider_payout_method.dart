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

const _muted = RiderColors.inkMuted;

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

  /// Methods for the rider's country, from delivery-service.
  List<PayoutMethodConfig>? _methods;
  bool _methodsLoading = false;
  String? _methodsError;
  PayoutMethodConfig? _selected;

  PayoutInstitution? _institution;
  String? _listError;
  bool _listLoading = false;
  final _lists = <String, List<PayoutInstitution>>{};

  /// One controller per configured field key; kept across method switches so
  /// a holder name typed once carries over.
  final _controllers = <String, TextEditingController>{};
  PayoutMethod? _method;
  PayoutReview? _review;
  bool _busy = false;
  String? _error;

  /// What was submitted, for the confirmation step.
  String? _submittedName, _submittedAccount;

  late final PayoutGateway? _gateway = widget.gateway ??
      (RiderSession.instance.signedIn ? ServerPayoutGateway(RiderSession.instance) : null);

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    _loadStatus();
    _loadMethods();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String key) => _controllers.putIfAbsent(key, TextEditingController.new);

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

  Future<void> _loadMethods() async {
    final gateway = _gateway;
    if (gateway == null || _methodsLoading) return;
    setState(() {
      _methodsLoading = true;
      _methodsError = null;
    });
    try {
      final methods = await gateway.methods();
      if (!mounted) return;
      setState(() {
        _methods = methods;
        if (methods.isEmpty) _methodsError = 'Payouts aren’t available in your country yet. Please contact support.';
      });
      if (_step == _Step.form && _selected == null && methods.isNotEmpty) _choose(methods.first);
    } catch (_) {
      if (mounted) setState(() => _methodsError = 'Couldn’t load payout methods. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _methodsLoading = false);
    }
  }

  bool get _validForm {
    final method = _selected;
    if (method == null || _institution == null) return false;
    return method.fields.every((f) => f.accepts(_controller(f.key).text, dialCode: method.dialCode));
  }

  String get _minimum {
    final value = widget.minimumPesewas ?? (widget.country == 'NG' ? 1100000 : 10000);
    final currency = widget.country == 'NG' ? 'NGN' : 'GHS';
    return '${riderCurrencySymbol(currency)}${(value / 100).toStringAsFixed(value % 100 == 0 ? 0 : 2)}';
  }

  void _start() {
    setState(() {
      _step = _Step.form;
      _error = null;
    });
    final methods = _methods;
    if (methods != null && methods.isNotEmpty) {
      _choose(_selected ?? methods.first);
    } else {
      _loadMethods();
    }
  }

  /// Switches the form to [method]; the account fields start empty.
  void _choose(PayoutMethodConfig method) {
    setState(() {
      _selected = method;
      _institution = null;
      _listError = null;
      _error = null;
      for (final f in method.fields) {
        if (f.key != 'account_name') _controller(f.key).clear();
      }
    });
    _loadList(method);
  }

  void _clearForm() {
    _institution = null;
    _error = null;
    for (final c in _controllers.values) {
      c.clear();
    }
  }

  Future<void> _loadList(PayoutMethodConfig method) async {
    final gateway = _gateway;
    if (gateway == null || _lists.containsKey(method.id)) return;
    setState(() {
      _listLoading = true;
      _listError = null;
    });
    try {
      final list = await gateway.institutions(method);
      if (!mounted) return;
      setState(() {
        _lists[method.id] = list;
        if (list.isEmpty && _selected?.id == method.id) {
          _listError = 'No options are available for ${method.label} right now. Please try again.';
        }
      });
    } catch (_) {
      if (mounted && _selected?.id == method.id) {
        setState(() => _listError = 'Couldn’t load the ${method.institutionLabel.toLowerCase()} list. Check your connection and try again.');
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
    final method = _selected, institution = _institution;
    if (!_validForm || _busy || method == null || institution == null) return;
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
    final values = {
      for (final f in method.fields)
        if (_controller(f.key).text.trim().isNotEmpty) f.key: _controller(f.key).text.trim(),
    };
    try {
      final review = await gateway.submit(method, institution, values);
      if (!mounted) return;
      setState(() {
        _review = review;
        _submittedName = method.fields
            .where((f) => f.key == 'account_name')
            .map((f) => f.measured(values['account_name'] ?? ''))
            .firstOrNull;
        _submittedAccount = values['account_number'];
        _step = _Step.submitted;
      });
    } on RiderApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.statusCode == 429
            ? 'Too many changes in a short time. Please try again later.'
            : error.statusCode == 400 && error.message.trim().isNotEmpty
                ? error.message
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
        decoration: BoxDecoration(color: RiderColors.surfaceWarm, borderRadius: BorderRadius.circular(14)),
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
      _ => (Icons.check_circle_outline, RiderColors.success2, '', ''),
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
            switch (_methods?.map((m) => m.label).toList()) {
              final labels? when labels.length == 1 => 'Set up ${labels.single} to receive your earnings.',
              final labels? when labels.length > 1 =>
                'Set up ${labels.sublist(0, labels.length - 1).join(', ')} or ${labels.last} to receive your earnings.',
              _ => 'Set up a payout method to receive your earnings.',
            },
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
              decoration: BoxDecoration(color: RiderColors.tintBlueGrey, borderRadius: BorderRadius.circular(12)),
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
            Text(context.l10n.payoutMethodActive, style: TextStyle(color: RiderColors.success2, fontSize: 12)),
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

  static IconData _methodIcon(String icon) => switch (icon) {
        'phone' => Icons.phone_android_rounded,
        'wallet' => Icons.account_balance_wallet_outlined,
        _ => Icons.account_balance_outlined,
      };

  static IconData? _fieldIcon(String? icon) => switch (icon) {
        'phone' => Icons.phone_outlined,
        'bank' => Icons.account_balance_outlined,
        'person' => Icons.person_outline_rounded,
        'number' => Icons.numbers_rounded,
        _ => null,
      };

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(color: riderInk, fontSize: 13, fontWeight: FontWeight.w500)),
      );

  Widget _methodPicker(List<PayoutMethodConfig> methods) => Semantics(
        label: 'Payout method',
        child: RiderDropdown<String>(
          key: const Key('payout-method'),
          value: _selected?.id,
          label: 'Payout method',
          hint: 'Select a payout method',
          icon: _selected == null ? null : _methodIcon(_selected!.icon),
          options: [
            for (final m in methods)
              RiderDropdownOption(
                value: m.id,
                label: m.description == null ? m.label : '${m.label} · ${m.description}',
                selectedLabel: m.label,
                leading: Icon(_methodIcon(m.icon), color: riderInk, size: 20),
              ),
          ],
          onChanged: _busy
              ? null
              : (id) {
                  final method = methods.where((m) => m.id == id).firstOrNull;
                  if (method != null && method.id != _selected?.id) _choose(method);
                },
        ),
      );

  Widget _institutionPicker(PayoutMethodConfig method) {
    final options = _lists[method.id] ?? const <PayoutInstitution>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: method.institutionLabel,
          child: RiderDropdown<String>(
            key: const Key('payout-institution'),
            value: _institution?.code,
            label: method.institutionLabel,
            hint: _listLoading ? 'Loading…' : method.institutionHint,
            options: [for (final o in options) RiderDropdownOption(value: o.code, label: o.name)],
            onChanged: _busy || _listLoading || options.isEmpty
                ? null
                : (code) => setState(() {
                      _institution = options.where((o) => o.code == code).firstOrNull;
                      _error = null;
                    }),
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
                      _lists.remove(method.id);
                      _loadList(method);
                    },
              child: Text(context.l10n.commonRetry),
            ),
          ),
        ],
      ],
    );
  }

  /// One configured detail. Icons appear only where the configuration asks.
  Widget _detailField(PayoutMethodConfig method, PayoutFieldConfig field) {
    final icon = _fieldIcon(field.icon);
    final phone = field.keyboard == PayoutFieldKeyboard.phone;
    final digits = phone || field.keyboard == PayoutFieldKeyboard.number;
    // Room for a typed dial code or leading 0 on phone numbers.
    final maxInput = phone ? (field.maxLength ?? 15) + (method.dialCode?.length ?? 0) + 1 : field.maxLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(field.required ? field.label : '${field.label} (optional)'),
        Semantics(
          label: field.label,
          child: TextField(
            key: Key('payout-field-${field.key}'),
            controller: _controller(field.key),
            enabled: !_busy,
            keyboardType: switch (field.keyboard) {
              PayoutFieldKeyboard.phone => TextInputType.phone,
              PayoutFieldKeyboard.number => TextInputType.number,
              PayoutFieldKeyboard.name => TextInputType.name,
              PayoutFieldKeyboard.text => TextInputType.text,
            },
            textCapitalization:
                field.keyboard == PayoutFieldKeyboard.name ? TextCapitalization.words : TextCapitalization.none,
            inputFormatters: [
              if (digits) FilteringTextInputFormatter.digitsOnly,
              if (maxInput != null) LengthLimitingTextInputFormatter(maxInput),
            ],
            decoration: InputDecoration(
              hintText: field.hint,
              prefixText: phone && method.dialCode != null ? '+${method.dialCode} ' : null,
              prefixIcon: icon == null ? null : Icon(icon, color: riderInk),
            ),
            onChanged: (_) => setState(() => _error = null),
          ),
        ),
      ],
    );
  }

  List<Widget> _form() {
    final methods = _methods;
    final method = _selected;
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
          style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 20)),
      const SizedBox(height: 6),
      Text(context.l10n.payoutMethodSelectWhereYouWantYour, style: const TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(height: 16),
      if (_gateway == null)
        const RiderInlineNotice(message: 'Sign in to set up your payout method.')
      else if (methods == null && _methodsError == null)
        const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: riderAccent)))
      else if (_methodsError != null) ...[
        RiderInlineNotice(message: _methodsError!),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: _methodsLoading ? null : _loadMethods, child: Text(context.l10n.commonRetry)),
        ),
      ] else ...[
        _methodPicker(methods!),
        if (method != null) ...[
          const SizedBox(height: 28),
          Text('${method.label} details',
              style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 20)),
          const SizedBox(height: 18),
          _fieldLabel(method.institutionLabel),
          _institutionPicker(method),
          for (final field in method.fields) ...[
            const SizedBox(height: 18),
            _detailField(method, field),
          ],
          if (method.help != null) ...[
            const SizedBox(height: 9),
            Text(method.help!, style: const TextStyle(color: _muted, fontSize: 12, height: 1.5)),
          ],
        ],
      ],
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
            style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 23)),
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
              Text(context.l10n.payoutMethodAccountHolder, style: const TextStyle(color: _muted, fontSize: 13)),
              const SizedBox(height: 5),
              Text(_submittedName ?? '',
                  style: const TextStyle(color: riderInk, fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 19)),
              const SizedBox(height: 5),
              if (_institution != null) Text(_institution!.name, style: const TextStyle(color: _muted)),
              Text(displayMaskedPayoutAccount(_submittedAccount), style: const TextStyle(color: _muted)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _primary('Done', () => setState(() {
              _step = _Step.overview;
              _clearForm();
            }), icon: Icons.check_rounded),
      ];
}
