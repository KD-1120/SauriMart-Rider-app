import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import 'shell_background.dart';
import '../../l10n/l10n.dart';

/// Reusable full-page error presentation. Callers own retry and session state.
class SauriErrorState extends StatelessWidget {
  const SauriErrorState({
    super.key,
    required this.heading,
    required this.description,
    required this.actionLabel,
    required this.onAction,
    this.onSignOut,
    this.loading = false,
    this.illustration,
    this.showCornerPattern = false,
    this.timeoutDesign = false,
    this.icon = Icons.cloud_off_outlined,
  });
  final String heading, description, actionLabel;
  final VoidCallback? onAction, onSignOut;
  final bool loading;
  final bool showCornerPattern;
  final bool timeoutDesign;
  final Widget? illustration;
  final IconData icon;

  @override
  Widget build(BuildContext context) => timeoutDesign
      ? _buildTimeout(context)
      : Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 390),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 190,
                          child:
                              illustration ??
                              Icon(
                                icon,
                                size: 126,
                                color: const Color(0xFF9EACBA),
                              ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          heading,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Boing',
                            fontWeight: FontWeight.w700,
                            fontSize: 25,
                            height: 1.16,
                            color: riderInk,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.5,
                            color: RiderColors.inkSlate,
                          ),
                        ),
                        const SizedBox(height: 32),
                        FilledButton.icon(
                          onPressed: loading ? null : onAction,
                          icon: loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  actionLabel == 'Sign in'
                                      ? Icons.login_rounded
                                      : Icons.refresh_rounded,
                                ),
                          label: Text(loading ? 'Please wait…' : actionLabel),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                            backgroundColor: riderAccent,
                            disabledBackgroundColor: riderAccent,
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Boing',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (onSignOut != null) ...[
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            onPressed: loading ? null : onSignOut,
                            icon: const Icon(Icons.logout_rounded),
                            label: Text(context.l10n.sauriErrorStateSignOut),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              foregroundColor: riderInk,
                              side: const BorderSide(color: riderInk),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'Boing',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (showCornerPattern)
            const Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: ShellCornerPattern(rightInset: 0),
            ),
        ],
      ),
    ),
  );

  Widget _buildTimeout(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _TimeoutWavePainter())),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity)),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 390),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Image.asset('assets/brand/request-timeout.png', height: 205, fit: BoxFit.contain, excludeFromSemantics: true),
                        const SizedBox(height: 24),
                        Text(heading, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Boing', fontWeight: FontWeight.w700, fontSize: 30, height: 1.15, color: riderInk)),
                        const SizedBox(height: 12),
                        Text(description, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.5, color: RiderColors.inkSlate)),
                        const SizedBox(height: 38),
                        FilledButton.icon(
                          onPressed: loading ? null : onAction,
                          icon: loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.refresh_rounded),
                          label: Text(loading ? 'Please wait…' : actionLabel),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: riderAccent, disabledBackgroundColor: riderAccent, foregroundColor: Colors.white, disabledForegroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), textStyle: const TextStyle(fontFamily: 'Boing', fontSize: 18, fontWeight: FontWeight.w700)),
                        ),
                        if (onSignOut != null) ...[
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            onPressed: loading ? null : onSignOut,
                            icon: const Icon(Icons.logout_rounded),
                            label: Text(context.l10n.sauriErrorStateSignOut),
                            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), foregroundColor: riderInk, side: const BorderSide(color: riderInk), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), textStyle: const TextStyle(fontFamily: 'Boing', fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _TimeoutWavePainter extends CustomPainter {
  const _TimeoutWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height - 56)
      ..cubicTo(size.width * .24, size.height - 78, size.width * .43, size.height - 4, size.width * .60, size.height - 2)
      ..cubicTo(size.width * .73, size.height - 6, size.width * .88, size.height - 48, size.width, size.height - 61)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFEF2EA));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
