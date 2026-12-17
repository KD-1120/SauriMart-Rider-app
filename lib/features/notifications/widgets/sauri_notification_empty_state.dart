import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import 'sauri_notification_card.dart';

/// Shown when the rider has no notifications.
class SauriNotificationEmptyState extends StatelessWidget {
  const SauriNotificationEmptyState({
    super.key,
    this.title = 'You’re all caught up',
    this.message =
        'Delivery requests, payouts and messages from support will appear here.',
    this.action,
  });
  final String title, message;

  /// Optional button below the message, such as "Turn on notifications".
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 132,
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: RiderColors.accentSoft,
                  shape: BoxShape.circle,
                ),
              ),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFD9BF)),
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: riderAccent,
                  size: 46,
                ),
              ),
              Positioned(
                right: 14,
                top: 18,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: riderInk,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 16),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Boing',
            fontSize: 21,
            color: riderInk,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.45, color: sauriMuted),
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}
