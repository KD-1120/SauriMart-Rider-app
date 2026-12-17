import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../sauri_notification.dart';
import '../sauri_notification_hub.dart';
import 'sauri_notification_card.dart';
import 'sauri_notification_overlay.dart';
import '../../../l10n/l10n.dart';

/// In-app notification banner. One component covers every notification
/// kind; the kind supplies the icon, colours, label and action.
///
/// Compact shows one line of body text. Expanded shows the full body and the
/// action button. Delivery requests also show earnings, pickup distance and a
/// countdown to the server expiry.
class SauriNotificationBanner extends StatelessWidget {
  const SauriNotificationBanner({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDismiss,
    this.expanded = false,
    this.onToggleExpanded,
    this.stacked = 0,
  });
  final SauriNotification notification;
  final VoidCallback onTap, onDismiss;
  final bool expanded;
  final VoidCallback? onToggleExpanded;

  /// Number of further banners behind this one, drawn as card edges.
  final int stacked;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final style = n.style;
    final offer = n.kind == SauriNotificationKind.deliveryRequest
        ? SauriOfferSummary.of(n)
        : null;
    final card = Material(
      color: Colors.white,
      elevation: 0,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: riderBorder),
            boxShadow: [
              BoxShadow(
                color: riderInk.withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SauriNotificationIcon(style: style, size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${style.label.toUpperCase()} · ${sauriNotificationTime(n.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.6,
                        color: style.accent == riderInk
                            ? sauriMuted
                            : style.accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      n.title,
                      maxLines: expanded ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Boing',
                        fontSize: 15.5,
                        color: riderInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      n.body,
                      maxLines: expanded ? 8 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: RiderColors.inkSoft,
                      ),
                    ),
                    if (offer != null &&
                        (offer.earnings != null ||
                            offer.pickupDistance != null)) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (offer.earnings != null)
                            _Pill(
                              icon: Icons.payments_outlined,
                              text: offer.earnings!,
                            ),
                          if (offer.pickupDistance != null)
                            _Pill(
                              icon: Icons.near_me_outlined,
                              text: '${offer.pickupDistance} to pickup',
                            ),
                        ],
                      ),
                    ],
                    if (expanded) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: onTap,
                            style: FilledButton.styleFrom(
                              backgroundColor: riderAccent,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(style.actionLabel),
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: onDismiss,
                            style: TextButton.styleFrom(
                              foregroundColor: riderInk,
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(context.l10n.sauriNotificationBannerDismiss),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  if (offer != null && n.expiresAt != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 4),
                      child: SauriCountdown(
                        expiresAt: n.expiresAt!,
                        startedAt: n.createdAt,
                        size: 38,
                        onExpired: onDismiss,
                      ),
                    )
                  else
                    _IconAction(
                      icon: Icons.close_rounded,
                      label: context.l10n.sauriNotificationBannerDismissNotification,
                      onTap: onDismiss,
                    ),
                  if (onToggleExpanded != null)
                    _IconAction(
                      icon: expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      label: expanded ? 'Show less' : 'Show more',
                      onTap: onToggleExpanded!,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (stacked == 0) return card;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = stacked.clamp(0, 2); i > 0; i--)
          Positioned(
            left: 10.0 * i,
            right: 10.0 * i,
            bottom: -6.0 * i,
            height: 24,
            child: Container(
              decoration: BoxDecoration(
                color: Color.lerp(Colors.white, riderBorder, 0.25 * i),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: riderBorder),
              ),
            ),
          ),
        card,
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: RiderColors.accentSoft,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: riderAccentText),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 11.5, color: riderAccentText),
        ),
      ],
    ),
  );
}

/// Icon button that does not need an [Overlay] ancestor (no tooltip), since
/// banners are drawn above the app's navigator.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(
        width: 40,
        height: 36,
        child: Icon(icon, size: 20, color: sauriMuted),
      ),
    ),
  );
}

/// Draws the hub's banners and incoming-request overlay above every screen.
///
/// Place it in `MaterialApp.builder` so it survives navigation. Normal
/// banners hide after [autoHide]; high-priority banners stay until the rider
/// dismisses them. Several banners collapse into a stack that expands into a
/// list.
class SauriNotificationHost extends StatefulWidget {
  const SauriNotificationHost({
    super.key,
    required this.hub,
    required this.child,
    this.autoHide = const Duration(seconds: 6),
  });
  final SauriNotificationHub hub;
  final Widget child;
  final Duration autoHide;

  @override
  State<SauriNotificationHost> createState() => _SauriNotificationHostState();
}

class _SauriNotificationHostState extends State<SauriNotificationHost> {
  String? _expandedId;
  bool _showAll = false;
  Timer? _hide;
  String? _timedId;

  @override
  void initState() {
    super.initState();
    widget.hub.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant SauriNotificationHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.hub, widget.hub)) {
      oldWidget.hub.removeListener(_changed);
      widget.hub.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.hub.removeListener(_changed);
    _hide?.cancel();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final banners = widget.hub.banners;
    if (banners.length <= 1) _showAll = false;
    _scheduleHide();
    setState(() {});
  }

  void _scheduleHide() {
    final banners = widget.hub.banners;
    final top = banners.isEmpty ? null : banners.first;
    if (top?.id == _timedId) return;
    _hide?.cancel();
    _timedId = top?.id;
    if (top == null ||
        top.priority != SauriNotificationPriority.normal ||
        _expandedId == top.id ||
        _showAll) {
      return;
    }
    _hide = Timer(widget.autoHide, () => widget.hub.dismissBanner(top.id));
  }

  void _toggle(String id) {
    setState(() => _expandedId = _expandedId == id ? null : id);
    if (_expandedId == id) {
      // Reading an expanded banner: keep it on screen.
      _hide?.cancel();
    } else {
      _timedId = null;
      _scheduleHide();
    }
  }

  Widget _banner(SauriNotification n, {int stacked = 0}) => Dismissible(
    key: ValueKey('banner-${n.id}'),
    direction: DismissDirection.horizontal,
    onDismissed: (_) => widget.hub.dismissBanner(n.id),
    child: SauriNotificationBanner(
      notification: n,
      expanded: _expandedId == n.id,
      stacked: stacked,
      onToggleExpanded: () => _toggle(n.id),
      onTap: () => widget.hub.open(n),
      onDismiss: () => widget.hub.dismissBanner(n.id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final hub = widget.hub;
    final banners = hub.banners;
    final incoming = hub.incoming;
    return Stack(
      children: [
        widget.child,
        if (incoming != null)
          Positioned.fill(
            child: SauriNotificationOverlay(
              key: ValueKey('overlay-${incoming.id}'),
              notification: incoming,
              queued: banners.length,
              onView: () => hub.open(incoming),
              onDismiss: hub.dismissIncoming,
            ),
          ),
        if (banners.isNotEmpty && incoming == null)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_showAll)
                            for (final n in banners)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _banner(n),
                              )
                          else
                            _banner(banners.first, stacked: banners.length - 1),
                          if (banners.length > 1)
                            Padding(
                              padding: EdgeInsets.only(top: _showAll ? 0 : 16),
                              child: Center(
                                child: Material(
                                  color: riderInk,
                                  borderRadius: BorderRadius.circular(20),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () {
                                      if (_showAll) {
                                        hub.dismissAllBanners();
                                      } else {
                                        _hide?.cancel();
                                        setState(() => _showAll = true);
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      child: Text(
                                        _showAll
                                            ? 'Clear all'
                                            : '+${banners.length - 1} more',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
