import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/support/rider_support_chat.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class FakeChat implements SupportChatGateway {
  final messages = <SupportChatMessage>[];
  bool failSend = false;
  String? lastId;
  @override
  Future<List<SupportChatMessage>> history() async => List.of(messages);
  @override
  Future<void> send(String message, String messageId) async {
    lastId = messageId;
    if (failSend) throw StateError('offline');
    messages.add(
      SupportChatMessage(
        id: messageId,
        text: message,
        sentAt: DateTime(2026, 8, 13, 10),
        fromRider: true,
      ),
    );
  }
}

void main() {
  serverFallbackTests();
  testWidgets(
    'empty chat can send a message and show real conversation history',
    (tester) async {
      final gateway = FakeChat();
      await tester.pumpWidget(
        MaterialApp(
          home: RiderSupportChat(gateway: gateway, showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No support chats yet'), findsOneWidget);
      await tester.tap(find.text('New Chat'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Delivery help');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Delivery help'), findsOneWidget);
      expect(gateway.messages, hasLength(1));
    },
  );

  testWidgets(
    'failed sends keep the message and reuse its identifier on retry',
    (tester) async {
      final gateway = FakeChat()..failSend = true;
      await tester.pumpWidget(
        MaterialApp(
          home: RiderSupportChat(gateway: gateway, showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('New Chat'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Help');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pump();
      final first = gateway.lastId;
      expect(find.text('Message not sent'), findsOneWidget);
      // The message stays in the conversation, marked for retry.
      expect(find.text('Help'), findsOneWidget);
      expect(find.text('Not sent · Tap to retry'), findsOneWidget);
      gateway.failSend = false;
      await tester.tap(find.text('Not sent · Tap to retry'));
      await tester.pump();
      expect(gateway.lastId, first);
      expect(find.text('Not sent · Tap to retry'), findsNothing);
    },
  );
}

class _OldServiceSession extends RiderSession {
  final gets = <String>[];
  @override
  Future<dynamic> get(String path) async {
    gets.add(path);
    if (path == '/rider/support/messages') throw RiderApiException('Not found', statusCode: 404);
    return [
      {'id': 'm2', 'text': 'How can we help?', 'sent_at': '2026-12-04T10:01:00Z', 'sender_type': 'ADMIN'},
      {'id': 'm1', 'text': 'Hello', 'sent_at': '2026-12-04T10:00:00Z', 'sender_type': 'RIDER'},
    ];
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async =>
      throw RiderApiException('Not found', statusCode: 404);
}

void serverFallbackTests() {
  test('history falls back to /rider/messages on a service without /rider/support', () async {
    final session = _OldServiceSession();
    final history = await ServerSupportChatGateway(session).history();
    expect(session.gets, ['/rider/support/messages', '/rider/messages?limit=100']);
    expect(history.map((m) => m.text), ['Hello', 'How can we help?']);
    expect(history.first.fromRider, isTrue);
  });

  test('sending there reports that chat is unavailable', () async {
    await expectLater(
      ServerSupportChatGateway(_OldServiceSession()).send('Hi', '00000000-0000-4000-8000-000000000000'),
      throwsA(isA<SupportChatSendUnavailable>()),
    );
  });
}
