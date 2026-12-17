import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

/// Delivery state of a message the rider sent from this device.
enum SupportSendState { sent, sending, failed }

class SupportChatMessage {
  const SupportChatMessage({
    required this.id,
    required this.text,
    required this.sentAt,
    required this.fromRider,
    this.state = SupportSendState.sent,
  });
  final String id, text;
  final DateTime sentAt;
  final bool fromRider;
  final SupportSendState state;
}

abstract class SupportChatGateway {
  Future<List<SupportChatMessage>> history();
  Future<void> send(String message, String messageId);
}

class ServerSupportChatGateway implements SupportChatGateway {
  ServerSupportChatGateway(this.session);
  final RiderSession session;
  /// `/rider/support/messages`; an older service without it (404) still
  /// serves the same conversation at `/rider/messages`, read-only.
  @override
  Future<List<SupportChatMessage>> history() async {
    dynamic response;
    try {
      response = await session.get('/rider/support/messages');
    } on RiderApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      response = await session.get('/rider/messages?limit=100');
    }
    if (response is! List) {
      throw const FormatException('Invalid support message response');
    }
    return response.map((value) {
      final row = Map<String, dynamic>.from(value as Map);
      return SupportChatMessage(
        id: row['id'] as String,
        text: row['text'] as String? ?? '',
        sentAt: DateTime.parse(row['sent_at'] as String).toLocal(),
        fromRider: row['sender_type'] == 'RIDER',
      );
    }).toList()..sort((a, b) => a.sentAt.compareTo(b.sentAt));
  }

  @override
  Future<void> send(String message, String messageId) async {
    try {
      await session.post('/rider/support/messages', {
        'message': message,
        'messageId': messageId,
      });
    } on RiderApiException catch (error) {
      if (error.statusCode == 404) throw const SupportChatSendUnavailable();
      rethrow;
    }
  }
}

/// The service can't take chat messages yet (it predates `/rider/support`).
class SupportChatSendUnavailable implements Exception {
  const SupportChatSendUnavailable();
}

String _messageId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class RiderSupportChat extends StatefulWidget {
  const RiderSupportChat({
    super.key,
    required this.gateway,
    this.showOnboarding,
  });
  final SupportChatGateway gateway;
  final bool? showOnboarding;
  @override
  State<RiderSupportChat> createState() => _RiderSupportChatState();
}

class _RiderSupportChatState extends State<RiderSupportChat> {
  bool? _intro;
  bool _inConversation = false,
      _loading = false,
      _loaded = false,
      _sending = false;
  String? _error, _sendId, _sendText;
  List<SupportChatMessage> _messages = [];

  /// Messages sent from this device that history doesn't include yet. The
  /// service keeps the client id, so an entry leaves once history has it.
  final List<SupportChatMessage> _outbox = [];

