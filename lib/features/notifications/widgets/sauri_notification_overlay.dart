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
  const SauriOfferSummary({
    this.earnings,
    this.pickupDistance,
    this.merchant,
    this.pickupAddress,
    this.dropoffAddress,
    this.tripDistance,
    this.tripDuration,
  });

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
    final tripMeters = double.tryParse(data['trip_distance_m'] ?? '');
    final tripSeconds = double.tryParse(data['trip_duration_s'] ?? '');
    return SauriOfferSummary(
      earnings: earnings,
      pickupDistance: distance,
      merchant: _blankToNull(merchant),
      pickupAddress: _blankToNull(data['pickup_address']),
      dropoffAddress: _blankToNull(data['delivery_address']),
      tripDistance: tripMeters == null
          ? null
          : tripMeters < 1000
          ? '${tripMeters.round()} m'
          : '${(tripMeters / 1000).toStringAsFixed(1)} km',
      tripDuration: tripSeconds == null
          ? null
          : '${max(1, (tripSeconds / 60).round())} min',
    );
  }

  final String? earnings, pickupDistance, merchant;
  final String? pickupAddress, dropoffAddress, tripDistance, tripDuration;

  /// Whether the push carried the route, so the card can show it.
  bool get hasRoute => pickupAddress != null || dropoffAddress != null;
}

String? _blankToNull(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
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

/// Bottom-sheet alert for an incoming delivery request while the app is open.
///
/// Leads with what the rider earns, then the route (pickup to drop-off) and a
/// draining time bar that runs to the server's expiry. Facts the push did not
/// carry are left out rather than shown as placeholders. When the time runs
/// out the sheet shows an expired state and closes itself.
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
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final sheet = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 30,
            offset: Offset(0, -6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (expiresAt != null && !_expired)
            _TimeBar(expiresAt: expiresAt, startedAt: n.createdAt),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 12 + bottomInset),
            child: _expired
                ? _ExpiredBody(onClose: widget.onDismiss)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        pulse: _pulse,
                        animate: !reduceMotion,
                        style: n.style,
                        expiresAt: expiresAt,
                        startedAt: n.createdAt,
                        onExpired: _onExpired,
                      ),
                      const SizedBox(height: 16),
                      _Headline(offer: offer, title: n.title),
                      const SizedBox(height: 16),
                      if (offer.hasRoute)
                        _Route(offer: offer)
                      else
                        Text(
                          n.body,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: Color(0xFF34465E),
                          ),
                        ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: widget.onDismiss,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: riderInk,
                                minimumSize: const Size.fromHeight(54),
                                side: const BorderSide(color: riderBorder),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text('Not now'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: widget.onView,
                              style: FilledButton.styleFrom(
                                backgroundColor: riderAccent,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(54),
                                textStyle: const TextStyle(
                                  fontFamily: 'Boing',
                                  fontSize: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(n.style.actionLabel),
                            ),
                          ),
                        ],
                      ),
                      if (widget.queued > 0) ...[
                        const SizedBox(height: 10),
                        Text(
                          '${widget.queued} more notification${widget.queued == 1 ? '' : 's'} waiting',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: sauriMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );

    return Material(
      color: riderInk.withValues(alpha: 0.55),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: reduceMotion
              ? sheet
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, offset, child) => FractionalTranslation(
                    translation: Offset(0, offset),
                    child: child,
                  ),
                  child: sheet,
                ),
        ),
      ),
    );
  }
}

/// Full-width bar that drains smoothly from the request's arrival to its expiry.
class _TimeBar extends StatefulWidget {
  const _TimeBar({required this.expiresAt, required this.startedAt});
  final DateTime expiresAt, startedAt;
  @override
  State<_TimeBar> createState() => _TimeBarState();
}

class _TimeBarState extends State<_TimeBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    final total = widget.expiresAt.difference(widget.startedAt);
    final left = widget.expiresAt.difference(DateTime.now());
    if (total > Duration.zero && left > Duration.zero) {
      _controller.value = (left.inMilliseconds / total.inMilliseconds).clamp(
        0.0,
        1.0,
      );
      _controller.animateTo(0, duration: left);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final left = widget.expiresAt.difference(DateTime.now());
      return LinearProgressIndicator(
        value: _controller.value,
        minHeight: 5,
        backgroundColor: const Color(0xFFFFE3CF),
        color: left.inSeconds < 10 ? const Color(0xFFE5483B) : riderAccent,
      );
    },
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.pulse,
    required this.animate,
    required this.style,
    required this.expiresAt,
    required this.startedAt,
    required this.onExpired,
  });
  final Animation<double> pulse;
  final bool animate;
  final SauriNotificationStyle style;
  final DateTime? expiresAt;
  final DateTime startedAt;
  final VoidCallback onExpired;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _PulsingIcon(animation: pulse, animate: animate, style: style),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          style.label.toUpperCase(),
          style: const TextStyle(
            fontSize: 12,
            letterSpacing: 1,
            fontWeight: FontWeight.w600,
            color: riderAccentText,
          ),
        ),
      ),
      if (expiresAt != null)
        SauriCountdown(
          expiresAt: expiresAt!,
          startedAt: startedAt,
          size: 46,
          onExpired: onExpired,
        ),
    ],
  );
}

