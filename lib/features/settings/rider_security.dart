import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';

class RiderSecurity extends StatefulWidget {
  const RiderSecurity({
    super.key,
    required this.changePassword,
    required this.onPasswordChanged,
  });
  final Future<void> Function(String current, String replacement)
  changePassword;
  final Future<void> Function() onPasswordChanged;
  @override
  State<RiderSecurity> createState() => _RiderSecurityState();
}

class _RiderSecurityState extends State<RiderSecurity> {
  final _current = TextEditingController(),
      _replacement = TextEditingController(),
      _confirm = TextEditingController();
  bool _editing = false, _busy = false;
  final Set<TextEditingController> _visibleFields = {};
  String? _error;
  @override
  void dispose() {
    _current.dispose();
    _replacement.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty ||
        _replacement.text.length < 8 ||
        _replacement.text != _confirm.text ||
        _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.changePassword(_current.text, _replacement.text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not change your password. Check your current password and connection, then try again.';
          _busy = false;
        });
      }
      return;
    }
    _current.clear();
    _replacement.clear();
    _confirm.clear();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Password changed'),
        content: const Text(
          'For your security, please sign in again with your new password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    await widget.onPasswordChanged();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              RiderPageHeader(
                title: _editing ? 'Change Password' : 'Security & Account',
                subtitle: _editing
                    ? 'Choose a new, strong password for your account.'
                    : 'Manage your password and keep your account secure.',
                onBack: () {
                  if (_editing && !_busy) {
                    setState(() {
                      _editing = false;
                      _error = null;
                    });
                  } else if (!_busy) {
                    Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 22),
              if (!_editing) ...[
                const _SecurityBanner(),
                const SizedBox(height: 18),
              ],
              if (!_editing) ...[
                _SecurityOption(
                  icon: Icons.lock_outline,
                  title: 'Change password',
                  subtitle: 'Update your account password.',
                  iconColor: const Color(0xFFFFECE0),
                  onTap: () => setState(() => _editing = true),
                ),
                const SizedBox(height: 12),
                _SecurityOption(
                  icon: Icons.verified_user_outlined,
                  title: 'Two-factor authentication',
                  subtitle: 'A verification code is used for password sign-in.',
                  iconColor: const Color(0xFFE6F0FC),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Sign-in verification'),
                      content: const Text(
                        'After you enter your password, a verification code is required to sign in. Sign-in verification cannot be changed in the app currently.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const _SecurityBanner(password: true),
                const SizedBox(height: 22),
                _field(
                  _current,
                  'Current password',
                  'Enter your current password',
                ),
                const SizedBox(height: 12),
                _field(_replacement, 'New password', 'Enter a new password'),
                const SizedBox(height: 12),
                _field(
                  _confirm,
                  'Confirm new password',
                  'Re-enter your new password',
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF2E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: riderAccent,
                        size: 34,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Password requirements',
                              style: TextStyle(
                                fontFamily: 'Boing',
                                color: riderInk,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              '✓  At least 8 characters',
                              style: TextStyle(color: riderInk, fontSize: 12),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Changing your password signs you out on all devices.',
                              style: TextStyle(
                                color: Color(0xFF46566D),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFB42318)),
                  ),
                ],
                const SizedBox(height: 28),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed:
                        _busy ||
                            _current.text.isEmpty ||
                            _replacement.text.length < 8 ||
                            _replacement.text != _confirm.text
                        ? null
                        : _save,
                    child: Text(_busy ? 'Saving…' : 'Update Password'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _field(TextEditingController controller, String label, String hint) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Boing',
              color: riderInk,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !_busy,
            obscureText: !_visibleFields.contains(controller),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: hint,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () => setState(() {
                  if (!_visibleFields.remove(controller)) {
                    _visibleFields.add(controller);
                  }
                }),
                tooltip: _visibleFields.contains(controller)
                    ? 'Hide $label'
                    : 'Show $label',
                icon: Icon(
                  _visibleFields.contains(controller)
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        ],
      );
}

class _SecurityBanner extends StatelessWidget {
  const _SecurityBanner({this.password = false});
  final bool password;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: CustomPaint(
      painter: _BannerRibbon(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 14, 22),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Keep your account secure',
                    style: TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 22,
                      height: 1.15,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    password
                        ? 'Use a strong, unique password and don’t share it with anyone.'
                        : 'Use a strong password and keep your account private.',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: Image.asset(
                password
                    ? 'assets/brand/change-password-lock.webp'
                    : 'assets/brand/security-shield.webp',
                height: 120,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BannerRibbon extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF092448),
    );
    final path = Path()
      ..moveTo(size.width * .58, size.height)
      ..cubicTo(
        size.width * .72,
        size.height * .77,
        size.width * .82,
        size.height * 1.05,
        size.width,
        size.height * .50,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = riderAccent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SecurityOption extends StatelessWidget {
  const _SecurityOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final Color iconColor;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: riderBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: iconColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: riderInk, size: 27),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Boing',
                      color: riderInk,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF46566D),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: riderInk),
          ],
        ),
      ),
    ),
  );
}
