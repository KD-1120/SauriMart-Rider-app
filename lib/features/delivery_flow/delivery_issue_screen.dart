import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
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
  DeliveryIssue('ITEM_OUT_OF_STOCK', 'Items are out of stock', Icons.remove_shopping_cart_outlined),
  DeliveryIssue('PACKAGE_TOO_LARGE', 'Order is too large to carry', Icons.inventory_2_outlined),
];
const _routeIssues = [
  DeliveryIssue('WRONG_ADDRESS', 'Address is wrong', Icons.wrong_location_outlined),
  DeliveryIssue('ADDRESS_NOT_FOUND', 'Can’t find the address', Icons.location_searching_rounded),
  DeliveryIssue('ACCESS_RESTRICTED', 'Can’t get access', Icons.block_rounded),
  DeliveryIssue('CUSTOMER_REFUSED_DELIVERY', 'Customer refused the order', Icons.do_not_disturb_on_outlined),
  DeliveryIssue('PACKAGE_DAMAGED', 'Order is damaged', Icons.broken_image_outlined),
];
const _riderIssues = [
  DeliveryIssue('VEHICLE_BREAKDOWN', 'My vehicle broke down', Icons.two_wheeler_rounded),
  DeliveryIssue('RIDER_ACCIDENT', 'I had an accident', Icons.health_and_safety_outlined),
  DeliveryIssue('SECURITY_CONCERN', 'I don’t feel safe', Icons.gpp_maybe_outlined),
  DeliveryIssue('WEATHER', 'Unsafe weather', Icons.thunderstorm_outlined),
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
      appBar: AppBar(backgroundColor: riderSurface, title: Text(context.l10n.deliveryIssueCanTCompleteDelivery)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(context.l10n.deliveryIssueWhatSTheProblem, style: TextStyle(fontFamily: 'Boing', fontSize: 22, color: riderInk)),
            const SizedBox(height: 4),
            Text(widget.stop.label, style: const TextStyle(color: flowMuted)),
            const SizedBox(height: 16),
            RadioGroup<DeliveryIssue>(
              groupValue: _issue,
              onChanged: (value) => setState(() => _issue = value),
              child: Column(
                children: [
                  for (final issue in issues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: _issue == issue ? riderAccent : riderBorder),
                        ),
                        child: RadioListTile<DeliveryIssue>(
                          value: issue,
                          activeColor: riderAccent,
                          secondary: Icon(issue.icon, color: riderAccent),
                          title: Text(issue.label, style: const TextStyle(color: riderInk)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.l10n.deliveryIssueAddDetailsOptional,
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            if (_error != null) ...[const SizedBox(height: 8), FlowNotice(_error!)],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _issue == null ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFAF322B),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(_busy ? 'Reporting…' : 'Report problem'),
            ),
          ],
        ),
      ),
    );
  }
}
