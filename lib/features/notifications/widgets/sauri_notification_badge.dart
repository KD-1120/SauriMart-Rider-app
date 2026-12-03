import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';

/// Unread count over an icon. Hidden at zero; shows "99+" above 99.
class SauriNotificationBadge extends StatelessWidget {
  const SauriNotificationBadge({
    super.key,
    required this.count,
    required this.child,
  });
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (count > 0)
          Positioned(
            right: -5,
            top: -4,
            child: ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minWidth: 18),
                height: 18,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: riderAccent,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The bell button used in app bars, with its unread badge.
class SauriNotificationBell extends StatelessWidget {
  const SauriNotificationBell({
    super.key,
    required this.count,
    required this.onPressed,
    this.color = riderInk,
  });
  final int count;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: count == 0 ? 'Notifications' : 'Notifications, $count unread',
    onPressed: onPressed,
    icon: SauriNotificationBadge(
      count: count,
      child: Icon(
        count == 0
            ? Icons.notifications_none_rounded
            : Icons.notifications_rounded,
        color: color,
      ),
    ),
  );
}
