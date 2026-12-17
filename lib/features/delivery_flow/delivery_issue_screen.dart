import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_option_icon.dart';
import '../../shared/widgets/rider_page_header.dart';
import 'delivery_flow_gateway.dart';
import 'delivery_flow_widgets.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

/// A reason the rider can report, mapped to delivery-service FailureReason.
class DeliveryIssue {
  const DeliveryIssue(this.code, this.label, this.icon);
  final String code, label;
  final IconData icon;
}

const _storeIssues = [
  DeliveryIssue('RESTAURANT_NOT_READY', 'Order isn’t ready', Icons.hourglass_bottom_rounded),
  DeliveryIssue('RESTAURANT_CLOSED', 'Store is closed', Icons.storefront_outlined),
];
const _routeIssues = [
  DeliveryIssue('WRONG_ADDRESS', 'Address is wrong', Icons.wrong_location_outlined),
  DeliveryIssue('CUSTOMER_REFUSED_DELIVERY', 'Customer refused the order', Icons.do_not_disturb_on_outlined),
];
const _riderIssues = [
  DeliveryIssue('VEHICLE_BREAKDOWN', 'My vehicle broke down', Icons.two_wheeler_rounded),
  DeliveryIssue('RIDER_ACCIDENT', 'I had an accident', Icons.health_and_safety_outlined),
  DeliveryIssue('SECURITY_CONCERN', 'I don’t feel safe', Icons.gpp_maybe_outlined),
  DeliveryIssue('OTHER', 'Something else', Icons.more_horiz_rounded),
];

/// Reasons that make sense at the stop's stage. Customer no-shows are handled
/// by the customer-unavailable flow, which enforces the wait and contact rules.
List<DeliveryIssue> issuesFor(DeliveryStage stage) => switch (stage) {
  DeliveryStage.toPickup || DeliveryStage.atPickup => [..._storeIssues, ..._riderIssues],
  _ => [..._routeIssues, ..._riderIssues],
};

/// "Can't complete this delivery": pick a reason, add a note, confirm.
/// Pops `true` when the delivery was reported.
class DeliveryIssueScreen extends StatefulWidget {
  const DeliveryIssueScreen({super.key, required this.stop, required this.gateway});
  final DeliveryStop stop;
  final DeliveryFlowGateway gateway;

  @override
  State<DeliveryIssueScreen> createState() => _DeliveryIssueScreenState();
}

class _DeliveryIssueScreenState extends State<DeliveryIssueScreen> {
  DeliveryIssue? _issue;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final issue = _issue;
    if (issue == null) return;
    if (issue.code == 'OTHER' && _note.text.trim().length < 5) {
      setState(() => _error = 'Tell us briefly what happened.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deliveryIssueReportThisDelivery),
        content: Text(
          widget.stop.stage == DeliveryStage.toPickup || widget.stop.stage == DeliveryStage.atPickup
              ? 'The order will be offered to another rider. This can’t be undone.'
              : 'Support will follow up about the order you’re carrying. This can’t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.deliveryIssueGoBack)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.deliveryIssueReport)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      await widget.gateway.fail(widget.stop, note.isEmpty ? issue.label : '${issue.label}: $note', issue.code);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is DeliveryActionException ? error.message : context.l10n.deliveryIssueCouldNotReportTheProblem);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final issues = issuesFor(widget.stop.stage);
    return Scaffold(
      backgroundColor: riderSurface,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(child: Container(
            decoration: const BoxDecoration(color: riderSurface),
            child: Column(children: [
          Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            RiderPageHeader(
              title: context.l10n.deliveryIssueCanTCompleteDelivery,
              subtitle: 'Tell us what happened with this order.',
              onBack: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: RiderColors.surfaceWarm, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                const RiderOptionIcon(Icons.local_shipping_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text(widget.stop.label, style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600))),
              ]),
            ),
            const SizedBox(height: 24),
            const Text('Choose a reason', style: TextStyle(fontFamily: 'Boing', fontSize: 20, color: riderInk)),
            const SizedBox(height: 12),
            RadioGroup<DeliveryIssue>(
              groupValue: _issue,
              onChanged: (value) => setState(() => _issue = value),
              child: Column(
                children: [
                  for (final issue in issues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: _issue == issue ? const Color(0xFFFFF6EF) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: _issue == issue ? riderAccent : riderBorder),
                        ),
                        child: RadioListTile<DeliveryIssue>(
                          value: issue,
                          activeColor: riderAccent,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                          secondary: RiderOptionIcon(issue.icon),
                          title: Text(issue.label, style: const TextStyle(color: riderInk, fontSize: 14, fontWeight: FontWeight.w500)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_issue != null) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: _issue!.code == 'OTHER' ? 'Tell us what happened' : context.l10n.deliveryIssueAddDetailsOptional,
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            ],
            if (_error != null) ...[const SizedBox(height: 8), FlowNotice(_error!)],
          ],
        )),
        Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF0F0F0)))),
          child: FilledButton(
              onPressed: _busy || _issue == null ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF7900),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(_busy ? 'Reporting…' : 'Continue  →'),
            ),
        ),
        ]))),
        ]),
      ),
    );
  }
}
