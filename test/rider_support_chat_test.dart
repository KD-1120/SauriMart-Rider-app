import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/support/rider_support_chat.dart';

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
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Help',
      );
      gateway.failSend = false;
      await tester.tap(find.byTooltip('Send message'));
      await tester.pump();
      expect(gateway.lastId, first);
    },
  );
}
