import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

import 'navigation_map_provider.dart';
import 'navigation_remote_config.dart';
import '../../l10n/l10n.dart';

/// Practice owns its location stream. The only request it can make is a route
/// lookup with coordinates, including when the simulated rider goes off route.
class NavigationPractice extends StatefulWidget {
  const NavigationPractice({super.key});
  @override
  State<NavigationPractice> createState() => _NavigationPracticeState();
}

class _NavigationPracticeState extends State<NavigationPractice>
    implements NavigationRoutingProvider {
  final originField = TextEditingController(),
      destinationField = TextEditingController();
  final fixes = StreamController<NavigationFix>.broadcast();
  final traceField = TextEditingController();
  List<ReplaySample> trace = const [];
  int replayMs = 0, replayIndex = 0;
  final routing = DeliveryRoutingProvider(navigationPost());
  NavigationDestination? destination;
  NavigationFix? first;
  NavigationRoute? road;
  Timer? timer;
  bool previewing = false,
      guiding = false,
      paused = false,
      weak = false,
      disconnected = false;
  double along = 0, multiplier = 1;
  int segment = 0, deviationTicks = 0;
  String? error;
  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {NavigationCourse? course}
  ) async {
    if (disconnected) throw StateError('Simulated network interruption');
    return routing.route(origin, destination);
  }

  NavigationPoint _coordinates(String text) {
    final parts = text.split(',');
    if (parts.length != 2) throw const FormatException();
    return NavigationPoint(
      double.parse(parts.first.trim()),
      double.parse(parts.last.trim()),
    );
  }

  NavigationFix _position(NavigationPoint p, double heading) => (
    point: p,
    accuracy: weak ? 100.0 : 5.0,
    speed: 8.0 * multiplier,
    heading: heading,
    timestamp: DateTime.now(),
  );
  void _begin() {
    try {
      trace = traceField.text.trim().isEmpty
          ? const []
          : readNavigationTrace(traceField.text);
      final origin = trace.isEmpty
              ? _coordinates(originField.text)
              : trace.first.point,
          end = trace.isEmpty
              ? _coordinates(destinationField.text)
              : trace.last.point;
      if (navigationMapProvider == null) {
        setState(() => error = 'Navigation map unavailable on this build.');
        return;
      }
      setState(() {
        error = null;
        first = _position(origin, 0);
        destination = NavigationDestination(
          point: end,
          label: context.l10n.navigationPracticePracticeDestination,
        );
      });
      timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } catch (_) {
      setState(
        () => error = traceField.text.trim().isEmpty
            ? 'Enter both coordinates as latitude, longitude.'
            : 'Check the trace coordinates, accuracy and elapsed times.',
      );
    }
  }

  void _session(NavigationSnapshot s) {
    if (s.route != null && !identical(road, s.route)) {
      road = s.route;
      along = 0;
      segment = 0;
      deviationTicks = 0;
    }
    previewing = s.state == NavigationState.ready;
    guiding = s.state == NavigationState.guiding;
  }

  void _tick() {
    final route = road;
    if (!guiding || paused || route == null) {
      if (previewing && route != null && first != null) {
        fixes.add(_position(first!.point, 0));
      }
      return;
    }
    if (trace.isNotEmpty) {
      replayMs += (1000 * multiplier).round();
      while (replayIndex < trace.length &&
          trace[replayIndex].elapsedMs <= replayMs) {
        final sample = trace[replayIndex++];
        fixes.add((
          point: sample.point,
          accuracy: weak ? 100.0 : sample.accuracy,
          speed: sample.speed,
          heading: sample.heading,
          timestamp: DateTime.now().subtract(
            Duration(
              milliseconds: ((replayMs - sample.elapsedMs) / multiplier)
                  .round(),
            ),
          ),
        ));
      }
      return;
    }
    along = math.min(along + 8 * multiplier, route.geometryOffsets.last);
    final offsets = route.geometryOffsets;
    while (segment + 2 < offsets.length && offsets[segment + 1] <= along) {
      segment++;
    }
    final a = route.geometry[segment], b = route.geometry[segment + 1];
    final length = offsets[segment + 1] - offsets[segment];
    final t = length == 0 ? 1 : (along - offsets[segment]) / length;
    final latitude = a.latitude + (b.latitude - a.latitude) * t;
    final longitude = a.longitude + (b.longitude - a.longitude) * t;
    final heading =
        math.atan2(
          (b.longitude - a.longitude) * math.cos(latitude * math.pi / 180),
          b.latitude - a.latitude,
        ) *
        180 /
        math.pi;
    final offset = deviationTicks > 0 ? 0.0015 : 0.0;
    if (deviationTicks > 0) deviationTicks--;
    fixes.add(
      _position(
        NavigationPoint(latitude, (longitude + offset).clamp(-180, 180)),
        (heading + 360) % 360,
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    unawaited(fixes.close());
    originField.dispose();
    destinationField.dispose();
    traceField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (destination == null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.navigationPracticePracticeNavigation)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: originField,
              decoration: InputDecoration(
                labelText: context.l10n.navigationPracticeStartingCoordinates,
                hintText: context.l10n.navigationPracticeLatitudeLongitude,
              ),
            ),
            TextField(
              controller: destinationField,
              decoration: InputDecoration(
                labelText: context.l10n.navigationPracticeDestinationCoordinates,
                hintText: context.l10n.navigationPracticeLatitudeLongitude,
              ),
            ),
            TextField(
              controller: traceField,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.l10n.navigationPracticeRecordedTraceOptionalJson,
                hintText: 'Array of {ms, lat, lng, accuracyM} samples',
              ),
            ),
            if (error != null) Text(error!),
            FilledButton(
              onPressed: _begin,
              child: Text(context.l10n.navigationPracticePreviewPracticeRoute),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: SauriMartNavigationView(
            provider: this,
            destination: destination!,
            initialFix: first,
            fixes: fixes.stream,
            style: navigationStyleUrl,
            mapBuilder: navigationMapBuilder,
            onSessionChanged: _session,
            night: false,
          ),
        ),
        Material(
          child: SafeArea(
            top: false,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: paused ? 'Resume simulation' : 'Pause simulation',
                  onPressed: () => setState(() => paused = !paused),
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                ),
                TextButton(
                  onPressed: () => setState(
                    () => multiplier = multiplier == 4 ? 1 : multiplier * 2,
                  ),
                  child: Text('${multiplier.toInt()}×'),
                ),
                TextButton(
                  onPressed: () => deviationTicks = 4,
                  child: Text(context.l10n.navigationPracticeDeviate),
                ),
                FilterChip(
                  label: Text(context.l10n.navigationPracticeWeakGps),
                  selected: weak,
                  onSelected: (v) => setState(() => weak = v),
                ),
                FilterChip(
                  label: Text(context.l10n.navigationPracticeNetworkLoss),
                  selected: disconnected,
                  onSelected: (v) => setState(() => disconnected = v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
