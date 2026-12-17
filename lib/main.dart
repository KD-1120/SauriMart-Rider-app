import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:saurimart_navigation/navigation_view.dart' show registerNavigationLicenses;

import 'features/notifications/sauri_notification_alerts.dart';
import 'features/notifications/sauri_notification_hub.dart';
import 'features/notifications/sauri_push_service.dart';
import 'features/notifications/widgets/sauri_notification_banner.dart';
import 'features/notifications/widgets/sauri_notification_details.dart';
import 'features/onboarding/rider_launch.dart';
import 'services/rider_services.dart';
import 'services/server_clock.dart';
import 'shared/app_theme.dart';
import 'shared/crash_reporting.dart';
import 'shared/low_data_mode.dart';
import 'l10n/l10n.dart';
import 'shared/rider_feedback.dart';

/// Root navigator, used to open screens from notifications that arrive
/// outside any particular page.
final riderNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  CrashReporting.install();
  ErrorWidget.builder = (_) => const RiderErrorWidget();
  registerNavigationLicenses();
  // Not awaited: startup must not wait on platform channels.
  unawaited(RiderSession.loadAppBuild());
  unawaited(LowDataMode.load());
  unawaited(ServerClock.restore());
  final hub = SauriNotificationHub.instance;
  if (SauriPushService.supported) hub.alerts = SauriRingtonePlayer();
  hub.attachDetailsOpener((notification) {
    riderNavigatorKey.currentState?.push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            SauriNotificationDetails(notification: notification, onAction: null),
      ),
    );
  });
  SauriPushService.registerBackgroundHandler();
  unawaited(hub.loadPreferences());
  unawaited(SauriPushService.instance.initialize(hub));
  runApp(const RiderApp());
}

class RiderApp extends StatelessWidget {
  const RiderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      localizationsDelegates: riderLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      theme: riderTheme,
      navigatorKey: riderNavigatorKey,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: AppTextScaler(media.textScaler)),
          // In-app banners and the incoming-request overlay sit above every
          // route, so they survive navigation.
          child: SauriNotificationHost(
            hub: SauriNotificationHub.instance,
            child: Stack(
              children: [
                child ?? const SizedBox.shrink(),
                // Android 15+ draws apps edge to edge and ignores a status
                // bar colour, so paint a white bar behind the status icons.
                // Painted above every route, its dark-icon style is the one
                // the system reads for the status bar.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: media.padding.top,
                  child: const IgnorePointer(
                    child: AnnotatedRegion<SystemUiOverlayStyle>(
                      value: SystemUiOverlayStyle(
                        statusBarColor: Colors.white,
                        statusBarIconBrightness: Brightness.dark,
                        statusBarBrightness: Brightness.light,
                      ),
                      child: ColoredBox(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      home: const RiderLaunch(),
    );
  }
}

/// Applies the app's typography adjustment after the device's text scaling.
class AppTextScaler extends TextScaler {
  const AppTextScaler(this.parent);

  final TextScaler parent;

  @override
  double scale(double fontSize) => parent.scale(fontSize) * 0.95;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => parent.textScaleFactor * 0.95;

  @override
  bool operator ==(Object other) =>
      other is AppTextScaler && other.parent == parent;

  @override
  int get hashCode => parent.hashCode;
}
