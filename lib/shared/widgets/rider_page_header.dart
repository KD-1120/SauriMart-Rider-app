import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import 'shell_background.dart';

/// The navigation control and decoration shared by rider pages.
class RiderHeaderControls extends StatelessWidget {
  const RiderHeaderControls({
    super.key,
    required this.onBack,
    this.horizontalInset = 20,
    this.close = false,
  });

  final VoidCallback? onBack;
  final double horizontalInset;
  final bool close;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.filledTonal(
        onPressed: onBack,
        tooltip: close ? 'Close' : 'Back',
        icon: Icon(close ? Icons.close : Icons.arrow_back, color: riderInk),
      ),
      Expanded(child: ShellCornerPattern(rightInset: horizontalInset)),
    ],
  );
}

class RiderHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const RiderHeaderBar({super.key, this.onBack, this.close = false});

  final VoidCallback? onBack;
  final bool close;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: RiderHeaderControls(
        onBack: onBack ?? () => Navigator.maybePop(context),
        close: close,
      ),
    ),
  );
}

class RiderPageHeader extends StatelessWidget {
  const RiderPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.horizontalInset = 20,
  });
  final String title, subtitle;
  final VoidCallback onBack;
  final double horizontalInset;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RiderHeaderControls(onBack: onBack, horizontalInset: horizontalInset),
      const SizedBox(height: 8),
      Text(
        title,
        style: const TextStyle(
          fontFamily: 'Boing',
          fontSize: 30,
          color: riderInk,
        ),
      ),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: RiderColors.inkSecondary)),
    ],
  );
}
