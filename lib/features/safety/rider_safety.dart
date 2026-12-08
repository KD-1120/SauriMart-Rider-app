import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

/// What the rider says is happening; matches the service's SOS kinds.
enum SosKind {
  accident('ACCIDENT', 'Accident', Icons.car_crash_outlined),
  threat('THREAT', 'Threat or robbery', Icons.report_outlined),
  medical('MEDICAL', 'Medical', Icons.medical_services_outlined),
  vehicle('VEHICLE', 'Vehicle breakdown', Icons.build_outlined),
  other('OTHER', 'Something else', Icons.help_outline);

  const SosKind(this.wire, this.label, this.icon);
  final String wire, label;
  final IconData icon;
}

typedef SafetyFix = ({double latitude, double longitude, double? accuracy});

/// The national emergency line in both launch markets (Ghana and Nigeria).
const emergencyNumber = '112';

/// The service's placeholder when no safety line is configured for a market.
const _unsetSosPhone = '+233000000000';

abstract class SafetyGateway {
  /// SauriMart's safety line for the rider's market, or null if none is set.
  Future<String?> safetyLine();
  Future<void> sendSos(SafetyFix fix, {SosKind? kind, String? deliveryId});
  Future<void> markSafe();
}

class ServerSafetyGateway implements SafetyGateway {
  ServerSafetyGateway(this.session);
  final RiderSession session;

  @override
  Future<String?> safetyLine() async {
    final body = await session.get('/rider/settings');
    final phone = body is Map ? body['sosPhone']?.toString().trim() : null;
    return phone == null || phone.isEmpty || phone == _unsetSosPhone ? null : phone;
  }

  @override
  Future<void> sendSos(SafetyFix fix, {SosKind? kind, String? deliveryId}) =>
      session.post('/rider/emergency', {
        'latitude': fix.latitude,
        'longitude': fix.longitude,
        'accuracy_m': ?fix.accuracy,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'kind': ?kind?.wire,
        'delivery_id': ?deliveryId,
      });

  @override
  Future<void> markSafe() => session.post('/rider/emergency/safe', const {});
}

/// One person the rider trusts to receive their trip location; kept on the
/// device only.
class TrustedContact {
  const TrustedContact(this.name, this.phone);
  final String name, phone;

  static const _nameKey = 'safety.contact.name', _phoneKey = 'safety.contact.phone';

  static Future<TrustedContact?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_phoneKey);
    if (phone == null || phone.isEmpty) return null;
    return TrustedContact(prefs.getString(_nameKey) ?? '', phone);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, name);
    await prefs.setString(_phoneKey, phone);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_nameKey);
    await prefs.remove(_phoneKey);
  }
}

/// The trip-share text: the rider's own position and time, plus the order
/// reference; never the customer's name or address.
String tripShareMessage(SafetyFix fix, {String? orderRef, DateTime? at}) {
  final time = at ?? DateTime.now();
  final hh = time.hour.toString().padLeft(2, '0'), mm = time.minute.toString().padLeft(2, '0');
  final lat = fix.latitude.toStringAsFixed(6), lng = fix.longitude.toStringAsFixed(6);
  return [
    "I'm out on a SauriMart delivery${orderRef == null ? '' : ' (order $orderRef)'}.",
    'My location at $hh:$mm: https://maps.google.com/?q=$lat,$lng',
  ].join(' ');
}

/// An SMS draft; the body is percent-encoded so spaces do not show as "+".
Uri smsDraft(String phone, String body) =>
    Uri.parse('sms:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}?body=${Uri.encodeComponent(body)}');

Future<SafetyFix?> currentSafetyFix() async {
  final latest = RiderLocationWorker.instance.latestFix;
  if (latest != null && DateTime.now().difference(latest.timestamp) < const Duration(minutes: 2)) {
    return (latitude: latest.latitude, longitude: latest.longitude, accuracy: latest.accuracy);
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
    );
    return (latitude: p.latitude, longitude: p.longitude, accuracy: p.accuracy);
  } catch (_) {
    if (latest == null) return null;
    return (latitude: latest.latitude, longitude: latest.longitude, accuracy: latest.accuracy);
  }
}

/// Opens the safety screen from anywhere (Account, an active delivery).
Future<void> openRiderSafety(BuildContext context, {String? deliveryId, String? orderRef, SafetyGateway? gateway}) =>
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => RiderSafetyScreen(
        gateway: gateway ?? ServerSafetyGateway(RiderSession.instance),
        deliveryId: deliveryId,
        orderRef: orderRef,
      ),
    ));

