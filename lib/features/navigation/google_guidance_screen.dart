import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart'
    as google;
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/saurimart_navigation.dart';

import '../../shared/app_theme.dart';
import '../../l10n/l10n.dart';

/// The rider's vehicle from `/rider/me`, used to pick Google's travel mode.
/// Set by the home shell whenever the profile loads.
String? riderVehicleType;

/// Google travel mode for a rider vehicle: motorbikes get two-wheeler routing
/// (lanes and shortcuts cars can't use), bicycles cycling, everything else driving.
google.NavigationTravelMode travelModeFor(String? vehicleType) {
  final v = (vehicleType ?? '').toLowerCase();
  if (v.contains('bicycle') || v.contains('cycle') && !v.contains('motor')) {
    return google.NavigationTravelMode.cycling;
  }
  if (v == 'bike' ||
      v.contains('motor') ||
      v.contains('okada') ||
      v.contains('scooter') ||
      v.contains('two')) {
    return google.NavigationTravelMode.twoWheeler;
  }
  return google.NavigationTravelMode.driving;
}

/// Rider-facing text for a route failure.
String routeStatusMessage(google.NavigationRouteStatus status) =>
    switch (status) {
      google.NavigationRouteStatus.routeNotFound =>
        'Google couldn’t find a route to this stop.',
      google.NavigationRouteStatus.networkError =>
        'No connection. Check your data and try again.',
      google.NavigationRouteStatus.locationUnavailable ||
      google.NavigationRouteStatus.locationUnknown =>
        'Waiting for your location. Make sure GPS is on.',
      google.NavigationRouteStatus.travelModeUnsupported =>
        'This route isn’t available for your vehicle type.',
      google.NavigationRouteStatus.apiKeyNotAuthorized ||
      google.NavigationRouteStatus.quotaExceeded ||
      google.NavigationRouteStatus.quotaCheckFailed =>
        'Google Navigation is unavailable right now.',
      _ => 'Google Navigation couldn’t start a route.',
    };

/// What ended a guidance session.
/// How guidance ended. [switchToGoogle]: SauriMart could not find a route and
/// the rider chose to continue in Google Navigation.
enum GuidanceResult { arrived, closed, switchToGoogle }

/// Google turn-by-turn guidance to one stop, with live time and distance.
///
/// Starts the SDK session (terms, location permission, two-wheeler routing for
/// motorbikes), keeps guiding in the background with the SDK's notification,
/// and pops [GuidanceResult.arrived] when Google reports arrival so the
/// delivery screen can offer the arrival action. Failures fall back to the
/// maps app.
class GoogleGuidanceScreen extends StatefulWidget {
  const GoogleGuidanceScreen({
    super.key,
    required this.destination,
    required this.onOpenMapsApp,
    this.vehicleType,
  });
  final NavigationDestination destination;
  final VoidCallback onOpenMapsApp;
  final String? vehicleType;

  @override
  State<GoogleGuidanceScreen> createState() => _GoogleGuidanceScreenState();
}

class _GoogleGuidanceScreenState extends State<GoogleGuidanceScreen> {
  late final Future<void> _startup = _start();
  bool _initialized = false;
  String? _error;
  double? _remainingMeters, _remainingSeconds;
  StreamSubscription<google.OnArrivalEvent>? _arrival;
  StreamSubscription<google.RemainingTimeOrDistanceChangedEvent>? _remaining;

