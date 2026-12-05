import 'package:material_ui/material_ui.dart' hide NavigationDestination;

import 'navigation.dart';

/// Colours for the guidance chrome. SauriMart navy and blue, with a night
/// variant chosen from the platform brightness.
class GuidancePalette {
  const GuidancePalette._({
    required this.card,
    required this.text,
    required this.muted,
    required this.control,
    required this.controlIcon,
    required this.accent,
    required this.chip,
    required this.chipText,
  });
  final Color card, text, muted, control, controlIcon, accent, chip, chipText;

  static const day = GuidancePalette._(
    card: Colors.white,
    text: Color(0xFF102641),
    muted: Color(0xFF5B6B80),
    control: Colors.white,
    controlIcon: Color(0xFF102641),
    accent: Color(0xFF116EB2),
    chip: Color(0xE6383F47),
    chipText: Colors.white,
  );
  static const night = GuidancePalette._(
    card: Color(0xFF111821),
    text: Colors.white,
    muted: Color(0xFFB4C0CE),
    control: Color(0xFF1B3B66),
    controlIcon: Colors.white,
    accent: Color(0xFF4FA3E0),
    chip: Color(0xE61B2430),
    chipText: Colors.white,
  );

  static GuidancePalette of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark ? night : day;
}

/// "200 m", "1.2 km", "12 km". Short distances round to steps a rider can act on.
String formatGuidanceDistance(double meters) {
  if (!meters.isFinite || meters < 0) return '';
  if (meters < 100) return '${(meters / 5).round() * 5} m';
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  if (meters < 10000) return '${(meters / 1000).toStringAsFixed(1)} km';
  return '${(meters / 1000).round()} km';
}

