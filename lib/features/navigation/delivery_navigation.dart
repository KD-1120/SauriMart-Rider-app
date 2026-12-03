import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:geolocator/geolocator.dart';
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../settings/rider_navigation_settings.dart';
import 'google_guidance_screen.dart';
import 'navigation_recordings.dart';
import 'navigation_remote_config.dart';

NavigationFix _fix(Position p) => (
  point: NavigationPoint(p.latitude, p.longitude),
  accuracy: p.accuracy,
  speed: p.speed,
  heading: p.heading,
  timestamp: p.timestamp,
);

/// Hands the destination to the platform maps app. Returns false when no app
/// could be opened.
Future<bool> openInMapsApp(NavigationDestination destination) {
  final coords = '${destination.point.latitude},${destination.point.longitude}';
  final uri = defaultTargetPlatform == TargetPlatform.android
      ? Uri.parse('geo:$coords?q=$coords')
      : Uri.https('maps.apple.com', '/', {'daddr': coords, 'dirflg': 'd'});
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Opens the rider's chosen navigation to [destination]. Returns
/// [GuidanceResult.arrived] when in-app Google guidance reports arrival.
Future<GuidanceResult?> openDeliveryNavigation(
  BuildContext context,
  NavigationDestination destination, {
  required String deliveryId,
  required bool pickup,
  /// With SauriMart Navigation, guides through every remaining stop of this
  /// batch. Google and the maps app go to [destination] only.
  String? batchId,
}) async {
  void notice(String message, {bool offerMapsApp = false}) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: offerMapsApp
              ? SnackBarAction(
                  label: 'Open maps app',
                  onPressed: () => unawaited(openInMapsApp(destination)),
                )
              : null,
        ),
      );
    }
  }

  try {
    final choice = await DeviceNavigationPreferenceStore().load();
    if (!context.mounted) return null;
    final android = defaultTargetPlatform == TargetPlatform.android;
    if (!android && defaultTargetPlatform != TargetPlatform.iOS) {
      notice('Delivery navigation requires an Android phone or iPhone.');
      return null;
    }
    if (choice == RiderNavigationApp.mapsApp) {
      if (!await openInMapsApp(destination)) {
        notice('Unable to open a maps app.');
      }
      return null;
    }
    // Remote kill switch: the server can pause either in-app option.
    final remote = await NavigationRemoteConfig.instance.load();
    if (!context.mounted) return null;
    if (choice == RiderNavigationApp.google) {
      if (!const bool.fromEnvironment('GOOGLE_NAVIGATION_ENABLED')) {
        notice('Google Navigation is unavailable on this build.');
        return null;
      }
      if (!remote.google) {
        notice('Google Navigation is paused right now.', offerMapsApp: true);
        return null;
      }
      return await Navigator.push<GuidanceResult>(
        context,
        MaterialPageRoute(
          builder: (_) => GoogleGuidanceScreen(
            destination: destination,
            onOpenMapsApp: () => unawaited(openInMapsApp(destination)),
          ),
        ),
      );
    }
    const style = String.fromEnvironment('NAVIGATION_STYLE_URL');
    if (!const bool.fromEnvironment('SAURIMART_GUIDANCE_ENABLED') ||
        Uri.tryParse(style)?.scheme != 'https') {
      notice('SauriMart Navigation is unavailable on this build.');
      return null;
    }
    if (!remote.saurimart) {
      notice('SauriMart Navigation is paused right now.', offerMapsApp: true);
      return null;
    }
    final worker = RiderLocationWorker.instance;
    if (!worker.active) {
      notice('Go online to use your rider location for guidance.');
      return null;
    }
    // About one fix a second while guiding; back to the on-duty rate after.
    worker.beginGuidance();
    // Pilot builds record the ride and its routes for threshold tuning.
    final recorder = navTraceRecording ? NavigationRecorder() : null;
    final recording = recorder == null
        ? null
        : worker.fixes.listen(
            (p) => recorder.addFix(
              NavigationPoint(p.latitude, p.longitude),
              accuracy: p.accuracy,
              speed: p.speed,
              heading: p.heading,
            ),
            onError: (_) {},
          );
    final NavigationPost post = recorder == null
        ? navigationPost()
        : recordingPost(navigationPost(), recorder);
    try {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SauriMartNavigationView(
          provider: batchId != null
              ? BatchRoutingProvider(post, batchId: batchId)
              : DeliveryRoutingProvider.assigned(
                  post,
                  deliveryId: deliveryId,
                  pickup: pickup,
                ),
          destination: destination,
          style: style,
          fixes: worker.fixes.map(_fix),
          initialFix: worker.latestFix == null ? null : _fix(worker.latestFix!),
          onOpenMapsApp: () {
            NavigationRemoteConfig.instance.invalidate();
            unawaited(openInMapsApp(destination));
          },
        ),
      ),
    );
    } finally {
      worker.endGuidance();
      await recording?.cancel();
      if (recorder != null) {
        try {
          await saveNavRecording(recorder);
        } catch (_) {
          // A recording failure must never affect the rider.
        }
      }
    }
  } catch (_) {
    notice('Could not open navigation. Please try again.');
  }
  return null;
}

