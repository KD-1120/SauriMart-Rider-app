import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../../../shared/rider_feedback.dart';
import '../../../shared/widgets/rider_page_header.dart';
import '../sauri_notification.dart';
import 'sauri_notification_card.dart';
import '../../../l10n/l10n.dart';

/// Full text of one notification, with its destination action.
class SauriNotificationDetails extends StatelessWidget {
  const SauriNotificationDetails({
    super.key,
    required this.notification,
    required this.onAction,
  });
  final SauriNotification notification;

  /// Opens the destination; hidden when null.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final style = n.style;
    final time = n.createdAt;
    final stamp =
        '${sauriNotificationTime(time)} · ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      backgroundColor: riderSurface,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                RiderPageHeader(
                  horizontalInset: 18,
                  title: context.l10n.sauriNotificationDetailsNotification,
                  subtitle: style.label,
                  onBack: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: riderBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SauriNotificationIcon(style: style, size: 52),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  style.label.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    letterSpacing: 0.7,
                                    color: style.accent == riderInk
                                        ? sauriMuted
                                        : style.accent,
                                  ),
                                ),
                                Text(
                                  stamp,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: sauriMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        n.title,
                        style: const TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 22,
                          color: riderInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        n.body,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: RiderColors.inkSoft,
                        ),
                      ),
                      if (n.isExpired()) ...[
                        const SizedBox(height: 14),
                        RiderInlineNotice(
                          message: context.l10n.sauriNotificationDetailsThisRequestHasExpired,
                          isError: false,
                        ),
                      ],
                    ],
                  ),
                ),
                if (onAction != null) ...[
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: riderAccent,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(style.actionLabel),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