/// "1 min", "13 min", "1 h 5 min".
String formatGuidanceDuration(Duration duration) {
  final minutes = (duration.inSeconds / 60).ceil().clamp(1, 100000);
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

/// Icon for an OSRM-style maneuver type and modifier.
IconData maneuverIcon(String? type, String? modifier) {
  final m = modifier?.toLowerCase() ?? '';
  final left = m.contains('left');
  switch (type?.toLowerCase()) {
    case 'arrive':
      return Icons.sports_score;
    case 'depart':
      return Icons.navigation;
    case 'roundabout':
    case 'rotary':
    case 'roundabout turn':
    case 'exit roundabout':
    case 'exit rotary':
      return left ? Icons.roundabout_left : Icons.roundabout_right;
    case 'fork':
      return left ? Icons.fork_left : Icons.fork_right;
    case 'merge':
      return Icons.merge;
    case 'on ramp':
    case 'off ramp':
      return left ? Icons.ramp_left : Icons.ramp_right;
  }
  if (m == 'uturn' || m == 'u-turn') {
    return Icons.u_turn_left;
  }
  if (m.startsWith('sharp')) return left ? Icons.turn_sharp_left : Icons.turn_sharp_right;
  if (m.startsWith('slight')) return left ? Icons.turn_slight_left : Icons.turn_slight_right;
  if (m == 'left') return Icons.turn_left;
  if (m == 'right') return Icons.turn_right;
  return Icons.straight;
}

/// Brand fill for the turn card while guiding, day and night.
const _turnFill = Color(0xFF0F5C99), _turnFillNight = Color(0xFF0B3F6B), _turnBand = Color(0xFF0A4675);

/// The top card: maneuver arrow, distance and street, or a status message.
///
/// While guiding it is [filled] in SauriMart blue with white text, carries
/// the [lanes] at the maneuver, and a "Then" strip for a maneuver that comes
/// soon after.
class GuidanceInstructionCard extends StatelessWidget {
  const GuidanceInstructionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.filled = false,
    this.lanes = const [],
    this.laneModifier,
    this.thenIcon,
    this.thenLabel,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  final bool filled;
  final List<NavigationLane> lanes;

  /// Modifier of the maneuver the lanes lead to, to pick each lane's arrow.
  final String? laneModifier;
  final IconData? thenIcon;
  final String? thenLabel;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    final night = palette == GuidancePalette.night;
    final background = filled ? (night ? _turnFillNight : _turnFill) : palette.card;
    final text = filled ? Colors.white : palette.text;
    final muted = filled ? const Color(0xFFD6E6F5) : palette.muted;
    final hasThen = thenIcon != null;
    return Semantics(
      liveRegion: true,
      container: true,
      label: [title, ?subtitle, if (hasThen) 'then ${thenLabel ?? ''}'.trim()].join(', '),
      excludeSemantics: action == null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: background,
            elevation: 6,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: filled ? 64 : 56, color: text),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: text,
                                    fontSize: filled ? 34 : 30,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                                if (subtitle != null && subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: filled ? text : muted,
                                      fontSize: filled ? 22 : 20,
                                      fontWeight: filled ? FontWeight.w600 : FontWeight.w400,
                                      height: 1.15,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (action != null) ...[const SizedBox(height: 12), action!],
                    ],
                  ),
                ),
                if (lanes.isNotEmpty)
                  Container(
                    color: filled ? _turnBand : palette.muted.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    child: GuidanceLanes(lanes: lanes, modifier: laneModifier, color: text),
                  ),
              ],
            ),
          ),
          if (hasThen)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                decoration: BoxDecoration(
                  color: filled ? _turnBand : palette.card,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Then', style: TextStyle(color: text, fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    Icon(thenIcon, color: text, size: 26),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Arrow for one lane indication (OSRM vocabulary).
IconData laneIcon(String indication) => switch (indication) {
      'left' => Icons.turn_left,
      'right' => Icons.turn_right,
      'slight left' => Icons.turn_slight_left,
      'slight right' => Icons.turn_slight_right,
      'sharp left' => Icons.turn_sharp_left,
      'sharp right' => Icons.turn_sharp_right,
      'uturn' => Icons.u_turn_left,
      _ => Icons.straight,
    };

/// Lanes at the next maneuver, left to right. Lanes the rider can use are
/// bright and show the arrow for the maneuver; the others are dimmed.
class GuidanceLanes extends StatelessWidget {
  const GuidanceLanes({super.key, required this.lanes, this.modifier, required this.color});
  final List<NavigationLane> lanes;
  final String? modifier;
  final Color color;

  /// The arrow a lane shows: the one matching the maneuver on a usable lane,
  /// else the first painted.
  static String arrowFor(NavigationLane lane, String? modifier) {
    final wanted = switch (modifier) {
      null || '' => 'straight',
      'uturn' || 'u-turn' => 'uturn',
      final m => m,
    };
    if (lane.valid && lane.indications.contains(wanted)) return wanted;
    return lane.indications.first;
  }

  @override
  Widget build(BuildContext context) {
    final usable = lanes.where((l) => l.valid).length;
    return Semantics(
      label: 'Use ${usable == 1 ? 'the highlighted lane' : 'the $usable highlighted lanes'}',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < lanes.length; i++) ...[
            if (i > 0)
              Container(width: 1.5, height: 30, color: color.withValues(alpha: 0.35)),
            SizedBox(
              width: 44,
              child: Icon(
                laneIcon(arrowFor(lanes[i], modifier)),
                size: 32,
                color: lanes[i].valid ? color : color.withValues(alpha: 0.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Current speed beside the limit; turns red above the limit, as riders
/// expect from in-car navigation.
class GuidanceSpeedometer extends StatelessWidget {
  const GuidanceSpeedometer({super.key, required this.metersPerSecond, this.limit});
  final double metersPerSecond;
  final NavigationSpeedLimit? limit;

  int get value => (limit?.unit == 'mph' ? metersPerSecond * 2.23694 : metersPerSecond * 3.6).round();

  /// Over the posted limit by more than a small tolerance.
  bool get speeding => limit != null && value > limit!.value + 2;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    final unit = limit?.unit ?? 'km/h';
    return Semantics(
      label: 'Speed $value $unit${speeding ? ', over the limit' : ''}',
      excludeSemantics: true,
      child: Container(
        width: 68,
        height: 68,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: speeding ? const Color(0xFFD32F2F) : palette.card,
          shape: BoxShape.circle,
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$value',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, height: 1, color: speeding ? Colors.white : palette.text)),
            Text(unit, style: TextStyle(fontSize: 10, color: speeding ? Colors.white : palette.muted)),
          ],
        ),
      ),
    );
  }
}

/// "Re-centre" pill, shown after the rider moves the map by hand.
class GuidanceRecenter extends StatelessWidget {
  const GuidanceRecenter({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    return Material(
      color: palette.control,
      elevation: 4,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.navigation, color: palette.accent, size: 24),
              const SizedBox(width: 8),
              Text('Re-centre', style: TextStyle(color: palette.accent, fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Posted limit, drawn as a regulatory sign: a red ring for km/h, a
/// rectangular plate for mph.
class GuidanceSpeedLimit extends StatelessWidget {
  const GuidanceSpeedLimit({super.key, required this.limit});
  final NavigationSpeedLimit limit;

  @override
  Widget build(BuildContext context) {
    final label = 'Speed limit ${limit.value} ${limit.unit}';
    if (limit.unit == 'mph') {
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Container(
          width: 68,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black, width: 3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('SPEED\nLIMIT', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, height: 1.1, color: Colors.black)),
              Text('${limit.value}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.black)),
            ],
          ),
        ),
      );
    }
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        width: 68,
        height: 68,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE01B1B), width: 7),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${limit.value}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black, height: 1)),
            const Text('km/h', style: TextStyle(fontSize: 9, color: Colors.black54)),
          ],
        ),
      ),
    );
  }
}

