import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

const flowMuted = Color(0xFF526581);

/// Drag-to-confirm button for irreversible delivery steps, so a pocket tap
/// cannot mark a pickup or arrival. Screen readers get a plain button.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.enabled = true,
    this.busy = false,
    this.hint,
  });
  final String label;
  final Future<void> Function() onConfirmed;
  final bool enabled, busy;

  /// Shown under the slider when disabled (e.g. "Move within 150 m").
  final String? hint;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  double _drag = 0;
  static const _knob = 52.0;

  Future<void> _confirm() async {
    HapticFeedback.mediumImpact();
    await widget.onConfirmed();
    if (mounted) setState(() => _drag = 0);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && !widget.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          enabled: active,
          label: widget.label,
          onTap: active ? _confirm : null,
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final travel = constraints.maxWidth - _knob - 8;
              final progress = travel <= 0 ? 0.0 : (_drag / travel).clamp(0.0, 1.0);
              return Container(
                height: 60,
                decoration: BoxDecoration(
                  color: active ? riderAccent : const Color(0xFFCFD6DE),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Center(
                      child: Opacity(
                        opacity: 1 - progress * 0.8,
                        child: Text(
                          widget.busy ? 'Updating…' : widget.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'Boing',
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 4 + _drag,
                      child: GestureDetector(
                        onHorizontalDragUpdate: active
                            ? (d) => setState(() => _drag = (_drag + d.delta.dx).clamp(0.0, travel))
                            : null,
                        onHorizontalDragEnd: active
                            ? (_) {
                                // Read the live drag, not the value from the last
                                // build: a fast swipe can end before a rebuild.
                                if (travel > 0 && _drag / travel > 0.85) {
                                  setState(() => _drag = travel);
                                  _confirm();
                                } else {
                                  setState(() => _drag = 0);
                                }
                              }
                            : null,
                        child: Container(
                          width: _knob,
                          height: _knob,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: widget.busy
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: riderAccent),
                                )
                              : Icon(
                                  Icons.double_arrow_rounded,
                                  color: active ? riderAccent : flowMuted,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (!widget.enabled && widget.hint != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.hint!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: flowMuted),
          ),
        ],
      ],
    );
  }
}

/// Pickup → drop-off progress for the current stop.
class StageTimeline extends StatelessWidget {
  const StageTimeline({super.key, required this.stage});
  final DeliveryStage stage;

  @override
  Widget build(BuildContext context) {
    final step = switch (stage) {
      DeliveryStage.toPickup => 0,
      DeliveryStage.atPickup => 1,
      DeliveryStage.toDropoff => 2,
      DeliveryStage.atDropoff => 3,
      _ => 4,
    };
    const labels = ['Go to store', 'Collect', 'Go to customer', 'Handover'];
    return Semantics(
      label: context.l10n.deliveryFlowWidgetsStepOf4(step.clamp(0, 3) + 1, labels[step.clamp(0, 3)]),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: i < step
                          ? riderInk
                          : i == step
                          ? riderAccent
                          : riderBorder,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 10.5,
                      color: i == step ? riderAccentText : flowMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (i < 3) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// Round labelled action (Navigate, Call, Chat, Help).
class FlowAction extends StatelessWidget {
  const FlowAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: onTap == null
                    ? const Color(0xFFEEF2F6)
                    : highlight
                    ? riderAccent
                    : const Color(0xFFFFF1E7),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: onTap == null
                    ? flowMuted
                    : highlight
                    ? Colors.white
                    : riderAccent,
              ),
            ),
            const SizedBox(height: 5),
            Text(label, style: const TextStyle(fontSize: 12, color: riderInk)),
          ],
        ),
      ),
    ),
  );
}

/// Inline error/info strip used across the delivery flow.
class FlowNotice extends StatelessWidget {
  const FlowNotice(this.message, {super.key, this.error = true});
  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? const Color(0xFFAF322B) : const Color(0xFF145B83);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: error ? const Color(0xFFFFF3F1) : const Color(0xFFF1F7FB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(error ? Icons.error_outline : Icons.info_outline, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 13, color: riderInk, height: 1.35)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "mm:ss" for timers.
String formatClock(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
}
