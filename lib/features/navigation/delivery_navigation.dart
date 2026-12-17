import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:geolocator/geolocator.dart';
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../notifications/guidance_live_activity.dart';
import '../notifications/sauri_push_service.dart';
import '../settings/rider_navigation_settings.dart';
import 'google_guidance_screen.dart';
import 'navigation_recordings.dart';
import 'navigation_map_provider.dart';
import 'navigation_remote_config.dart';
import 'navigation_telemetry.dart';
import '../../l10n/l10n.dart';

typedef GuidanceStepText = ({
  String title,
  String body,
  String chip,
  String instruction,
  String symbol,
  Duration? remaining,
  bool rerouting,
});

/// Next-turn text for the Android ongoing notification and the iOS Live
/// Activity, or null when there is nothing to guide by (no route yet, lost,
/// or arrived).
GuidanceStepText? guidanceStepText(NavigationSnapshot s, String destination) {
  final p = s.progress;
  switch (s.state) {
    case NavigationState.rerouting:
      return (
        title: 'Rerouting…',
        body: 'Finding a new route to $destination',
        chip: 'Reroute',
        instruction: 'Finding a new route',
        symbol: 'arrow.triangle.2.circlepath',
        remaining: null,
        rerouting: true,
      );
    case NavigationState.guiding when p != null:
      final distance = formatGuidanceDistance(p.distanceToManeuver);
      final where = p.maneuver.stopLabel ?? p.maneuver.streetName;
      return (
        title: '$distance · ${p.maneuver.instruction}',
        body: [?where, '${formatGuidanceDuration(p.remainingDuration)} to $destination'].join(' · '),
        chip: distance,
        instruction: p.maneuver.instruction,
        symbol: maneuverSymbol(p.maneuver.type, p.maneuver.modifier),
        remaining: p.remainingDuration,
        rerouting: false,
      );
    case NavigationState.guiding when s.rerouteFailures > 0:
      return (
        title: 'No new route yet',
        body: 'Keep going, retrying · $destination',
        chip: 'Retrying',
        instruction: 'No new route yet',
        symbol: 'wifi.slash',
        remaining: null,
        rerouting: true,
      );
    default:
      return null;
  }
}

/// Shows [text] as the Android notification or the iOS Live Activity, or
/// clears both when it is null.
Future<void> showGuidanceStep(GuidanceStepText? text, String destination, {DateTime Function() now = DateTime.now}) {
  if (text == null) {
    return Future.wait([
      SauriPushService.instance.clearGuidanceStep(),
      GuidanceLiveActivity.instance.end(),
    ]);
  }
  final remaining = text.remaining;
  return Future.wait([
    SauriPushService.instance.showGuidanceStep(title: text.title, body: text.body, chip: text.chip),
    GuidanceLiveActivity.instance.show(
      destination: destination,
      distance: text.chip,
      instruction: text.instruction,
      detail: text.body,
      symbol: text.symbol,
      arrival: remaining == null ? null : now().add(remaining),
      rerouting: text.rerouting,
    ),
  ]);
}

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

/// Google in-app guidance, reported to delivery-service as a GOOGLE session.
Future<GuidanceResult?> _openGoogle(
  BuildContext context,
  NavigationDestination destination, {
  required String deliveryId,
  required bool pickup,
}) async {
  final telemetry = NavigationTelemetry(deliveryId: deliveryId, engine: 'GOOGLE', pickup: pickup);
  unawaited(telemetry.start());
  GuidanceResult? result;
  try {
    result = await Navigator.push<GuidanceResult>(
      context,
      MaterialPageRoute(
        builder: (_) => GoogleGuidanceScreen(
          destination: destination,
          onOpenMapsApp: () => unawaited(openInMapsApp(destination)),
        ),
      ),
    );
    return result;
  } finally {
    unawaited(telemetry.end(result == GuidanceResult.arrived ? 'ARRIVED' : 'ABANDONED'));
  }
}

