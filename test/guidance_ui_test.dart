import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

Widget host(Widget child, {Brightness brightness = Brightness.light}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(platformBrightness: brightness),
    child: Scaffold(body: child),
  ),
);

void main() {
  test('formats distances in steps a rider can act on', () {
    expect(formatGuidanceDistance(42), '40 m');
    expect(formatGuidanceDistance(203), '200 m');
    expect(formatGuidanceDistance(1240), '1.2 km');
    expect(formatGuidanceDistance(12600), '13 km');
    expect(formatGuidanceDuration(const Duration(seconds: 20)), '1 min');
    expect(formatGuidanceDuration(const Duration(minutes: 13)), '13 min');
    expect(formatGuidanceDuration(const Duration(minutes: 65)), '1 h 5 min');
  });

  test('maps maneuvers to arrows', () {
    expect(maneuverIcon('turn', 'left'), Icons.turn_left);
    expect(maneuverIcon('turn', 'slight right'), Icons.turn_slight_right);
    expect(maneuverIcon('turn', 'sharp left'), Icons.turn_sharp_left);
    expect(maneuverIcon('turn', 'uturn'), Icons.u_turn_left);
    expect(maneuverIcon('fork', 'right'), Icons.fork_right);
    expect(maneuverIcon('roundabout', 'left'), Icons.roundabout_left);
    expect(maneuverIcon('arrive', null), Icons.sports_score);
    expect(maneuverIcon('continue', 'straight'), Icons.straight);
    expect(maneuverIcon(null, null), Icons.straight);
  });

  testWidgets('instruction card reads as one announcement', (tester) async {
    await tester.pumpWidget(host(const GuidanceInstructionCard(
      icon: Icons.turn_left, title: '200 m', subtitle: 'Mariani Avenue',
    )));
    expect(find.text('200 m'), findsOneWidget);
    expect(find.text('Mariani Avenue'), findsOneWidget);
    expect(find.bySemanticsLabel('200 m, Mariani Avenue'), findsOneWidget);
  });

  testWidgets('trip bar shows arrival, time and distance and closes', (tester) async {
    var closed = false;
    await tester.pumpWidget(host(GuidanceTripBar(
      remaining: const Duration(minutes: 13),
      distanceMeters: 3600,
      now: DateTime(2026, 12, 2, 15, 48),
      onClose: () => closed = true,
    )));
    expect(find.text('4:01 PM'), findsOneWidget);
    expect(find.text('13 min'), findsOneWidget);
    expect(find.text('3.6 km'), findsOneWidget);
    await tester.tap(find.byTooltip('End navigation'));
    expect(closed, isTrue);
  });

  testWidgets('trip bar shows placeholders before a route exists', (tester) async {
    await tester.pumpWidget(host(GuidanceTripBar(remaining: null, distanceMeters: null, onClose: () {})));
    expect(find.text('—'), findsNWidgets(3));
  });

  testWidgets('speed limit signs follow the unit', (tester) async {
    await tester.pumpWidget(host(const Row(children: [
      GuidanceSpeedLimit(limit: NavigationSpeedLimit(40, 'km/h')),
      GuidanceSpeedLimit(limit: NavigationSpeedLimit(15, 'mph')),
    ])));
    expect(find.bySemanticsLabel('Speed limit 40 km/h'), findsOneWidget);
    expect(find.bySemanticsLabel('Speed limit 15 mph'), findsOneWidget);
  });

  testWidgets('accuracy chip warns on weak GPS and works at night', (tester) async {
    await tester.pumpWidget(host(const Column(children: [
      GuidanceAccuracyChip(accuracyMeters: 7.6, weak: false),
      GuidanceAccuracyChip(accuracyMeters: 7.6, weak: true),
      GuidanceRoadPill(name: 'Infinite Loop'),
    ]), brightness: Brightness.dark));
    expect(find.text('±8 m accuracy'), findsOneWidget);
    expect(find.text('Weak GPS'), findsOneWidget);
    expect(find.bySemanticsLabel('On Infinite Loop'), findsOneWidget);
  });

  testWidgets('paused card offers the maps app', (tester) async {
    var opened = false;
    await tester.pumpWidget(host(GuidanceInstructionCard(
      icon: Icons.pause_circle_outline,
      title: 'Navigation paused',
      subtitle: 'Use your maps app for this trip.',
      action: FilledButton(onPressed: () => opened = true, child: const Text('Open maps app')),
    )));
    await tester.tap(find.text('Open maps app'));
    expect(opened, isTrue);
  });

  test('route parser labels each maneuver with the banner of the step before it', () {
    // OSRM/Ferrostar convention: a step's banner announces the maneuver at
    // the end of that step, i.e. the next step's maneuver.
    final route = parseDeliveryRoute({
      'id': 'r', 'engine': {'name': 'valhalla'}, 'distanceM': 500, 'durationS': 90,
      'legs': [{'steps': [
        {'shape': '_ibE~hbM_ibE?', 'maneuver': {'type': 'depart'}, 'streetName': 'Ring Road',
         'banner': {'text': 'Turn left onto Mariani Avenue'}, 'durationS': 30,
         'speedLimits': [{'from': 0, 'to': 0, 'speed': 50, 'unit': 'km/h'}]},
        {'shape': '_seK~hbM_ibE?', 'maneuver': {'type': 'turn', 'modifier': 'left'}, 'streetName': 'Mariani Avenue',
         'speedLimits': [{'from': 0, 'to': 0, 'speed': 900, 'unit': 'km/h'}], 'durationS': 60},
      ]}],
    });
    final depart = route.maneuvers.first, turn = route.maneuvers.last;
    expect(depart.instruction, 'depart Ring Road');
    expect(depart.speedLimit?.value, 50);
    expect(depart.stepDuration, const Duration(seconds: 30));
    expect(turn.instruction, 'Turn left onto Mariani Avenue');
    expect(turn.type, 'turn');
    expect(turn.modifier, 'left');
    expect(turn.streetName, 'Mariani Avenue');
    expect(turn.speedLimit, isNull);
  });
}