  List<SupportChatMessage> get _shown {
    final ids = {for (final m in _messages) m.id};
    _outbox.removeWhere((m) => ids.contains(m.id));
    return [..._messages, ..._outbox];
  }
  final _composer = TextEditingController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    bool intro;
    try {
      intro =
          widget.showOnboarding ??
          !(await SharedPreferencesAsync().getBool('support_chat_intro_seen') ??
              false);
    } catch (_) {
      intro = true;
    }
    if (!mounted) return;
    setState(() => _intro = intro);
    if (!intro) await _load();
  }

  Future<void> _begin() async {
    try {
      await SharedPreferencesAsync().setBool('support_chat_intro_seen', true);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _intro = false);
    await _load();
  }

  Future<void> _load({bool quiet = false}) async {
    if (_loading) return;
    _loading = true;
    if (!quiet && mounted) setState(() => _error = null);
    try {
      final result = await widget.gateway.history();
      if (mounted) {
        setState(() {
          _messages = result;
          _error = null;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted && !quiet) {
        setState(() {
          _error =
              'Could not load your support conversation. Please try again.';
          _loaded = true;
        });
      }
    } finally {
      _loading = false;
    }
  }

  void _openConversation() {
    setState(() => _inConversation = true);
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(quiet: true),
    );
    _load(quiet: true);
  }

  void _setOutbox(String id, SupportSendState state) {
    final i = _outbox.indexWhere((m) => m.id == id);
    if (i < 0) return;
    final m = _outbox[i];
    _outbox[i] = SupportChatMessage(id: m.id, text: m.text, sentAt: m.sentAt, fromRider: true, state: state);
  }

  /// Sends again with the same id, so the service stores it at most once.
  Future<void> _retry(SupportChatMessage message) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _setOutbox(message.id, SupportSendState.sending);
    });
    try {
      await widget.gateway.send(message.text, message.id);
      if (!mounted) return;
      setState(() => _setOutbox(message.id, SupportSendState.sent));
      await _load(quiet: true);
    } catch (_) {
      if (mounted) setState(() => _setOutbox(message.id, SupportSendState.failed));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    if (_sendText != text) {
      _sendText = text;
      _sendId = _messageId();
    }
    final id = _sendId!;
    setState(() {
      _sending = true;
      _outbox.removeWhere((m) => m.id == id);
      _outbox.add(SupportChatMessage(
        id: id, text: text, sentAt: DateTime.now(), fromRider: true,
        state: SupportSendState.sending,
      ));
      _composer.clear();
    });
    try {
      await widget.gateway.send(text, id);
      if (!mounted) return;
      setState(() => _setOutbox(id, SupportSendState.sent));
      _sendText = _sendId = null;
      await _load(quiet: true);
    } catch (error) {
      if (mounted) setState(() => _setOutbox(id, SupportSendState.failed));
      if (mounted) {
        showRiderNotice(
          context,
          type: RiderNoticeType.error,
          title: context.l10n.supportChatMessageNotSent,
          message: error is SupportChatSendUnavailable
              ? 'Chat messages aren’t available yet. Please open a support ticket instead.'
              : 'Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _composer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_intro == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_intro!) return _onboarding();
    if (_inConversation) return _conversation();
    return _chatList();
  }

  Widget _onboarding() => Scaffold(
    appBar: const RiderHeaderBar(close: true),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            children: [
              Image.asset(
                'assets/brand/chat-onboarding.webp',
                height: 190,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 14),
              Text(
                context.l10n.supportChatChatWithSupport,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 27,
                  color: riderInk,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.supportChatGetQuickAndReliableHelp,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              _introItem(
                Icons.bolt,
                'Quick responses',
                'Chat with our support team.',
              ),
              _introItem(
                Icons.forum_outlined,
                'Track your conversations',
                'View and continue your support conversation.',
              ),
              _introItem(
                Icons.verified_user_outlined,
                'Help with your deliveries',
                'Get support for earnings, account, vehicle and more.',
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: _begin, child: Text(context.l10n.supportChatStartChat)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.supportChatMaybeLater),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _introItem(IconData icon, String title, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xFFFFF0E5),
          child: Icon(icon, color: riderAccent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: riderInk,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: RiderColors.inkMuted),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _chatList() => Scaffold(
    appBar: const RiderHeaderBar(),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.supportChatSupportChats,
              style: TextStyle(
                fontFamily: 'Boing',
                color: riderInk,
                fontSize: 30,
              ),
            ),
            Text(
              context.l10n.supportChatYourConversationsWithSaurimartSupport,
              style: TextStyle(color: RiderColors.inkMuted),
            ),
            const SizedBox(height: 20),
            if (!_loaded)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null) ...[
              Text(_error!),
              TextButton(onPressed: _load, child: Text(context.l10n.commonRetry)),
            ] else if (_messages.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/brand/chat-empty.webp',
                        height: 150,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.supportChatNoSupportChatsYet,
                        style: TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 21,
                          color: riderInk,
                        ),
                      ),
                      Text(
                        context.l10n.supportChatStartAConversationWhenYou,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView(
                  children: [
                    ListTile(
                      onTap: _openConversation,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFFEEE2),
                        child: Icon(
                          Icons.headset_mic_outlined,
                          color: riderAccent,
                        ),
                      ),
                      title: Text(
                        context.l10n.supportChatSaurimartSupport,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: riderInk,
                        ),
                      ),
                      subtitle: Text(
                        _messages.last.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            if (_loaded && _error == null)
              FilledButton.icon(
                onPressed: _openConversation,
                icon: const Icon(Icons.chat_outlined),
                label: Text(_messages.isEmpty ? 'New Chat' : 'Open Chat'),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _conversation() => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) {
        _timer?.cancel();
        setState(() => _inConversation = false);
        _load(quiet: true);
      }
    },
    child: Scaffold(
      appBar: RiderHeaderBar(
        onBack: () {
          _timer?.cancel();
          setState(() => _inConversation = false);
          _load(quiet: true);
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(children: [
            const CircleAvatar(
              backgroundColor: Color(0xFFFFEEE2),
              child: Icon(Icons.headset_mic_outlined, color: riderAccent),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(
              context.l10n.supportChatSaurimartSupport,
              style: const TextStyle(
                fontFamily: 'Boing',
                color: riderInk,
                fontSize: 18,
              ),
            )),
              ]),
            ),
            Expanded(
              child: _shown.isEmpty
                  ? Center(
                      child: Text(context.l10n.supportChatSendAMessageToStart),
                    )
                  : Builder(builder: (context) {
                    final shown = _shown;
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final message = shown[shown.length - index - 1];
                        final time = MaterialLocalizations.of(context)
                            .formatTimeOfDay(
                              TimeOfDay.fromDateTime(message.sentAt),
                              alwaysUse24HourFormat:
                                  MediaQuery.alwaysUse24HourFormatOf(context),
                            );
                        return Align(
                          alignment: message.fromRider
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            constraints: const BoxConstraints(maxWidth: 300),
                            decoration: BoxDecoration(
                              color: message.fromRider
                                  ? const Color(0xFFFFEBDD)
                                  : const Color(0xFFEBF0F7),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  message.text,
                                  style: const TextStyle(color: riderInk),
                                ),
                                const SizedBox(height: 4),
                                if (message.state == SupportSendState.failed)
                                  InkWell(
                                    onTap: () => _retry(message),
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 2),
                                      child: Text(
                                        context.l10n.supportChatNotSentTapToRetry,
                                        style: TextStyle(fontSize: 11, color: Colors.red, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  )
                                else
                                  Text(
                                    message.state == SupportSendState.sending ? 'Sending…' : time,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: RiderColors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: context.l10n.supportChatTypeAMessage,
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    tooltip: context.l10n.commonSendMessage,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
