import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import 'customer_chat_screen.dart';
import 'delivery_flow_gateway.dart';
import 'delivery_flow_widgets.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

/// How the customer-unavailable flow ended.
enum UnreachableResult { delivered, failed }

/// The customer can't give the code or isn't answering.
///
/// The rider contacts the customer (each call, text or chat is logged as
/// evidence) and waits out the no-show timer. Then they can ask support to
/// complete the delivery from a photo, or report the customer unavailable.
/// The server enforces the same rules; this screen explains them.
class CustomerUnreachableScreen extends StatefulWidget {
  const CustomerUnreachableScreen({
    super.key,
    required this.stop,
    required this.gateway,
    this.pickImage,
    this.launcher,
    this.pollInterval = const Duration(seconds: 10),
  });
  final DeliveryStop stop;
  final DeliveryFlowGateway gateway;
  final Future<XFile?> Function()? pickImage;

  /// Opens tel:/sms: links; injectable for tests.
  final Future<bool> Function(Uri uri)? launcher;
  final Duration pollInterval;

  @override
  State<CustomerUnreachableScreen> createState() => _CustomerUnreachableScreenState();
}

class _CustomerUnreachableScreenState extends State<CustomerUnreachableScreen> {
  WaitStatus? _status;
  CodeOverride _override = const CodeOverride();
  String? _error;
  bool _busy = false;
  Timer? _poll, _tick;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _poll = Timer.periodic(widget.pollInterval, (_) => unawaited(_load()));
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        widget.gateway.waitStatus(widget.stop),
        widget.gateway.overrideStatus(widget.stop),
      ]);
      if (!mounted) return;
      final override = results[1] as CodeOverride;
      setState(() {
        _status = results[0] as WaitStatus;
        _override = override;
      });
      if (override.status == OverrideStatus.approved) {
        Navigator.of(context).pop(UnreachableResult.delivered);
      }
    } catch (_) {
      if (mounted && _status == null) setState(() => _error = 'Could not load the wait status. Pull to retry.');
    }
  }

  Future<void> _contact(String channel) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (channel == 'chat') {
        // The chat screen records the attempt when a message is actually sent.
        if (mounted) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => CustomerChatScreen(stop: widget.stop, gateway: widget.gateway)),
          );
        }
      } else {
        if (widget.stop.customerPhone.isEmpty) throw StateError('no phone');
        final uri = Uri(
          scheme: channel == 'call' ? 'tel' : 'sms',
          path: widget.stop.customerPhone,
          queryParameters: channel == 'sms'
              ? {'body': 'Hi ${widget.stop.customerName}, this is your SauriMart rider. I’m at your drop-off with your order.'}
              : null,
        );
        if (!await (widget.launcher ?? launchUrl)(uri)) throw StateError('launcher');
        await widget.gateway.recordContact(widget.stop, channel);
      }
      await _load();
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _error = e.message == 'no phone' ? 'No phone number for this customer. Try chat.' : 'Could not open the phone app.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = error is DeliveryActionException ? error.message : context.l10n.customerUnreachableCouldNotRecordTheContact);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestOverride() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final XFile? photo;
      try {
        photo = await (widget.pickImage ??
            () => ImagePicker().pickImage(source: ImageSource.camera, imageQuality: LowDataMode.photo.quality, maxWidth: LowDataMode.photo.maxWidth))();
      } catch (_) {
        if (mounted) setState(() => _error = 'Could not open the camera. Check camera access in device settings and try again.');
        return;
      }
      if (photo == null) return;
      final key = await widget.gateway.uploadPhoto(await photo.readAsBytes(), 'image/jpeg');
      final result = await widget.gateway.requestOverride(
        widget.stop,
        reason: 'Customer cannot provide the delivery code',
        note: _note.text,
        photoKey: key,
      );
      if (mounted) setState(() => _override = result);
    } catch (error) {
      if (mounted) setState(() => _error = error is DeliveryActionException ? error.message : context.l10n.customerUnreachableCouldNotSendTheRequest);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fail() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(context.l10n.customerUnreachableWhyCouldnTYouDeliver, style: TextStyle(fontFamily: 'Boing'))),
            ListTile(
              leading: const Icon(Icons.door_front_door_outlined),
              title: Text(context.l10n.customerUnreachableCustomerIsnTAtThe),
              onTap: () => Navigator.pop(context, 'CUSTOMER_NOT_HOME'),
            ),
            ListTile(
              leading: const Icon(Icons.phone_disabled_outlined),
              title: Text(context.l10n.customerUnreachableCustomerIsnTAnswering),
              onTap: () => Navigator.pop(context, 'CUSTOMER_UNREACHABLE'),
            ),
          ],
        ),
      ),
    );
    if (code == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.gateway.fail(
        widget.stop,
        code == 'CUSTOMER_NOT_HOME' ? 'Customer not at the drop-off after waiting' : 'Customer unreachable after waiting',
        code,
      );
      if (mounted) Navigator.of(context).pop(UnreachableResult.failed);
    } catch (error) {
      if (mounted) setState(() => _error = error is DeliveryActionException ? error.message : context.l10n.customerUnreachableCouldNotUpdateTheDelivery);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final remaining = status?.remaining() ?? Duration.zero;
    final waiting = status?.waitUntil == null || remaining > Duration.zero;
    final contacted = (status?.contactAttempts ?? 0) > 0;
    final ready = status?.canReportNoShow == true || (!waiting && contacted);
    final pending = _override.status == OverrideStatus.pending;
    return Scaffold(
      backgroundColor: riderSurface,
      appBar: AppBar(backgroundColor: riderSurface, title: Text(context.l10n.customerUnreachableCustomerUnavailable)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: RiderColors.navy, borderRadius: BorderRadius.circular(18)),
              child: Column(
                children: [
                  Text(
                    status?.waitUntil == null
                        ? 'Mark arrival to start the timer'
                        : waiting
                        ? 'Wait for the customer'
                        : 'You’ve waited long enough',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status?.waitUntil == null ? '--:--' : formatClock(remaining),
                    style: const TextStyle(fontFamily: 'Boing', fontSize: 44, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.l10n.customerUnreachableContactAttempts(status?.contactAttempts ?? 0),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.customerUnreachable1TryToReachThe,
              style: TextStyle(fontFamily: 'Boing', fontSize: 16, color: riderInk),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                FlowAction(icon: Icons.call_rounded, label: context.l10n.customerUnreachableCall, highlight: true, onTap: _busy ? null : () => _contact('call')),
                FlowAction(icon: Icons.sms_outlined, label: context.l10n.customerUnreachableText, onTap: _busy ? null : () => _contact('sms')),
                FlowAction(icon: Icons.chat_bubble_outline_rounded, label: context.l10n.customerUnreachableChat, onTap: _busy ? null : () => _contact('chat')),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.customerUnreachable2IfTheyStillCan,
              style: TextStyle(fontFamily: 'Boing', fontSize: 16, color: riderInk),
            ),
            const SizedBox(height: 4),
            Text(
              ready
                  ? 'Ask support to complete the delivery from a photo of the handover, or report the customer unavailable.'
                  : 'These options unlock after the timer ends and you’ve tried to contact the customer.',
              style: const TextStyle(color: flowMuted, height: 1.4),
            ),
            if (_error != null) ...[const SizedBox(height: 10), FlowNotice(_error!)],
            if (_error?.contains('Check camera access') ?? false)
              TextButton(onPressed: Geolocator.openAppSettings, child: const Text('Open app settings')),
            if (pending) ...[
              const SizedBox(height: 10),
              const FlowNotice('Support is reviewing your request. Stay at the drop-off; this updates automatically.', error: false),
            ],
            if (_override.status == OverrideStatus.rejected) ...[
              const SizedBox(height: 10),
              FlowNotice(_override.decisionNote ?? 'Support couldn’t approve the delivery without the code.'),
            ],
            const SizedBox(height: 12),
            if (!pending)
              TextField(
                controller: _note,
                maxLength: 300,
                enabled: ready && !_busy,
                decoration: InputDecoration(
                  labelText: context.l10n.customerUnreachableNoteForSupportOptional,
                  hintText: context.l10n.customerUnreachableEGCustomerIsHere,
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy || !ready || pending ? null : _requestOverride,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(pending ? 'Waiting for support…' : 'Take photo and ask support'),
              style: FilledButton.styleFrom(
                backgroundColor: riderAccent,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy || !ready || pending ? null : _fail,
              style: TextButton.styleFrom(foregroundColor: RiderColors.danger, minimumSize: const Size.fromHeight(46)),
              child: Text(context.l10n.customerUnreachableMarkDeliveryAsFailed),
            ),
          ],
        ),
      ),
    );
  }
}
