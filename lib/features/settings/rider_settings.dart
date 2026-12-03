import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';
import 'rider_licenses.dart';

class NotificationPreferences {
  const NotificationPreferences({
    this.deliveryRequests = true,
    this.deliveryUpdates = true,
    this.earnings = true,
    this.email = true,
    this.sms = false,
  });
  final bool deliveryRequests, deliveryUpdates, earnings, email, sms;

  NotificationPreferences copyWith({
    bool? deliveryRequests,
    bool? deliveryUpdates,
    bool? earnings,
    bool? email,
    bool? sms,
  }) => NotificationPreferences(
    deliveryRequests: deliveryRequests ?? this.deliveryRequests,
    deliveryUpdates: deliveryUpdates ?? this.deliveryUpdates,
    earnings: earnings ?? this.earnings,
    email: email ?? this.email,
    sms: sms ?? this.sms,
  );
}

class RiderSettings extends StatefulWidget {
  const RiderSettings({
    super.key,
    required this.onBack,
    required this.preferences,
    required this.onPreferencesChanged,
    this.onSecurity,
    this.onNavigation,
    this.onHelp,
    this.onPolicies,
    this.onDeleteAccount,
    this.initialNotifications = false,
  });
  final VoidCallback onBack;
  final NotificationPreferences preferences;
  final ValueChanged<NotificationPreferences> onPreferencesChanged;
  final bool initialNotifications;
  final VoidCallback? onSecurity,
      onNavigation,
      onHelp,
      onPolicies,
      onDeleteAccount;

  @override
  State<RiderSettings> createState() => _RiderSettingsState();
}

class _RiderSettingsState extends State<RiderSettings> {
  bool _notifications = false;

  @override
  void initState() {
    super.initState();
    _notifications = widget.initialNotifications;
  }

  void _unavailable(String title) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: const Text(
        'This feature will be available when your account is connected.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RiderPageHeader(
        horizontalInset: 18,
        onBack: () {
          if (_notifications) {
            setState(() => _notifications = false);
          } else {
            widget.onBack();
          }
        },
        title: _notifications ? 'Notifications' : 'Settings',
        subtitle: _notifications
            ? 'Choose which updates you want to receive.'
            : 'Manage your app, account and preferences.',
      ),
      const SizedBox(height: 22),
      if (_notifications) ..._notificationContent() else ..._settingsContent(),
    ],
  );

  List<Widget> _settingsContent() => [
    _SettingsRow(
      icon: Icons.notifications_none_outlined,
      title: 'Notifications',
      subtitle: 'Choose what updates you receive',
      highlighted: true,
      onTap: () => setState(() => _notifications = true),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.shield_outlined,
      title: 'Security & Account',
      subtitle: 'Password and account security',
      onTap: widget.onSecurity ?? () => _unavailable('Security & Account'),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.near_me_outlined,
      title: 'Navigation',
      subtitle: 'Manage navigation and practice mode',
      onTap: widget.onNavigation ?? () => _unavailable('Navigation'),
    ),
    const SizedBox(height: 20),
    const _SectionLabel('Support'),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.headset_mic_outlined,
      title: 'Help Center',
      subtitle: 'Get help, FAQs and support',
      onTap: widget.onHelp ?? () => _unavailable('Help Center'),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.description_outlined,
      title: 'Terms & Policies',
      subtitle: 'Terms, privacy and data use',
      onTap: widget.onPolicies ?? () => _unavailable('Terms & Policies'),
    ),
    const SizedBox(height: 20),
    const _SectionLabel('About'),
    const SizedBox(height: 8),
    const _SettingsRow(
      icon: Icons.info_outline,
      title: 'App Version',
      trailing: '1.0.0 (1)',
    ),
    const SizedBox(height: 8),
    // Required by bundled open-source licences (e.g. Ferrostar's BSD-3
    // notice, registered in main.dart), which must reach shipped builds.
    _SettingsRow(
      icon: Icons.gavel_outlined,
      title: 'Open-source licences',
      subtitle: 'Software and data SauriMart Rider uses',
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RiderLicenses()),
      ),
    ),
    const SizedBox(height: 12),
    _SettingsRow(
      icon: Icons.delete_outline,
      title: 'Delete Account',
      subtitle: 'Permanently close your rider account',
      destructive: true,
      onTap: widget.onDeleteAccount ?? () => _unavailable('Delete Account'),
    ),
  ];

  List<Widget> _notificationContent() => [
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF102E50),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.notifications_active, color: riderAccent, size: 38),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stay in the loop',
                  style: TextStyle(
                    fontFamily: 'Boing',
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Get important updates about deliveries, earnings and your account.',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 18),
    _NotificationRow(
      icon: Icons.inventory_2_outlined,
      title: 'Delivery Requests',
      subtitle: 'Get notified about new delivery requests',
      value: widget.preferences.deliveryRequests,
      onChanged: (v) => widget.onPreferencesChanged(
        widget.preferences.copyWith(deliveryRequests: v),
      ),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.local_shipping_outlined,
      title: 'Delivery Updates',
      subtitle: 'Updates on pickup, delivery and completion',
      value: widget.preferences.deliveryUpdates,
      onChanged: (v) => widget.onPreferencesChanged(
        widget.preferences.copyWith(deliveryUpdates: v),
      ),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.account_balance_wallet_outlined,
      title: 'Earnings & Payouts',
      subtitle: 'Alerts about your earnings and payouts',
      value: widget.preferences.earnings,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(earnings: v)),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.mail_outline,
      title: 'Email Notifications',
      subtitle: 'Verification and payout updates to your verified email',
      value: widget.preferences.email,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(email: v)),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.sms_outlined,
      title: 'SMS Alerts',
      subtitle:
          'Texts when a payout fails or your verification needs action',
      value: widget.preferences.sms,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(sms: v)),
    ),
    const SizedBox(height: 12),
    const Text(
      'Your choices are saved to your account. Delivery and earnings switches control alerts while the app is open; '
      'when it is closed, alerts follow your device’s notification settings. '
      'Sign-in codes are always sent.',
      style: TextStyle(color: Color(0xFF526581), fontSize: 12),
    ),
  ];
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'Boing',
      fontSize: 16,
      color: Color(0xFF526581),
    ),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.highlighted = false,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle, trailing;
  final VoidCallback? onTap;
  final bool highlighted, destructive;
  @override
  Widget build(BuildContext context) {
    final tint = destructive ? const Color(0xFFC82320) : riderInk;
    return Material(
      color: destructive
          ? const Color(0xFFFFF1F1)
          : highlighted
          ? const Color(0xFFFFF0E4)
          : Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: destructive
                      ? const Color(0xFFFFE2DF)
                      : highlighted
                      ? const Color(0xFFFFE2CA)
                      : const Color(0xFFEDF0F3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        color: tint,
                        fontSize: 16,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: Color(0xFF46566D),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: const TextStyle(
                    color: Color(0xFF526581),
                    fontSize: 12,
                  ),
                ),
              if (onTap != null) Icon(Icons.chevron_right, color: tint),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFEDF0F3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: riderInk, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Boing',
                  color: riderInk,
                  fontSize: 15,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF46566D), fontSize: 12),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: const Color(0xFF173A60),
        ),
      ],
    ),
  );
}
