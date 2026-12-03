import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/delivery_flow/customer_chat_screen.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_flow_gateway.dart';
import 'package:saurimart_rider/features/delivery_flow/delivery_job.dart';

class ChatGateway implements DeliveryFlowGateway {
  final ids = <String?>[];
  int attempts = 0;
  int contacts = 0;

  @override
  Future<List<CustomerChatMessage>> messages(DeliveryStop stop) async => [];
  @override
  Future<CustomerChatMessage> sendMessage(
    DeliveryStop stop,
    String text, {
    String? messageId,
  }) async {
    ids.add(messageId);
    if (attempts++ == 0) throw Exception('Connection lost');
    return CustomerChatMessage(
      id: messageId!,
      text: text,
      fromRider: true,
      sentAt: DateTime.now(),
    );
  }

  @override
  Future<void> recordContact(DeliveryStop stop, String channel) async {
    expect(channel, 'chat');
    contacts++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'retries an unconfirmed message with the same id and records contact',
    (tester) async {
      final gateway = ChatGateway();
      const stop = DeliveryStop(
        id: 'd',
        status: 'IN_TRANSIT',
        pickupAddress: 'Shop',
        dropoffAddress: 'Home',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CustomerChatScreen(stop: stop, gateway: gateway),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'I am outside');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(
        find.text('Message not confirmed. Retry to send it safely.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(gateway.ids.length, 2);
      expect(gateway.ids.first, gateway.ids.last);
      expect(gateway.contacts, 1);
    },
  );
}
