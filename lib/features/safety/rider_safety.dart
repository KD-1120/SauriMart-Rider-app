import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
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
    backgroundColor: riderSurface,
    appBar: AppBar(backgroundColor: riderSurface, title: Text(context.l10n.safetyScreenTitle)),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        if (_sos == _SosState.sent) _sentBanner() else ..._sosControls(),
        const SizedBox(height: 24),
        _action(Icons.local_phone_outlined, context.l10n.safetyCallEmergency, context.l10n.safetyCallEmergencySubtitle(emergencyNumber),
            () => _open(Uri(scheme: 'tel', path: emergencyNumber)), color: _danger),
        if (_safetyLine != null)
          _action(Icons.support_agent_outlined, 'Call SauriMart safety line', _safetyLine!,
              () => _open(Uri(scheme: 'tel', path: _safetyLine))),
        _action(Icons.share_location_outlined, 'Share my trip',
            _contact == null ? 'Add a trusted contact to text your location' : 'Text your location to ${_contact!.name.isEmpty ? _contact!.phone : _contact!.name}',
            _shareTrip),
        _action(Icons.person_outline, _contact == null ? 'Add trusted contact' : 'Change trusted contact',
            'Kept on this phone only', _editContact),
        const SizedBox(height: 16),
        Text(
          context.l10n.safetyForALostOrderPayment,
          style: TextStyle(color: Color(0xFF5B6B7A), fontSize: 13),
        ),
      ],
    ),
  );

  List<Widget> _sosControls() => [
    Text(context.l10n.safetyWhatIsHappening, style: TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
    const SizedBox(height: 8),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final k in SosKind.values)
        ChoiceChip(
          avatar: Icon(k.icon, size: 18),
          label: Text(k.label),
          selected: _kind == k,
          onSelected: (on) => setState(() => _kind = on ? k : null),
        ),
    ]),
    const SizedBox(height: 18),
    Semantics(
      button: true,
      label: context.l10n.safetyHoldToSendSos,
      onLongPress: _sendSos,
      child: GestureDetector(
        onLongPress: _sendSos,
        child: Container(
          height: 120,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: _danger, borderRadius: BorderRadius.circular(20)),
          child: _sos == _SosState.sending
              ? const CircularProgressIndicator(color: Colors.white)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('SOS', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 4)),
                  const SizedBox(height: 4),
                  Text(context.l10n.safetyHoldForSos, style: const TextStyle(color: Colors.white)),
                ]),
        ),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      context.l10n.safetySendsYourLocationToThe,
      style: TextStyle(color: Color(0xFF5B6B7A), fontSize: 13),
    ),
  ];

  Widget _sentBanner() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFFFFF3F1), borderRadius: BorderRadius.circular(16), border: Border.all(color: _danger)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.notifications_active_outlined, color: _danger),
        const SizedBox(width: 8),
        Expanded(child: Text(context.l10n.safetyAlerted, style: const TextStyle(fontWeight: FontWeight.w800, color: _danger))),
      ]),
      const SizedBox(height: 6),
      Text(_markedSafe
          ? 'Thanks. The team has been told you are safe and will close the alert.'
          : 'They have your location and will contact you. If you are in danger, call $emergencyNumber.'),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (!_markedSafe)
          FilledButton(onPressed: _markSafe, child: Text(context.l10n.safetyImSafe)),
        TextButton(onPressed: _sendSos, child: Text(context.l10n.safetySendAgain)),
      ]),
    ]),
  );

  Widget _action(IconData icon, String title, String subtitle, VoidCallback onTap, {Color color = riderInk}) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: riderBorder)),
    child: ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