/// Round map control with a 56 dp target.
class GuidanceControl extends StatelessWidget {
  const GuidanceControl({super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    return Material(
      color: palette.control,
      shape: const CircleBorder(),
      elevation: 4,
      child: IconButton(
        tooltip: tooltip,
        iconSize: 26,
        constraints: const BoxConstraints.tightFor(width: 56, height: 56),
        color: palette.controlIcon,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}

/// Zoom in and out as one pill-shaped control.
class GuidanceZoom extends StatelessWidget {
  const GuidanceZoom({super.key, required this.onZoomIn, required this.onZoomOut});
  final VoidCallback onZoomIn, onZoomOut;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    Widget button(IconData icon, String tooltip, VoidCallback onPressed) => IconButton(
      tooltip: tooltip,
      iconSize: 28,
      color: palette.controlIcon,
      constraints: const BoxConstraints.tightFor(width: 56, height: 56),
      onPressed: onPressed,
      icon: Icon(icon),
    );
    return Material(
      color: palette.control,
      elevation: 4,
      borderRadius: BorderRadius.circular(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.add, 'Zoom in', onZoomIn),
          Container(width: 40, height: 1, color: palette.muted.withValues(alpha: 0.3)),
          button(Icons.remove, 'Zoom out', onZoomOut),
        ],
      ),
    );
  }
}

/// "±8 m accuracy", amber while the signal is too weak to guide.
class GuidanceAccuracyChip extends StatelessWidget {
  const GuidanceAccuracyChip({super.key, required this.accuracyMeters, required this.weak});
  final double? accuracyMeters;
  final bool weak;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    final text = accuracyMeters == null || weak
        ? 'Weak GPS'
        : '±${accuracyMeters!.round()} m accuracy';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: weak ? const Color(0xFFB45309) : palette.chip,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: TextStyle(color: palette.chipText, fontSize: 15)),
    );
  }
}

/// Name of the road the rider is on.
class GuidanceRoadPill extends StatelessWidget {
  const GuidanceRoadPill({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    return Semantics(
      label: 'On $name',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: palette.accent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Arrival time, time left and distance left, with a close button.
class GuidanceTripBar extends StatelessWidget {
  const GuidanceTripBar({
    super.key,
    required this.remaining,
    required this.distanceMeters,
    required this.onClose,
    this.now,
  });
  final Duration? remaining;
  final double? distanceMeters;
  final VoidCallback onClose;

  /// For tests; defaults to the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    final left = remaining;
    final distance = distanceMeters;
    final arrival = left == null
        ? null
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime((now ?? DateTime.now()).add(left)),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          );
    Widget metric(String? value, String label) => Expanded(
      child: Semantics(
        label: value == null ? null : '$label $value',
        excludeSemantics: true,
        child: Text(
          value ?? '—',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: TextStyle(color: palette.text, fontSize: 26, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return Material(
      color: palette.card,
      elevation: 8,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(40),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            metric(arrival, 'Arrival'),
            metric(left == null ? null : formatGuidanceDuration(left), 'Time left'),
            metric(distance == null ? null : formatGuidanceDistance(distance), 'Distance left'),
            Material(
              color: palette.muted.withValues(alpha: 0.15),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'End navigation',
                iconSize: 30,
                color: palette.text,
                constraints: const BoxConstraints.tightFor(width: 60, height: 60),
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