/// Opens the rider's chosen navigation to [destination]. Returns
/// [GuidanceResult.arrived] when in-app guidance (Google or SauriMart)
/// reports arrival, [GuidanceResult.closed] when the rider ends it.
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
                  label: context.l10n.deliveryNavigationOpenMapsApp,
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
      if (!const bool.fromEnvironment('GOOGLE_NAVIGATION_ENABLED', defaultValue: true)) {
        notice('Google Navigation is unavailable on this build.');
        return null;
      }
      if (!remote.google) {
        notice('Google Navigation is paused right now.', offerMapsApp: true);
        return null;
      }
      return await _openGoogle(context, destination, deliveryId: deliveryId, pickup: pickup);
    }
    if (!const bool.fromEnvironment('SAURIMART_GUIDANCE_ENABLED', defaultValue: true) || navigationMapProvider == null) {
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
    final telemetry = NavigationTelemetry(deliveryId: deliveryId, engine: 'SAURIMART', pickup: pickup);
    // Offered when SauriMart can't find a route; Google must be on in this
    // build and not paused remotely.
    final googleAvailable = const bool.fromEnvironment('GOOGLE_NAVIGATION_ENABLED', defaultValue: true) && remote.google;
    var openedMapsApp = false;
    String? lastStep;
    void stepNotice(NavigationSnapshot s) {
      telemetry.update(s, accuracyMeters: worker.latestFix?.accuracy);
      final text = guidanceStepText(s, destination.label);
      final key = text == null ? null : '${text.title}|${text.body}';
      if (key == lastStep) return;
      lastStep = key;
      unawaited(showGuidanceStep(text, destination.label));
    }

    GuidanceResult? result;
    try {
    result = await Navigator.push<GuidanceResult>(
      context,
      MaterialPageRoute(
        builder: (screen) => SauriMartNavigationView(
          // Like Google Navigation: guide at once, report arrival, and end
          // as "closed" when the rider closes it.
          startImmediately: true,
          onArrived: () {
            if (screen.mounted) Navigator.of(screen).pop(GuidanceResult.arrived);
          },
          onClose: () => Navigator.of(screen).pop(GuidanceResult.closed),
          onSessionChanged: stepNotice,
          // Riders asked for the light map at all hours.
          night: false,
          nightStyle: navigationNightStyleUrl.isEmpty ? null : navigationNightStyleUrl,
          provider: batchId != null
              ? BatchRoutingProvider(post, batchId: batchId)
              : DeliveryRoutingProvider.assigned(
                  post,
                  deliveryId: deliveryId,
                  pickup: pickup,
                ),
          destination: destination,
          style: navigationStyleUrl,
          mapBuilder: navigationMapBuilder,
          fixes: worker.fixes.map(_fix),
          initialFix: worker.latestFix == null ? null : _fix(worker.latestFix!),
          onOpenMapsApp: () {
            openedMapsApp = true;
            NavigationRemoteConfig.instance.invalidate();
            unawaited(openInMapsApp(destination));
          },
          onUseOtherNavigation: googleAvailable
              ? () => Navigator.of(screen).pop(GuidanceResult.switchToGoogle)
              : null,
        ),
      ),
    );
    } finally {
      unawaited(switch (result) {
        GuidanceResult.arrived => telemetry.end('ARRIVED'),
        GuidanceResult.switchToGoogle => telemetry.end('SWITCHED', switchedTo: 'GOOGLE'),
        _ when openedMapsApp => telemetry.end('SWITCHED', switchedTo: 'EXTERNAL'),
        _ => telemetry.end('ABANDONED'),
      });
      worker.endGuidance();
      unawaited(showGuidanceStep(null, destination.label));
      await recording?.cancel();
      if (recorder != null) {
        try {
          await saveNavRecording(recorder);
        } catch (_) {
          // A recording failure must never affect the rider.
        }
      }
    }
    if (result == GuidanceResult.switchToGoogle && context.mounted) {
      // Same stop; a batch carries on stop by stop, as with Google today.
      return await _openGoogle(context, destination, deliveryId: deliveryId, pickup: pickup);
    }
    return result ?? GuidanceResult.closed;
  } catch (_) {
    notice('Could not open navigation. Please try again.');
  }
  return null;
}

