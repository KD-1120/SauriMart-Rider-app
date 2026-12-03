// Replays recorded rides against a grid of guidance thresholds.
//
//   dart run tool/replay_tuning.dart <recording.json | directory>...
//
// Recordings come from pilot builds made with
// --dart-define=NAV_TRACE_RECORDING=true (see delivery_navigation.dart).
// Ranking: fewest backward steps, then fewest reroutes on rides that followed
// the route, then fewest off-route fixes, then lowest p95 advance lag.
// Only use recordings of rides that actually followed the route; on a ride
// with a real detour, a reroute is correct and this ranking would punish it.
import 'dart:io';

import 'package:saurimart_navigation/saurimart_navigation.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/replay_tuning.dart <recording.json | directory>...');
    exitCode = 2;
    return;
  }
  final files = <File>[
    for (final arg in args)
      if (FileSystemEntity.isDirectorySync(arg))
        ...Directory(arg).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))
      else
        File(arg),
  ];
  final recordings = <String, NavigationRecording>{};
  for (final file in files) {
    try {
      recordings[file.path] = readNavigationRecording(file.readAsStringSync());
    } on Object catch (error) {
      stderr.writeln('skip ${file.path}: $error');
    }
  }
  if (recordings.isEmpty) {
    stderr.writeln('no usable recordings');
    exitCode = 1;
    return;
  }
  const defaults = NavigationTuning();
  final grid = defaultTuningGrid();
  final rows = <({NavigationTuning tuning, int reroutes, int arrived, int offRoute, int backward, double median, double p95})>[];
  for (final tuning in grid) {
    var reroutes = 0, arrived = 0, offRoute = 0, backward = 0;
    final lags = <double>[];
    for (final recording in recordings.values) {
      final outcome = await replayRecording(recording, tuning);
      reroutes += outcome.reroutes;
      arrived += outcome.arrived ? 1 : 0;
      offRoute += outcome.offRouteFixes;
      backward += outcome.backwardSteps;
      lags.addAll(outcome.advanceLagMeters);
    }
    lags.sort();
    double pct(double p) => lags.isEmpty ? 0 : lags[((lags.length - 1) * p).round()];
    rows.add((tuning: tuning, reroutes: reroutes, arrived: arrived, offRoute: offRoute, backward: backward, median: pct(0.5), p95: pct(0.95)));
  }
  rows.sort((a, b) {
    for (final c in [a.backward.compareTo(b.backward), a.reroutes.compareTo(b.reroutes), a.offRoute.compareTo(b.offRoute)]) {
      if (c != 0) return c;
    }
    return a.p95.compareTo(b.p95);
  });
  stdout.writeln('${recordings.length} recordings, ${recordings.values.fold(0, (n, r) => n + r.samples.length)} fixes\n');
  stdout.writeln('entry  exit  offRoute  fixes | reroutes  arrived  offRouteFixes  backward  lagMedian  lagP95');
  for (final r in rows) {
    final t = r.tuning;
    final isDefault = t.entryMeters == defaults.entryMeters && t.exitMeters == defaults.exitMeters &&
        t.offRouteMeters == defaults.offRouteMeters && t.offRouteFixes == defaults.offRouteFixes;
    stdout.writeln(
      '${t.entryMeters.toStringAsFixed(0).padLeft(5)}  ${t.exitMeters.toStringAsFixed(0).padLeft(4)}  '
      '${t.offRouteMeters.toStringAsFixed(0).padLeft(8)}  ${'${t.offRouteFixes}'.padLeft(5)} | '
      '${'${r.reroutes}'.padLeft(8)}  ${'${r.arrived}/${recordings.length}'.padLeft(7)}  '
      '${'${r.offRoute}'.padLeft(13)}  ${'${r.backward}'.padLeft(8)}  '
      '${r.median.toStringAsFixed(1).padLeft(9)}  ${r.p95.toStringAsFixed(1).padLeft(6)}'
      '${isDefault ? '   <- current (Ferrostar demo)' : ''}',
    );
  }
}
