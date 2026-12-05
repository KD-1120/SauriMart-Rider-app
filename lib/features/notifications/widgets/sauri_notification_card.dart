import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../sauri_notification.dart';
import '../../../l10n/l10n.dart';

const sauriMuted = Color(0xFF526581);

/// Rounded tinted tile holding a notification's contextual icon.
class SauriNotificationIcon extends StatelessWidget {
  const SauriNotificationIcon({
    super.key,
    required this.style,
    this.size = 44,
  });
  final SauriNotificationStyle style;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: style.tint,
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(style.icon, color: style.accent, size: size * 0.52),
  );
}

/// One row in the notification center.
class SauriNotificationCard extends StatelessWidget {
  const SauriNotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
    this.now,
  });
  final SauriNotification notification;
  final VoidCallback onTap;

  /// Fixed time for tests; defaults to the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final style = notification.style;
    final expired = notification.isExpired(now);
    final unread = !notification.read;
    return Semantics(
      button: true,
      label:
          '${unread ? 'Unread. ' : ''}${style.label}. ${notification.title}. ${notification.body}',
      excludeSemantics: true,
      child: Material(
        color: unread ? Colors.white : const Color(0xFFFBFCFD),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: unread
                    ? style.accent.withValues(alpha: 0.28)
                    : riderBorder,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SauriNotificationIcon(style: style),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Boing',
                                fontSize: 15,
                                color: unread ? riderInk : const Color(0xFF34465E),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            sauriNotificationTime(notification.createdAt, now),
                            style: const TextStyle(
                              fontSize: 11,
                              color: sauriMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        notification.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: Color(0xFF34465E),
                        ),
                      ),
                      if (expired) ...[
                        const SizedBox(height: 8),
                        _Chip(label: context.l10n.sauriNotificationCardExpired),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: AnimatedOpacity(
                    opacity: unread ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: riderAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFEEF2F6),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, color: sauriMuted),
    ),
  );
}
