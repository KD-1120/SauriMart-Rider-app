import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/notifications/rider_notifications.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

class _NotificationSession extends RiderSession {
  _NotificationSession(this.rows);
  final List<Map<String, dynamic>> rows;
  final List<String> patched = [];
  @override
  Future<dynamic> get(String path) async => {
    'items': rows,
    'total': rows.length,
    'unread': rows.where((r) => r['read'] != true).length,
  };
  @override
  Future<void> patch(String path, Map<String, dynamic> body) async {
    patched.add(path);
  }
}

void main() {
  testWidgets('shows the notification empty state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: RiderNotifications(session: _NotificationSession([]))),
    );
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });
  testWidgets('filters real notifications and marks an item read', (
    tester,
  ) async {
    final session = _NotificationSession([
      {
        'id': '1',
        'title': 'Delivery assigned',
        'body': 'A delivery is ready.',
        'type': 'delivery_assigned',
        'read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': '2',
        'title': 'Withdrawal completed',
        'body': 'Payout sent.',
        'type': 'withdrawal_completed',
        'read': true,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
    ]);
    await tester.pumpWidget(
      MaterialApp(home: RiderNotifications(session: session)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deliveries'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery assigned'), findsOneWidget);
    expect(find.text('Withdrawal completed'), findsNothing);
    await tester.tap(find.text('Delivery assigned'));
    await tester.pumpAndSettle();
    expect(session.patched, contains('/rider/notifications/1/read'));
    expect(find.text('A delivery is ready.'), findsWidgets);
  });
}
