import 'package:material_ui/material_ui.dart';
import '../design/design.dart';

/// The circular icon used alongside account and settings options.
class RiderOptionIcon extends StatelessWidget {
  const RiderOptionIcon(this.icon, {super.key, this.blue = false, this.destructive = false});

  final IconData icon;
  final bool blue;
  final bool destructive;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: destructive
        ? const Color(0xFFFFDCDD)
        : blue ? const Color(0xFFE2EFFB) : RiderColors.surfaceWarm,
    child: Icon(icon, color: destructive
        ? RiderColors.danger4
        : blue ? const Color(0xFF07457E) : const Color(0xFFDA6A08)),
  );
}