/// SOS, emergency calls and trip sharing, kept apart from general support:
/// nothing here waits on a support agent.
class RiderSafetyScreen extends StatefulWidget {
  const RiderSafetyScreen({
    super.key,
    required this.gateway,
    this.deliveryId,
    this.orderRef,
    this.locate = currentSafetyFix,
    this.launcher,
  });
  final SafetyGateway gateway;
  final String? deliveryId, orderRef;
  final Future<SafetyFix?> Function() locate;

  /// Opens tel: and sms: links; injectable for tests.
  final Future<bool> Function(Uri uri)? launcher;

  @override
  State<RiderSafetyScreen> createState() => _RiderSafetyScreenState();
}

enum _SosState { idle, sending, sent }

class _RiderSafetyScreenState extends State<RiderSafetyScreen> {
  static const _danger = Color(0xFFC62828);
  SosKind? _kind;
  _SosState _sos = _SosState.idle;
  String? _safetyLine;
  TrustedContact? _contact;
  bool _markedSafe = false;

  @override
  void initState() {
    super.initState();
    widget.gateway.safetyLine().then((v) {
      if (mounted) setState(() => _safetyLine = v);
    }, onError: (_) {});
    TrustedContact.load().then((c) {
      if (mounted) setState(() => _contact = c);
    }, onError: (_) {});
  }

  Future<void> _open(Uri uri) async {
    final ok = await (widget.launcher ?? launchUrl)(uri);
    if (!ok && mounted) {
      showRiderNotice(context, type: RiderNoticeType.error, message: 'Could not open ${uri.scheme == 'tel' ? 'the dialler' : 'messages'}.');
    }
  }

