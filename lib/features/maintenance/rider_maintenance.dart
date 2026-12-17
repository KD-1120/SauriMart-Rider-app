import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/shell_background.dart';
import '../../l10n/l10n.dart';

class RiderMaintenance extends StatelessWidget {
  const RiderMaintenance({
    super.key,
    this.expectedEnd,
    this.message,
    this.onViewDelivery,
    this.onContactSupport,
    this.onRetry,
  });
  final DateTime? expectedEnd;
  final String? message;
  final VoidCallback? onViewDelivery, onContactSupport, onRetry;

  @override
  Widget build(BuildContext context) {
    final localEnd = expectedEnd?.toLocal();
    final labels = MaterialLocalizations.of(context);
    final expected = localEnd == null
        ? 'We’ll share an update when we can.'
        : 'Expected back ${labels.formatMediumDate(localEnd)} at ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(localEnd))}';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                const ShellCornerPattern(rightInset: 20),
                Center(
                  child: Image.asset(
                    'assets/brand/splash-logo.png',
                    height: 78,
                    fit: BoxFit.contain,
                    semanticLabel: context.l10n.appTitle,
                  ),
                ),
                const SizedBox(height: 20),
                Image.asset(
                  'assets/brand/maintenance-toolbox.webp',
                  height: 190,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 20),
                Text(
                  context.l10n.maintenanceScheduledMaintenance,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Boing',
                    fontSize: 30,
                    color: riderInk,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message?.trim().isNotEmpty == true
                      ? message!
                      : 'We’re making improvements to SauriMart Rider.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: riderInk, fontSize: 16),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.schedule, color: riderInk),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              expected,
                              style: const TextStyle(
                                color: riderInk,
                                fontFamily: 'Boing',
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.maintenanceTimesMayChangeWeLl,
                              style: TextStyle(color: RiderColors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (onViewDelivery != null) ...[
                  Text(
                    context.l10n.maintenanceOnAnActiveDeliveryYou,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: riderInk),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: onViewDelivery,
                      child: Text(context.l10n.maintenanceViewActiveDelivery),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (onContactSupport != null)
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: onContactSupport,
                      child: Text(context.l10n.commonContactSupport),
                    ),
                  ),
                if (onRetry != null) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: onRetry,
                    child: Text(context.l10n.maintenanceCheckAgain),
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
