import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../sauri_notification.dart';
import 'sauri_notification_card.dart';

/// Explains why notifications matter before the system prompt appears.
///
/// Shown once after sign-in while permission is undecided. [onAllow] shows
/// the system prompt; [onLater] closes the screen without asking.
class SauriNotificationPermissionOnboarding extends StatelessWidget {
  const SauriNotificationPermissionOnboarding({
    super.key,
    required this.onAllow,
    required this.onLater,
  });
  final Future<void> Function() onAllow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
            children: [
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF1E7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    color: riderAccent,
                    size: 58,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Never miss a delivery',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 28,
                  color: riderInk,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Delivery requests expire quickly. Turn on notifications so you hear about them even when SauriMart Rider is in the background.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.45, color: sauriMuted),
              ),
              const SizedBox(height: 26),
              for (final (kind, text) in const [
                (
                  SauriNotificationKind.deliveryRequest,
                  'New requests with a distinctive ringtone',
                ),
                (
                  SauriNotificationKind.deliveryAssigned,
                  'When you win a delivery match',
                ),
                (
                  SauriNotificationKind.payoutCompleted,
                  'Payouts and money added to your wallet',
                ),
                (
                  SauriNotificationKind.supportReply,
                  'Replies from SauriMart support',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      SauriNotificationIcon(
                        style: sauriNotificationStyles[kind]!,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          text,
                          style: const TextStyle(fontSize: 14, color: riderInk),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: onAllow,
                style: FilledButton.styleFrom(
                  backgroundColor: riderAccent,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Turn on notifications'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onLater,
                style: TextButton.styleFrom(
                  foregroundColor: riderInk,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Not now'),
              ),
              const SizedBox(height: 6),
              const Text(
                'You can change this any time in Settings › Notifications.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: sauriMuted),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Compact card prompting the rider to re-enable notifications.
class SauriNotificationPermissionCard extends StatelessWidget {
  const SauriNotificationPermissionCard({super.key, required this.onEnable});
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF102E50),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.notifications_off_outlined,
          color: riderAccent,
          size: 30,
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Notifications are off. You may miss delivery requests while the app is closed.',
            style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4),
          ),
        ),
        TextButton(
          onPressed: onEnable,
          style: TextButton.styleFrom(foregroundColor: riderAccent),
          child: const Text('Turn on'),
        ),
      ],
    ),
  );
}
