import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import 'delivery_flow_widgets.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

/// What happened to the delivery the rider was on.
enum DeliveryOutcome { delivered, reported, cancelled, reassigned }

/// Full-screen result after a delivery ends, with the next step: the next
/// batch stop, or back to requests.
class DeliveryOutcomeScreen extends StatelessWidget {
  const DeliveryOutcomeScreen({
    super.key,
    required this.outcome,
    this.stop,
    this.nextStop,
    this.onNext,
    required this.onDone,
  });

  final DeliveryOutcome outcome;
  final DeliveryStop? stop;

  /// Remaining batch stop, if any.
  final DeliveryStop? nextStop;
  final VoidCallback? onNext;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final (icon, color, title, message) = switch (outcome) {
      DeliveryOutcome.delivered => (
        Icons.check_circle_rounded,
        const Color(0xFF11783D),
        'Delivered!',
        nextStop == null ? 'Great job. You’re ready for your next request.' : 'Nice. Head to your next stop.',
      ),
      DeliveryOutcome.reported => (
        Icons.report_gmailerrorred_rounded,
        riderAccentText,
        'Problem reported',
        'Thanks for letting us know. Support will follow up if anything else is needed.',
      ),
      DeliveryOutcome.cancelled => (
        Icons.cancel_outlined,
        const Color(0xFFAF322B),
        'Delivery cancelled',
        'This order was cancelled. If you already collected it, contact support for return instructions.',
      ),
      DeliveryOutcome.reassigned => (
        Icons.swap_horiz_rounded,
        flowMuted,
        'Delivery reassigned',
        'This delivery is no longer yours. Stay online to receive new requests.',
      ),
    };
    final earnings = outcome == DeliveryOutcome.delivered ? stop?.earningsText : null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDone();
      },
      child: Scaffold(
        backgroundColor: riderSurface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(icon, size: 72, color: color),
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'Boing', fontSize: 30, color: riderInk),
                ),
                const SizedBox(height: 10),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(color: flowMuted, height: 1.45)),
                if (earnings != null) ...[
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF102E50),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        Text(context.l10n.deliveryOutcomeYouEarned, style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 4),
                        Text(
                          earnings,
                          style: const TextStyle(fontFamily: 'Boing', fontSize: 32, color: Colors.white),
                        ),
                        if (stop?.orderNumber != null)
                          Text(stop!.label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                if (nextStop != null && onNext != null) ...[
                  FilledButton(
                    onPressed: onNext,
                    style: FilledButton.styleFrom(
                      backgroundColor: riderAccent,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(context.l10n.deliveryOutcomeNextStop(nextStop!.dropoffAddress), overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(height: 8),
                ],
                (nextStop != null && onNext != null)
                    ? TextButton(
                        onPressed: onDone,
                        style: TextButton.styleFrom(foregroundColor: riderInk, minimumSize: const Size.fromHeight(46)),
                        child: Text(context.l10n.deliveryOutcomeBackToHome),
                      )
                    : FilledButton(
                        onPressed: onDone,
                        style: FilledButton.styleFrom(
                          backgroundColor: riderAccent,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(context.l10n.deliveryOutcomeBackToHome),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
