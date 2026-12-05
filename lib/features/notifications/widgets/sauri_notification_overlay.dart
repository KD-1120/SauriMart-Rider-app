import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../../../shared/rider_money.dart';
import '../sauri_notification.dart';
import 'sauri_notification_card.dart';
import '../../../l10n/l10n.dart';

/// Offer facts carried in a delivery-request push, when the server sends them.
class SauriOfferSummary {
  const SauriOfferSummary({this.earnings, this.pickupDistance, this.merchant});

  factory SauriOfferSummary.of(SauriNotification notification) {
    final data = notification.data;
    String? earnings;
    final amount = double.tryParse(
      data['estimated_earnings'] ?? data['earnings'] ?? data['amount'] ?? '',
    );
    if (amount != null) {
      earnings =
          '${riderCurrencySymbol(data['currency'] ?? 'GHS')}${amount.toStringAsFixed(2)}';
    }
    String? distance;
    final meters = double.tryParse(data['pickup_distance_m'] ?? '');
    if (meters != null) {
      distance = meters < 1000
          ? '${meters.round()} m'
          : '${(meters / 1000).toStringAsFixed(1)} km';
    }
    final merchant = data['merchant'] ?? data['store_name'];
    return SauriOfferSummary(
      earnings: earnings,
      pickupDistance: distance,
      merchant: merchant,
    );
  }

  final String? earnings, pickupDistance, merchant;
}

/// Seconds left until [expiresAt], rebuilt every second. Shows a ring that
/// drains from the notification's creation time to its server expiry.
class SauriCountdown extends StatefulWidget {
  const SauriCountdown({
    super.key,
    required this.expiresAt,
    required this.startedAt,
    this.size = 54,
    this.onExpired,
    this.light = false,
  });
  final DateTime expiresAt, startedAt;
  final double size;
  final VoidCallback? onExpired;

  /// White text for dark backgrounds.
  final bool light;

  @override
  State<SauriCountdown> createState() => _SauriCountdownState();
}

class _SauriCountdownState extends State<SauriCountdown> {
  Timer? _timer;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() {});
    if (!_fired && !DateTime.now().isBefore(widget.expiresAt)) {
      _fired = true;
      _timer?.cancel();
      widget.onExpired?.call();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final left = widget.expiresAt.difference(now);
    final total = widget.expiresAt.difference(widget.startedAt);
    final seconds = max(0, (left.inMilliseconds / 1000).ceil());
    final fraction = total.inMilliseconds <= 0
        ? 0.0
        : (left.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final urgent = seconds <= 10;
    final label = seconds >= 60
        ? '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'
        : '$seconds';
    return Semantics(
      container: true,
      label: context.l10n.sauriNotificationOverlaySecondsLeft(seconds),
      liveRegion: seconds <= 10,
      excludeSemantics: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: fraction,
              strokeWidth: widget.size / 12,
              strokeCap: StrokeCap.round,
              backgroundColor: widget.light
                  ? Colors.white.withValues(alpha: 0.18)
                  : const Color(0xFFFFE3CF),
              color: urgent ? const Color(0xFFE5483B) : riderAccent,
            ),
            Center(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Boing',
                  fontSize: widget.size * 0.32,
                  color: widget.light ? Colors.white : riderInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen alert for an incoming delivery request while the app is open.
///
/// The countdown runs to the server's expiry. When it ends the overlay shows
/// an expired state and closes itself.
class SauriNotificationOverlay extends StatefulWidget {
  const SauriNotificationOverlay({
    super.key,
    required this.notification,
    required this.onView,
    required this.onDismiss,
    this.queued = 0,
  });
  final SauriNotification notification;
  final VoidCallback onView, onDismiss;

  /// Other notifications waiting behind this one.
  final int queued;

  @override
  State<SauriNotificationOverlay> createState() =>
      _SauriNotificationOverlayState();
}

class _SauriNotificationOverlayState extends State<SauriNotificationOverlay>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();
  bool _expired = false;
  Timer? _close;

  @override
  void initState() {
    super.initState();
    _expired = widget.notification.isExpired();
  }

  @override
  void didUpdateWidget(covariant SauriNotificationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notification.id != widget.notification.id) {
      _close?.cancel();
      _expired = widget.notification.isExpired();
    }
  }

  void _onExpired() {
    if (!mounted) return;
    setState(() => _expired = true);
    _close = Timer(const Duration(seconds: 3), widget.onDismiss);
  }

  @override
  void dispose() {
    _pulse.dispose();
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notification;
    final offer = SauriOfferSummary.of(n);
    final expiresAt = n.expiresAt;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Material(
      color: riderInk.withValues(alpha: 0.72),
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PulsingIcon(
                        animation: _pulse,
                        animate: !reduceMotion && !_expired,
                        style: n.style,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _expired
                                  ? 'REQUEST EXPIRED'
                                  : n.style.label.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.8,
                                color: _expired ? sauriMuted : riderAccentText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              offer.merchant ?? n.title,
                              style: const TextStyle(
                                fontFamily: 'Boing',
                                fontSize: 22,
                                color: riderInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (expiresAt != null && !_expired)
                        SauriCountdown(
                          expiresAt: expiresAt,
                          startedAt: n.createdAt,
                          onExpired: _onExpired,
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _Stat(
                        icon: Icons.payments_outlined,
                        label: context.l10n.sauriNotificationOverlayEstEarnings,
                        value: offer.earnings ?? 'See offer',
                      ),
                      const SizedBox(width: 10),
                      _Stat(
                        icon: Icons.storefront_outlined,
                        label: context.l10n.sauriNotificationOverlayPickup,
                        value: offer.pickupDistance ?? 'Nearby',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _expired
                        ? 'This request is no longer available. New requests will keep coming while you are online.'
                        : n.body,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Color(0xFF34465E),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!_expired)
                    FilledButton.icon(
                      onPressed: widget.onView,
                      style: FilledButton.styleFrom(
                        backgroundColor: riderAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.visibility_outlined),
                      label: Text(n.style.actionLabel),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: widget.onDismiss,
                    style: TextButton.styleFrom(
                      foregroundColor: riderInk,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    child: Text(_expired ? 'Close' : 'Not now'),
                  ),
                  if (widget.queued > 0)
                    Text(
                      '${widget.queued} more notification${widget.queued == 1 ? '' : 's'} waiting',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: sauriMuted),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsingIcon extends StatelessWidget {
  const _PulsingIcon({
    required this.animation,
    required this.animate,
    required this.style,
  });
  final Animation<double> animation;
  final bool animate;
  final SauriNotificationStyle style;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 58,
    height: 58,
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Stack(
        alignment: Alignment.center,
        children: [
          if (animate)
            Transform.scale(
              scale: 1 + animation.value * 0.45,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: riderAccent.withValues(
                    alpha: 0.28 * (1 - animation.value),
                  ),
                ),
              ),
            ),
          child!,
        ],
      ),
      child: Container(
        width: 52,
        height: 52,
        decoration: const BoxDecoration(
          color: riderAccent,
          shape: BoxShape.circle,
        ),
        child: Icon(style.icon, color: Colors.white, size: 28),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: riderSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: riderBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: riderAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: sauriMuted),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Boing',
                    fontSize: 16,
                    color: riderInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
