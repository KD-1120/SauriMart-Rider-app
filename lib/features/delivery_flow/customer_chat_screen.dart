import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import 'delivery_flow_gateway.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

/// One-tap messages for riders on the move.
const quickReplies = [
  'I’m outside',
  'I’m on my way',
  'I’ll be there in 5 minutes',
  'Please share your delivery code',
  'I can’t find your address',
];

class CustomerChatScreen extends StatefulWidget {
  const CustomerChatScreen({
    super.key,
    required this.stop,
    required this.gateway,
  });
  final DeliveryStop stop;
  final DeliveryFlowGateway gateway;

  @override
  State<CustomerChatScreen> createState() => _CustomerChatScreenState();
}

class _CustomerChatScreenState extends State<CustomerChatScreen> {
  final _text = TextEditingController();
  List<CustomerChatMessage> _messages = const [];
  Timer? _timer;
  bool _busy = false, _loading = true;
  String? _error, _pendingId, _pendingText;
  int _loadSequence = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(
      LowDataMode.poll(const Duration(seconds: 15)),
      (_) => unawaited(_load(silent: true)),
    );
  }

  Future<void> _load({bool silent = false}) async {
    final sequence = ++_loadSequence;
    try {
      final messages = await widget.gateway.messages(widget.stop);
      if (mounted && sequence == _loadSequence) {
        setState(() {
          _messages = messages;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && !silent && sequence == _loadSequence) {
        setState(() {
          _loading = false;
          _error = 'Could not load messages. Please try again.';
        });
      }
    }
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (_busy || message.isEmpty) return;
    if (_pendingText != message) {
      _pendingText = message;
      _pendingId = uuidV4();
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.gateway.sendMessage(
        widget.stop,
        message,
        messageId: _pendingId,
      );
      await widget.gateway.recordContact(widget.stop, 'chat');
      if (_text.text.trim() == message) _text.clear();
      _pendingText = null;
      _pendingId = null;
      await _load();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is DeliveryActionException
              ? error.message
              : context.l10n.customerChatMessageNotConfirmedRetryTo,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.customerChatCustomerChat)),
    body: Column(
      children: [
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (_messages.isEmpty)
                        Text(
                          context.l10n.customerChatNoMessagesYetYouCan,
                        ),
                      for (final message in _messages)
                        Align(
                          alignment: message.fromRider
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: message.fromRider
                                  ? const Color(0xFFFFEFE3)
                                  : RiderColors.tintBlueGrey,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              message.text,
                              style: const TextStyle(color: riderInk),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: [
              for (final reply in quickReplies)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(reply),
                    onPressed: _busy
                        ? null
                        : () {
                            _text.text = reply;
                            unawaited(_send());
                          },
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    maxLength: 2000,
                    enabled: !_busy,
                    decoration: InputDecoration(
                      hintText: context.l10n.customerChatTypeAMessage,
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.send, color: riderAccent),
                  tooltip: context.l10n.commonSendMessage,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
