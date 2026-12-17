import 'dart:async';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import 'delivery_flow_gateway.dart';
import 'delivery_flow_widgets.dart';
import 'delivery_job.dart';
import '../../l10n/l10n.dart';

/// What the code screen ended with.
enum DeliveryCodeResult { delivered, customerCannotGiveCode, unconfirmed }

/// Proof of delivery: the rider types the 4-digit code the customer received.
///
/// Wrong codes show the attempts left; a lockout shows a countdown. A photo of
/// the handover is optional extra evidence; it never replaces the code.
class DeliveryCodeScreen extends StatefulWidget {
  const DeliveryCodeScreen({
    super.key,
    required this.stop,
    required this.gateway,
    this.pickImage,
  });
  final DeliveryStop stop;
  final DeliveryFlowGateway gateway;

  /// Camera capture; injectable for tests.
  final Future<XFile?> Function()? pickImage;

  @override
  State<DeliveryCodeScreen> createState() => _DeliveryCodeScreenState();
}

class _DeliveryCodeScreenState extends State<DeliveryCodeScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  bool _busy = false;
  DateTime? _lockedUntil;
  Timer? _tick;
  XFile? _photo;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      setState(() {});
      if (_controller.text.length == 4 && !_busy && !_locked) unawaited(_submit());
    });
  }

  bool get _locked => _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  @override
  void dispose() {
    _tick?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    setState(() => _error = null);
    try {
      final photo = await (widget.pickImage ??
          () => ImagePicker().pickImage(source: ImageSource.camera, imageQuality: LowDataMode.photo.quality, maxWidth: LowDataMode.photo.maxWidth))();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the camera. Check camera access in device settings and try again.');
    }
  }

  Future<void> _submit() async {
    final code = _controller.text;
    if (code.length != 4) {
      setState(() => _error = 'Enter the 4-digit code from the customer.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? photoKey;
      final photo = _photo;
      if (photo != null) {
        try {
          photoKey = await widget.gateway.uploadPhoto(await photo.readAsBytes(), 'image/jpeg');
        } catch (_) {
          // The photo is optional evidence: complete with the code regardless.
        }
      }
      await widget.gateway.complete(widget.stop, code, photoKey: photoKey);
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.of(context).pop(DeliveryCodeResult.delivered);
    } on DeliveryActionException catch (error) {
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _error = error.message;
        if (error.code == 'PIN_LOCKED') {
          final seconds = (error.details['retry_after_s'] as num?)?.toInt() ?? 300;
          _lockedUntil = DateTime.now().add(Duration(seconds: seconds));
          _tick?.cancel();
          _tick = Timer.periodic(const Duration(seconds: 1), (_) {
            if (!mounted) return;
            setState(() {});
            if (!_locked) {
              _tick?.cancel();
              _error = null;
            }
          });
        }
      });
      HapticFeedback.vibrate();
    } catch (_) {
      _controller.clear();
      if (mounted) Navigator.of(context).pop(DeliveryCodeResult.unconfirmed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _controller.text;
    final locked = _locked;
    return Scaffold(
      backgroundColor: riderSurface,
      appBar: AppBar(
        backgroundColor: riderSurface,
        title: Text(context.l10n.deliveryCodeDeliveryCode),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
          children: [
            Text(
              context.l10n.deliveryCodeAskTheCustomerForTheir,
              style: TextStyle(fontFamily: 'Boing', fontSize: 24, color: riderInk),
            ),
            const SizedBox(height: 6),
            Text(
              context.l10n.deliveryCodeReceivedA4DigitCode(widget.stop.customerName),
              style: const TextStyle(color: flowMuted, height: 1.4),
            ),
            const SizedBox(height: 28),
            GestureDetector(
              onTap: () => _focus.requestFocus(),
              child: Stack(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 4; i++)
                        Container(
                          width: 62,
                          height: 72,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              width: 2,
                              color: _error != null
                                  ? RiderColors.danger
                                  : i == code.length && !locked
                                  ? riderAccent
                                  : riderBorder,
                            ),
                          ),
                          child: Text(
                            i < code.length ? code[i] : '',
                            style: const TextStyle(fontFamily: 'Boing', fontSize: 30, color: riderInk),
                          ),
                        ),
                    ],
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        key: const Key('delivery-code-field'),
                        controller: _controller,
                        focusNode: _focus,
                        autofocus: true,
                        enabled: !locked && !_busy,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: InputDecoration(labelText: context.l10n.deliveryCodeCustomerDeliveryCode),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (locked)
              FlowNotice('Too many wrong codes. Try again in ${formatClock(_lockedUntil!.difference(DateTime.now()))}.')
            else if (_error != null)
              FlowNotice(_error!),
            if (_error?.contains('Check camera access') ?? false)
              TextButton(onPressed: Geolocator.openAppSettings, child: const Text('Open app settings')),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _busy ? null : _takePhoto,
              icon: Icon(_photo == null ? Icons.photo_camera_outlined : Icons.check_circle, color: riderAccent),
              label: Text(_photo == null ? 'Add handover photo (optional)' : 'Photo added'),
              style: OutlinedButton.styleFrom(
                foregroundColor: riderInk,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || locked || code.length != 4 ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: riderAccent,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(_busy ? 'Checking…' : 'Complete delivery'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(DeliveryCodeResult.customerCannotGiveCode),
              style: TextButton.styleFrom(foregroundColor: riderInk, minimumSize: const Size.fromHeight(46)),
              child: Text(context.l10n.deliveryCodeCustomerCanTGiveThe),
            ),
          ],
        ),
      ),
    );
  }
}