/// The rider's pay, with trip distance and time beside it.
class _Headline extends StatelessWidget {
  const _Headline({required this.offer, required this.title});
  final SauriOfferSummary offer;
  final String title;

  @override
  Widget build(BuildContext context) {
    // Without a route card, the pickup distance sits with the trip facts.
    final trip = <(IconData, String)>[
      if (!offer.hasRoute && offer.pickupDistance != null)
        (Icons.near_me_rounded, '${offer.pickupDistance} away'),
      if (offer.tripDistance != null)
        (Icons.route_rounded, offer.tripDistance!),
      if (offer.tripDuration != null)
        (Icons.schedule_rounded, offer.tripDuration!),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (offer.earnings != null) ...[
                Text(
                  context.l10n.sauriNotificationOverlayEstEarnings,
                  style: const TextStyle(fontSize: 12.5, color: sauriMuted),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    offer.earnings!,
                    style: const TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 38,
                      height: 1.05,
                      color: riderInk,
                    ),
                  ),
                ),
              ] else
                Text(
                  offer.merchant ?? title,
                  style: const TextStyle(
                    fontFamily: 'Boing',
                    fontSize: 24,
                    color: riderInk,
                  ),
                ),
            ],
          ),
        ),
        if (trip.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, fact) in trip.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                  child: _Chip(icon: fact.$1, text: fact.$2),
                ),
            ],
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: riderSurface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: riderBorder),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: riderInk),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 13, color: riderInk)),
      ],
    ),
  );
}

/// Pickup and drop-off joined by a line, as in a trip summary.
class _Route extends StatelessWidget {
  const _Route({required this.offer});
  final SauriOfferSummary offer;

  @override
  Widget build(BuildContext context) {
    final pickupTitle =
        offer.merchant ?? context.l10n.sauriNotificationOverlayPickup;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: riderSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: riderBorder),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _Dot(color: riderAccent, square: false),
                  Expanded(child: _Dashes()),
                  _Dot(color: riderInk, square: true),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Stop(
                    title: pickupTitle,
                    subtitle: offer.merchant == null
                        ? null
                        : offer.pickupAddress,
                    trailing: offer.pickupDistance == null
                        ? null
                        : '${offer.pickupDistance} away',
                    fallback: offer.pickupAddress,
                  ),
                  const SizedBox(height: 14),
                  _Stop(title: 'Drop-off', subtitle: offer.dropoffAddress),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.title,
    this.subtitle,
    this.trailing,
    this.fallback,
  });
  final String title;
  final String? subtitle, trailing, fallback;

  @override
  Widget build(BuildContext context) {
    final detail = subtitle ?? fallback;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 15.5,
                  color: riderInk,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Text(
                trailing!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: riderAccentText,
                ),
              ),
            ],
          ],
        ),
        if (detail != null) ...[
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.3,
              color: sauriMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.square});
  final Color color;
  final bool square;
  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: color,
      shape: square ? BoxShape.rectangle : BoxShape.circle,
      borderRadius: square ? BorderRadius.circular(3) : null,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 4),
      ],
    ),
  );
}

/// Dashed connector between the stops, painted so it works inside
/// IntrinsicHeight (a LayoutBuilder cannot report intrinsic sizes).
class _Dashes extends StatelessWidget {
  const _Dashes();
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(2, 0), painter: _DashPainter());
}

class _DashPainter extends CustomPainter {
  const _DashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = riderBorder
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const dash = 3.5, gap = 3.5;
    final x = size.width / 2;
    for (var y = gap; y + dash <= size.height - gap; y += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(x, y + dash), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}

class _ExpiredBody extends StatelessWidget {
  const _ExpiredBody({required this.onClose});
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Icon(Icons.timer_off_outlined, size: 40, color: sauriMuted),
      const SizedBox(height: 10),
      const Text(
        'Request expired',
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Boing', fontSize: 20, color: riderInk),
      ),
      const SizedBox(height: 6),
      const Text(
        'New requests will keep coming while you are online.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13.5, color: sauriMuted),
      ),
      const SizedBox(height: 18),
      OutlinedButton(
        onPressed: onClose,
        style: OutlinedButton.styleFrom(
          foregroundColor: riderInk,
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: riderBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: const Text('Close'),
      ),
    ],
  );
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
    width: 44,
    height: 44,
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Stack(
        alignment: Alignment.center,
        children: [
          if (animate)
            Transform.scale(
              scale: 1 + animation.value * 0.45,
              child: Container(
                width: 38,
                height: 38,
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
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: riderAccent,
          shape: BoxShape.circle,
        ),
        child: Icon(style.icon, color: Colors.white, size: 21),
      ),
    ),
  );
}
