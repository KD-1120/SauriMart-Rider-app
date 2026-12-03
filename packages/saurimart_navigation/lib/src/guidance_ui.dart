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

/// The top card: maneuver arrow, distance and street, or a status message.
class GuidanceInstructionCard extends StatelessWidget {
  const GuidanceInstructionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = GuidancePalette.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      label: [title, ?subtitle].join(', '),
      excludeSemantics: action == null,
      child: Material(
        color: palette.card,
        elevation: 6,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 56, color: palette.text),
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
                            color: palette.text,
                            fontSize: 30,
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
                            style: TextStyle(color: palette.muted, fontSize: 20, height: 1.15),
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
