import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/shell_background.dart';
import 'sauri_notification.dart';
import 'sauri_notification_hub.dart';
import 'sauri_notification_inbox.dart';
import 'widgets/sauri_notification_card.dart';
import 'widgets/sauri_notification_details.dart';
import '../../l10n/l10n.dart';

enum _Category { all, deliveries, payments, account, support }

/// Notification center: the rider's notification history.
///
/// With a [hub], the list is the app-wide inbox, so pushes appear live, the
/// unread badge stays in step, and tapping a notification opens its
/// destination (offer, delivery, wallet, chat, ...). Without one it loads the
/// history on its own and taps open the details page.
class RiderNotifications extends StatefulWidget {
  const RiderNotifications({
    super.key,
    required this.session,
    this.onSettings,
    this.hub,
  });
  final RiderSession session;
  final VoidCallback? onSettings;
  final SauriNotificationHub? hub;
  @override
  State<RiderNotifications> createState() => _RiderNotificationsState();
}

class _RiderNotificationsState extends State<RiderNotifications> {
  SauriNotificationInbox? _own;
  late final SauriNotificationInbox _inbox =
      widget.hub?.inbox ?? (_own = SauriNotificationInbox());
  bool _marking = false;
  _Category _category = _Category.all;

  @override
  void initState() {
    super.initState();
    if (_inbox.connected) {
      unawaited(_inbox.refresh().catchError((_) {}));
    } else {
      _inbox.attach(ServerNotificationGateway(widget.session));
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      await _inbox.refresh();
    } catch (_) {
      // Shown from the inbox's error state.
    }
  }

  Future<void> _loadMore() async {
    try {
      await _inbox.loadMore();
    } catch (_) {}
  }

  Future<void> _markAll() async {
    if (_marking || _inbox.unreadCount == 0) return;
    setState(() => _marking = true);
    try {
      await _inbox.markAllRead();
    } catch (_) {
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.notificationsCouldNotUpdateNotifications,
          message: context.l10n.notificationsPleaseTryAgain,
        );
      }
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  _Category? _categoryFor(String type) {
    if (type.contains('delivery') ||
        type.startsWith('batch_') ||
        type.startsWith('geofence_') ||
        type == 'bid_submitted') {
      return _Category.deliveries;
    }
    if (type.contains('withdrawal') ||
        type.contains('payout') ||
        type.contains('earning') ||
        type.contains('payment') ||
        type.contains('referral') ||
        type.startsWith('weekly_')) {
      return _Category.payments;
    }
    if (type.contains('kyc') ||
        type.contains('account') ||
        type.contains('application') ||
        type.contains('vehicle') ||
        type.contains('security')) {
      return _Category.account;
    }
    if (type.contains('ticket') ||
        type.contains('support') ||
        type.startsWith('chat_')) {
      return _Category.support;
    }
    return null;
  }

  void _open(SauriNotification n) {
    final hub = widget.hub;
    final routable =
        hub != null && n.destination != SauriNotificationDestination.details;
    if (routable) {
      // The destination replaces the center, as a tap on a push would.
      Navigator.of(context).pop();
      unawaited(hub.open(n));
      return;
    }
    unawaited(_inbox.markRead(n.id));
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SauriNotificationDetails(notification: n, onAction: null),
      ),
    );
  }

  String _date(DateTime local) {
    final now = DateTime.now();
    final day = DateTime(local.year, local.month, local.day),
        today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return MaterialLocalizations.of(context).formatMediumDate(local);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _inbox,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final unreadCount = _inbox.unreadCount;
    final items = _inbox.items;
    final visible = items
        .where(
          (item) =>
              _category == _Category.all ||
              _categoryFor(item.type) == _category,
        )
        .toList();
    String? lastDay;
    final rows = <Widget>[];
    for (final item in visible) {
      final day = _date(item.createdAt);
      if (day != lastDay) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 10),
            child: Text(
              day,
              style: const TextStyle(
                fontFamily: 'Boing',
                fontSize: 19,
                color: riderInk,
              ),
            ),
          ),
        );
        lastDay = day;
      }
      rows.add(_notificationCard(item));
      rows.add(const SizedBox(height: 8));
    }
    final error = !_inbox.loading && _inbox.error != null
        ? 'Could not load notifications. Please try again.'
        : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ShellCornerPattern(),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: () => Navigator.pop(context),
                            tooltip: context.l10n.commonBack,
                            icon: const Icon(Icons.arrow_back, color: riderInk),
                          ),
                          const Spacer(),
                          IconButton.filledTonal(
                            onPressed: _marking || unreadCount == 0
                                ? null
                                : _markAll,
                            tooltip: context.l10n.notificationsMarkAllAsRead,
                            icon: const Icon(Icons.done_all),
                          ),
                          if (widget.onSettings != null) ...[
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              onPressed: widget.onSettings,
                              tooltip: context.l10n.notificationsNotificationSettings,
                              icon: const Icon(Icons.settings_outlined),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.notificationsNotifications,
                        style: TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 30,
                          color: riderInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.notificationsStayUpdatedOnYourDeliveries,
                        style: TextStyle(color: RiderColors.inkSecondary),
                      ),
                      const SizedBox(height: 20),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final category in _Category.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    category == _Category.all && unreadCount > 0
                                        ? 'All ($unreadCount)'
                                        : '${category.name[0].toUpperCase()}${category.name.substring(1)}',
                                  ),
                                  selected: _category == category,
                                  onSelected: (_) =>
                                      setState(() => _category = category),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _reload,
                    child: _inbox.loading && !_inbox.loaded
                        ? const Center(child: CircularProgressIndicator())
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              if (error != null) ...[
                                Text(
                                  error,
                                  style: const TextStyle(
                                    color: RiderColors.danger6,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _inbox.loaded ? _loadMore : _reload,
                                  child: Text(context.l10n.commonTryAgain),
                                ),
                              ],
                              if (visible.isEmpty && _inbox.loaded) ...[
                                const SizedBox(height: 40),
                                Image.asset(
                                  'assets/brand/notifications-empty.webp',
                                  height: 190,
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true,
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  context.l10n.notificationsNoNotificationsYet,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Boing',
                                    fontSize: 23,
                                    color: riderInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _category == _Category.all
                                      ? 'Updates about your deliveries and account will appear here.'
                                      : 'No notifications in this category among the items loaded.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                              ...rows,
                              if (_inbox.hasMore)
                                TextButton(
                                  onPressed: _inbox.loading ? null : _loadMore,
                                  child: Text(
                                    _inbox.loading ? 'Loading…' : 'Load more',
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _notificationCard(SauriNotification item) {
    final unread = !item.read;
    final expired = item.isExpired();
    return Material(
      color: unread ? const Color(0xFFF0F6FC) : Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        onTap: () => _open(item),
        leading: SauriNotificationIcon(style: item.style, size: 42),
        title: Text(
          item.title,
          style: const TextStyle(fontFamily: 'Boing', color: riderInk),
        ),
        subtitle: Text(expired ? '${item.body}\nExpired' : item.body),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              MaterialLocalizations.of(
                context,
              ).formatTimeOfDay(TimeOfDay.fromDateTime(item.createdAt)),
              style: const TextStyle(color: RiderColors.inkMuted, fontSize: 11),
            ),
            const SizedBox(height: 4),
            unread
                ? const Icon(Icons.circle, size: 10, color: riderAccent)
                : const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }
}
