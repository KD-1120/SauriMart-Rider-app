import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/rider_services.dart';
import 'sauri_notification.dart';

/// One page of notification history.
typedef SauriNotificationPage = ({
  List<SauriNotification> items,
  int total,
  int unread,
});

/// Server notification history. Implemented by [ServerNotificationGateway];
/// tests supply a fake.
abstract class SauriNotificationGateway {
  Future<SauriNotificationPage> fetch({required int page, required int limit});
  Future<int> unreadCount();
  Future<void> markRead(String id);
  Future<void> markAllRead();
}

/// delivery-service `rider/notifications` endpoints.
class ServerNotificationGateway implements SauriNotificationGateway {
  ServerNotificationGateway(this.session);
  final RiderSession session;

  @override
  Future<SauriNotificationPage> fetch({
    required int page,
    required int limit,
  }) async {
    final body = await session.get(
      '/rider/notifications?page=$page&limit=$limit',
    );
    if (body is! Map) throw const FormatException('Invalid notification list');
    final rows = body['items'];
    return (
      items: [
        if (rows is List)
          for (final row in rows) ?SauriNotification.fromServer(row),
      ],
      total: (body['total'] as num?)?.toInt() ?? 0,
      unread: (body['unread'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<int> unreadCount() async {
    final body = await session.get('/rider/notifications/unread-count');
    return body is Map ? (body['count'] as num?)?.toInt() ?? 0 : 0;
  }

  @override
  Future<void> markRead(String id) =>
      session.patch('/rider/notifications/${Uri.encodeComponent(id)}/read', {});

  @override
  Future<void> markAllRead() =>
      session.patch('/rider/notifications/read-all', {});
}

/// Notification history, unread count and duplicate prevention.
///
/// The server is the source of truth. Pushes are added immediately so the
/// center and badge react without waiting for a round trip, then reconciled
/// with the next sync.
class SauriNotificationInbox extends ChangeNotifier {
  SauriNotificationInbox({
    this._gateway,
    this.pageSize = 30,
    this.syncDelay = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int pageSize;
  final Duration syncDelay;
  final DateTime Function() _clock;
  SauriNotificationGateway? _gateway;

  final List<SauriNotification> _items = [];
  // Recently handled IDs. Bounded so a long session cannot grow it forever.
  final _seen = <String>{}; // Insertion-ordered (LinkedHashSet).
  static const _seenLimit = 300;

  int _unread = 0;
  int _page = 0;
  int _total = 0;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;
  Timer? _syncTimer;
  Future<void>? _refreshing;

  List<SauriNotification> get items => List.unmodifiable(_items);
  int get unreadCount => _unread;
  bool get loading => _loading;

  /// Whether the first page has been fetched at least once.
  bool get loaded => _loaded;
  Object? get error => _error;
  bool get hasMore => _items.length < _total;
  bool get connected => _gateway != null;

  /// Connects the inbox to a signed-in rider's history.
  void attach(SauriNotificationGateway gateway) {
    if (identical(_gateway, gateway)) return;
    _gateway = gateway;
    unawaited(refresh().catchError((_) {}));
  }

  /// Clears everything on sign-out so the next rider starts empty.
  void reset() {
    _gateway = null;
    _syncTimer?.cancel();
    _items.clear();
    _seen.clear();
    _unread = 0;
    _page = 0;
    _total = 0;
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  bool hasSeen(String key) => _seen.contains(key);

  void _remember(String key) {
    _seen.remove(key);
    _seen.add(key);
    while (_seen.length > _seenLimit) {
      _seen.remove(_seen.first);
    }
  }

  /// Adds a notification that arrived by push. Returns false when it was
  /// already handled, so callers do not alert twice for one event.
  bool ingest(SauriNotification notification) {
    final key = notification.dedupeKey;
    if (_seen.contains(key)) return false;
    _remember(key);
    final existing = _items.indexWhere((item) => item.id == notification.id);
    if (existing >= 0) return false;
    _items.insert(0, notification);
    _total++;
    if (!notification.read) _unread++;
    notifyListeners();
    _scheduleSync();
    return true;
  }

  /// Marks a key as handled without adding it to the list (for example a tap
  /// on a system notification that has already been shown).
  void markHandled(String key) => _remember(key);

  void _scheduleSync() {
    if (_gateway == null) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(syncDelay, () => unawaited(refresh().catchError((_) {})));
  }

  /// Reloads the first page. Concurrent calls share one request.
  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() {
    _refreshing = null;
  });

  Future<void> _refresh() async {
    final gateway = _gateway;
    if (gateway == null) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await gateway.fetch(page: 1, limit: pageSize);
      if (!identical(gateway, _gateway)) return;
      final serverIds = {for (final item in page.items) item.id};
      // A push can arrive before its row is visible to the list query.
      final cutoff = _clock().subtract(const Duration(minutes: 2));
      final pending = _items.where(
        (item) => !serverIds.contains(item.id) && item.createdAt.isAfter(cutoff),
      );
      _items
        ..clear()
        ..addAll(pending)
        ..addAll(page.items);
      for (final item in page.items) {
        _remember(item.id);
      }
      _total = page.total + pending.length;
      _unread = page.unread + pending.where((item) => !item.read).length;
      _page = 1;
      _loaded = true;
    } catch (error) {
      _error = error;
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Appends the next page of history.
  Future<void> loadMore() async {
    final gateway = _gateway;
    if (gateway == null || _loading || !hasMore) return;
    _loading = true;
    notifyListeners();
    try {
      final page = await gateway.fetch(page: _page + 1, limit: pageSize);
      if (!identical(gateway, _gateway)) return;
      final known = {for (final item in _items) item.id};
      _items.addAll(page.items.where((item) => !known.contains(item.id)));
      _total = page.total;
      _page++;
    } catch (error) {
      _error = error;
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Refreshes only the unread count (cheap; used on resume).
  Future<void> syncUnreadCount() async {
    final gateway = _gateway;
    if (gateway == null) return;
    final count = await gateway.unreadCount();
    if (!identical(gateway, _gateway) || count == _unread) return;
    _unread = count;
    notifyListeners();
  }

  Future<void> markRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index >= 0 && !_items[index].read) {
      _items[index] = _items[index].copyWith(read: true);
      if (_unread > 0) _unread--;
      notifyListeners();
    }
    // Locally generated IDs have no server row.
    if (index < 0 && !_looksLikeServerId(id)) return;
    try {
      await _gateway?.markRead(id);
    } catch (_) {
      // The next sync restores the server's state.
    }
  }

  Future<void> markAllRead() async {
    final gateway = _gateway;
    final previous = List.of(_items);
    final previousUnread = _unread;
    for (var i = 0; i < _items.length; i++) {
      if (!_items[i].read) _items[i] = _items[i].copyWith(read: true);
    }
    _unread = 0;
    notifyListeners();
    try {
      await gateway?.markAllRead();
    } catch (error) {
      if (identical(gateway, _gateway)) {
        _items
          ..clear()
          ..addAll(previous);
        _unread = previousUnread;
        notifyListeners();
      }
      rethrow;
    }
  }

  static bool _looksLikeServerId(String id) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(id);

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }
}
