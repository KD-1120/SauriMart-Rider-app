import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class ShellBackground extends StatelessWidget {
  const ShellBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: riderSurface, child: child);
}

/// Decorative corner reserved above the shell content, so it scrolls away
/// with the page and never covers interactive controls.
class ShellCornerPattern extends StatelessWidget {
  const ShellCornerPattern({super.key, this.rightInset = 18});
  final double rightInset;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox(
        height: 42,
        child: Align(
          alignment: Alignment.topRight,
          child: Transform.translate(
            offset: Offset(rightInset, -12),
            child: const CustomPaint(
              size: Size(160, 42),
              painter: _ShellCornerPainter(),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ShellCornerPainter extends CustomPainter {
  const _ShellCornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..cubicTo(
        size.width * .88,
        size.height * .28,
        size.width * .36,
        size.height * .85,
        0,
        0,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFF8700), Color(0xFFFF6B00)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