  Future<void> _sendSos() async {
    if (_sos == _SosState.sending) return;
    setState(() => _sos = _SosState.sending);
    final fix = await widget.locate();
    if (!mounted) return;
    if (fix == null) {
      setState(() => _sos = _SosState.idle);
      showRiderNotice(
        context,
        type: RiderNoticeType.error,
        title: context.l10n.safetyLocationUnavailable,
        message: 'SOS needs your location. Call $emergencyNumber${_safetyLine == null ? '' : ' or the SauriMart safety line'} now.',
      );
      return;
    }
    try {
      await widget.gateway.sendSos(fix, kind: _kind, deliveryId: widget.deliveryId);
      if (mounted) {
        setState(() {
          _sos = _SosState.sent;
          _markedSafe = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _sos = _SosState.idle);
      showRiderNotice(
        context,
        type: RiderNoticeType.error,
        title: context.l10n.safetySosNotSent,
        message: '${riderErrorMessage(error, fallback: 'We could not reach SauriMart.')} Call $emergencyNumber now.',
      );
    }
  }

  Future<void> _markSafe() async {
    try {
      await widget.gateway.markSafe();
      if (mounted) setState(() => _markedSafe = true);
    } catch (error) {
      if (mounted) showRiderNotice(context, type: RiderNoticeType.error, message: riderErrorMessage(error));
    }
  }

  Future<void> _shareTrip() async {
    final contact = _contact ?? await _editContact();
    if (contact == null || !mounted) return;
    final fix = await widget.locate();
    if (!mounted) return;
    if (fix == null) {
      showRiderNotice(context, type: RiderNoticeType.error, message: context.l10n.safetyTurnOnLocationToShare);
      return;
    }
    await _open(smsDraft(contact.phone, tripShareMessage(fix, orderRef: widget.orderRef)));
  }

  Future<TrustedContact?> _editContact() async {
    final name = TextEditingController(text: _contact?.name), phone = TextEditingController(text: _contact?.phone);
    final saved = await showDialog<TrustedContact>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.safetyTrustedContact),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.l10n.safetySomeoneWhoCanReceiveYour),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: InputDecoration(labelText: context.l10n.safetyName)),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: context.l10n.safetyPhoneNumber)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.commonCancel)),
          FilledButton(
            onPressed: () {
              final digits = phone.text.replaceAll(RegExp(r'[^0-9]'), '');
              if (digits.length < 7) return;
              Navigator.pop(context, TrustedContact(name.text.trim(), phone.text.trim()));
            },
            child: Text(context.l10n.safetySave),
          ),
        ],
      ),
    );
    if (saved == null) return null;
    await saved.save();
    if (mounted) setState(() => _contact = saved);
    return saved;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          RiderPageHeader(
            title: context.l10n.safetyScreenTitle,
            subtitle: 'Emergency help and trip sharing',
            onBack: () => Navigator.maybePop(context),
          ),
          const SizedBox(height: 22),
          _card(child: _sos == _SosState.sent ? _sentPanel() : _sosPanel()),
          const SizedBox(height: 24),
          _sectionLabel('Call for help'),
          _card(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _action(
                Icons.local_phone_rounded,
                context.l10n.safetyCallEmergency,
                context.l10n.safetyCallEmergencySubtitle(emergencyNumber),
                () => _open(Uri(scheme: 'tel', path: emergencyNumber)),
                color: _danger,
              ),
              if (_safetyLine != null) ...[
                const Divider(height: 1, indent: 72),
                _action(Icons.support_agent_rounded, 'Call SauriMart safety line', _safetyLine!,
                    () => _open(Uri(scheme: 'tel', path: _safetyLine))),
              ],
            ]),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Trip sharing'),
          _card(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _action(
                Icons.share_location_rounded,
                'Share my trip',
                _contact == null
                    ? 'Add a trusted contact to text your location'
                    : 'Text your location to ${_contact!.name.isEmpty ? _contact!.phone : _contact!.name}',
                _shareTrip,
                color: const Color(0xFF145B83),
              ),
              const Divider(height: 1, indent: 72),
              _action(
                Icons.person_rounded,
                _contact == null ? 'Add trusted contact' : 'Change trusted contact',
                'Kept on this phone only',
                _editContact,
              ),
            ]),
          ),
          const SizedBox(height: 18),
          _note(Icons.help_outline_rounded, context.l10n.safetyForALostOrderPayment),
        ],
      ),
    ),
  );

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(18)}) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: riderBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: riderInk),
    ),
  );

  Widget _note(IconData icon, String text) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: riderSurface, borderRadius: BorderRadius.circular(8)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: const Color(0xFF145B83)),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF34465E)))),
    ]),
  );

  Widget _sosPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(children: [
        const Icon(Icons.emergency_rounded, color: _danger, size: 22),
        const SizedBox(width: 8),
        const Expanded(
          child: Text('Emergency SOS', style: TextStyle(fontFamily: 'Boing', fontSize: 19, color: riderInk)),
        ),
      ]),
      const SizedBox(height: 16),
      Text(context.l10n.safetyWhatIsHappening,
          style: const TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final k in SosKind.values) SizedBox(width: width, child: _kindTile(k)),
        ]);
      }),
      const SizedBox(height: 22),
      Center(child: _sosButton()),
      const SizedBox(height: 16),
      _note(Icons.info_outline_rounded, context.l10n.safetySendsYourLocationToThe),
    ],
  );

  Widget _kindTile(SosKind k) {
    final selected = _kind == k;
    return Material(
      color: selected ? const Color(0xFFFDECEA) : riderSurface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _kind = selected ? null : k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? _danger : riderBorder, width: selected ? 1.5 : 1),
          ),
          child: Row(children: [
            Icon(k.icon, size: 20, color: selected ? _danger : riderInk),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                k.label,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _danger : riderInk,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sosButton() => Semantics(
    button: true,
    label: context.l10n.safetyHoldToSendSos,
    onLongPress: _sendSos,
    child: GestureDetector(
      onLongPress: _sendSos,
      child: Container(
        width: 116,
        height: 116,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: _danger),
        child: _sos == _SosState.sending
            ? const CircularProgressIndicator(color: Colors.white)
            : const Text('SOS',
                style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
      ),
    ),
  )._withCaption(context.l10n.safetyHoldForSos);

  Widget _sentPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _markedSafe ? const Color(0xFFE8F6EC) : const Color(0xFFFDECEA),
          ),
          child: Icon(
            _markedSafe ? Icons.verified_user_rounded : Icons.notifications_active_rounded,
            color: _markedSafe ? const Color(0xFF11783D) : _danger,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(context.l10n.safetyAlerted,
              style: const TextStyle(fontFamily: 'Boing', fontSize: 18, color: riderInk)),
        ),
      ]),
      const SizedBox(height: 12),
      Text(
        _markedSafe
            ? 'Thanks. The team has been told you are safe and will close the alert.'
            : 'They have your location and will contact you. If you are in danger, call $emergencyNumber.',
        style: const TextStyle(height: 1.4, color: Color(0xFF34465E)),
      ),
      const SizedBox(height: 16),
      Row(children: [
        if (!_markedSafe) ...[
          Expanded(
            child: FilledButton(
              onPressed: _markSafe,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF11783D),
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(context.l10n.safetyImSafe),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: OutlinedButton(
            onPressed: _sendSos,
            style: OutlinedButton.styleFrom(
              foregroundColor: _danger,
              side: const BorderSide(color: _danger),
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(context.l10n.safetySendAgain),
          ),
        ),
      ]),
    ],
  );

  Widget _action(IconData icon, String title, String subtitle, VoidCallback onTap, {Color color = riderInk}) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .1)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color == _danger ? _danger : riderInk)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF526581))),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A99AB)),
      ]),
    ),
  );
}

extension on Widget {
  /// Puts a small caption under the SOS button.
  Widget _withCaption(String caption) => Column(mainAxisSize: MainAxisSize.min, children: [
    this,
    const SizedBox(height: 6),
    Text(caption, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFC62828))),
  ]);
}
