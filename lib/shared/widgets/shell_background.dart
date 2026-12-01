import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class ShellBackground extends StatelessWidget {
  const ShellBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: riderSurface, child: child);
}