  Future<void> _start() async {
    try {
      if (!await google.GoogleMapsNavigator.areTermsAccepted()) {
        if (!mounted) return;
        final accepted =
            await google.GoogleMapsNavigator.showTermsAndConditionsDialog(
              'Google Navigation',
              'SauriMart',
            );
        if (!accepted) {
          _error = 'Accept Google’s navigation terms to use in-app navigation.';
          return;
        }
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        _error = 'Allow location access to navigate.';
        return;
      }
      await google.GoogleMapsNavigator.initializeNavigationSession(
        taskRemovedBehavior: google.TaskRemovedBehavior.continueService,
      );
      _initialized = true;
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await google.GoogleMapsNavigator.allowBackgroundLocationUpdates(true);
      }
      if (!mounted) return;
      _arrival = google.GoogleMapsNavigator.setOnArrivalListener(
        (_) => unawaited(_arrived()),
      );
      _remaining =
          google
              .GoogleMapsNavigator.setOnRemainingTimeOrDistanceChangedListener(
            (event) {
              if (mounted) {
                setState(() {
                  _remainingMeters = event.remainingDistance;
                  _remainingSeconds = event.remainingTime;
                });
              }
            },
            remainingTimeThresholdSeconds: 15,
            remainingDistanceThresholdMeters: 30,
          );
      final dest = widget.destination;
      final status = await google.GoogleMapsNavigator.setDestinations(
        google.Destinations(
          waypoints: [
            google.NavigationWaypoint.withLatLngTarget(
              title: dest.label,
              target: google.LatLng(
                latitude: dest.point.latitude,
                longitude: dest.point.longitude,
              ),
            ),
          ],
          displayOptions: google.NavigationDisplayOptions(
            showDestinationMarkers: true,
          ),
          routingOptions: google.RoutingOptions(
            travelMode: travelModeFor(widget.vehicleType ?? riderVehicleType),
          ),
        ),
      );
      if (status != google.NavigationRouteStatus.statusOk) {
        _error = routeStatusMessage(status);
        return;
      }
      if (!mounted) return;
      await google.GoogleMapsNavigator.startGuidance();
    } catch (error) {
      debugPrint('[Navigation] Google guidance failed: $error');
      _error = 'Google Navigation could not start. Check location access and your connection.';
    }
  }

  Future<void> _arrived() async {
    try {
      await google.GoogleMapsNavigator.stopGuidance();
    } catch (_) {}
    if (mounted) Navigator.of(context).pop(GuidanceResult.arrived);
  }

  Future<void> _cleanup() async {
    await _startup;
    await _arrival?.cancel();
    await _remaining?.cancel();
    if (!_initialized) return;
    try {
      if (await google.GoogleMapsNavigator.isGuidanceRunning()) {
        await google.GoogleMapsNavigator.stopGuidance();
      }
      await google.GoogleMapsNavigator.cleanup();
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_cleanup());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: FutureBuilder<void>(
      future: _startup,
      builder: (context, result) {
        if (result.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: riderAccent),
          );
        }
        if (_error != null) return _failure(_error!);
        // The native view draws edge to edge and ignores Flutter insets, so
        // keep it inside the safe area: its turn header clear of the status
        // bar, and the trip bar below it clear of the system navigation bar.
        return Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: google.GoogleMapsNavigationView(
                  initialNavigationUIEnabledPreference:
                      google.NavigationUIEnabledPreference.automatic,
                  // Light map at all hours, matching SauriMart Navigation.
                  initialForceNightMode:
                      google.NavigationForceNightMode.forceDay,
                  onViewCreated: (controller) async {
                    // Google's footer repeats the trip bar's time and distance.
                    try {
                      await controller.setNavigationFooterEnabled(false);
                    } catch (_) {}
                    await controller.followMyLocation(
                      google.CameraPerspective.tilted,
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: _tripBar(),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _tripBar() {
    final meters = _remainingMeters, seconds = _remainingSeconds;
    final eta = seconds == null
        ? null
        : DateTime.now().add(Duration(seconds: seconds.round()));
    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE1E7EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Boing',
                      color: riderInk,
                    ),
                  ),
                  Text(
                    meters == null || seconds == null
                        ? 'Calculating route…'
                        : '${(seconds / 60).ceil()} min · ${meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)} km' : '${meters.round()} m'} · arrive ${TimeOfDay.fromDateTime(eta!).format(context)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: RiderColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(GuidanceResult.closed),
              style: TextButton.styleFrom(
                foregroundColor: RiderColors.danger,
              ),
              child: Text(context.l10n.googleGuidanceEnd),
            ),
          ],
        ),
      ),
    );
  }

  Widget _failure(String message) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.wrong_location_outlined,
            size: 56,
            color: riderAccent,
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: riderInk, height: 1.4),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              widget.onOpenMapsApp();
              Navigator.of(context).pop(GuidanceResult.closed);
            },
            icon: const Icon(Icons.map_outlined),
            label: Text(context.l10n.googleGuidanceOpenInMapsApp),
            style: FilledButton.styleFrom(
              backgroundColor: riderAccent,
              minimumSize: const Size.fromHeight(50),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(GuidanceResult.closed),
            child: Text(context.l10n.commonBack),
          ),
        ],
      ),
    ),
  );
}
