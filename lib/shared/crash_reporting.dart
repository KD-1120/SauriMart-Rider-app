import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../services/rider_services.dart';

/// Firebase Crashlytics for the rider app (project `saurimart-dispatch`).
///
/// Reports uncaught Flutter and platform errors from release and profile
/// builds; debug builds keep collection off so development crashes stay
/// local. Reports carry the rider's account id (an opaque UUID) so support
/// can match a crash to a ticket, never their name, phone or email. Every
/// call is a no-op where Firebase is unavailable (tests, desktop, a build
/// without the native config files).
class CrashReporting {
  CrashReporting._();

  static bool _ready = false;
  static String? _pendingRider;
  static bool _riderKnown = false;

  static bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Installs the error hooks immediately, then starts Firebase without
  /// blocking app start-up.
  static void install() {
    if (!supported) return;
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutter?.call(details);
      if (_ready) FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    final dispatcher = WidgetsBinding.instance.platformDispatcher;
    final previousPlatform = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      if (_ready) FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return previousPlatform?.call(error, stack) ?? true;
    };
    RiderSession.identityListener = setRider;
    unawaited(_start());
  }

  static Future<void> _start() async {
    try {
      await Firebase.initializeApp();
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      _ready = true;
      if (_riderKnown) await crashlytics.setUserIdentifier(_pendingRider ?? '');
      await RiderSession.loadAppBuild();
      final build = RiderSession.appBuild;
      if (build != null) await crashlytics.setCustomKey('app_build', build);
    } catch (error) {
      debugPrint('[CrashReporting] Firebase unavailable: $error');
    }
  }

  /// Ties later reports to the signed-in rider, or clears it on sign-out.
  static void setRider(String? riderId) {
    _pendingRider = riderId;
    _riderKnown = true;
    if (_ready) unawaited(FirebaseCrashlytics.instance.setUserIdentifier(riderId ?? '').catchError((_) {}));
  }

  /// Records a handled error that still deserves attention, such as a
  /// lifecycle action that failed with a server error.
  static void recordNonFatal(Object error, StackTrace? stack, {String? reason}) {
    if (!_ready) return;
    unawaited(FirebaseCrashlytics.instance.recordError(error, stack, reason: reason).catchError((_) {}));
  }

  /// Adds a breadcrumb shown with the next crash report. Keep it free of
  /// personal data: screen names and action names only.
  static void log(String message) {
    if (!_ready) return;
    unawaited(FirebaseCrashlytics.instance.log(message).catchError((_) {}));
  }
}
