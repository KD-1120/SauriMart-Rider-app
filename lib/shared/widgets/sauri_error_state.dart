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
    this.icon = Icons.cloud_off_outlined,
  });
  final String heading, description, actionLabel;
  final VoidCallback? onAction, onSignOut;
  final bool loading;
  final bool showCornerPattern;
  final Widget? illustration;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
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
                            color: Color(0xFF526077),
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
}
