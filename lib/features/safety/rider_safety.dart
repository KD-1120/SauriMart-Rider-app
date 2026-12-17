import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../shared/widgets/rider_option_icon.dart';
import '../../l10n/l10n.dart';

/// What the rider says is happening; matches the service's SOS kinds.
enum SosKind {
  accident('ACCIDENT', 'Accident', Icons.car_crash_rounded, Color(0xFFE08A00)),
  threat('THREAT', 'Threat or robbery', Icons.no_accounts_rounded, riderInk),
  medical('MEDICAL', 'Medical', Icons.medical_services_rounded, RiderColors.danger2),
  vehicle('VEHICLE', 'Vehicle breakdown', Icons.build_rounded, Color(0xFFE08A00)),
  other('OTHER', 'Something else', Icons.help_outline_rounded, riderInk);

  const SosKind(this.wire, this.label, this.icon, this.color);
  final String wire, label;
  final IconData icon;
  final Color color;
}

typedef SafetyFix = ({double latitude, double longitude, double? accuracy});

/// The national emergency line in both launch markets (Ghana and Nigeria);
/// offered when the service has no numbers for the rider's country.
const emergencyNumber = '112';

/// A service reachable by phone in an emergency, from `/rider/settings`.
enum EmergencyService {
  police('POLICE', 'Police', Icons.local_police_rounded, RiderColors.blue),
  ambulance('AMBULANCE', 'Ambulance', Icons.emergency_rounded, RiderColors.danger2),
  fire('FIRE', 'Fire service', Icons.local_fire_department_rounded, Color(0xFFE05A00)),
  general('GENERAL', 'Emergency services', Icons.local_phone_rounded, RiderColors.danger2);

  const EmergencyService(this.wire, this.label, this.icon, this.color);
  final String wire, label;
  final IconData icon;
  final Color color;
}

typedef EmergencyContact = ({EmergencyService service, String number});

/// Reads the service's `emergencyNumbers`, skipping anything malformed.
List<EmergencyContact> parseEmergencyContacts(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map)
        if (EmergencyService.values.where((s) => s.wire == item['service']?.toString().toUpperCase()).firstOrNull
            case final service?)
          if (item['number']?.toString().trim() case final number? when RegExp(r'^\+?[0-9]{2,15}$').hasMatch(number))
            (service: service, number: number),
  ];
}

abstract class SafetyGateway {
  /// Police, ambulance and fire numbers for the rider's country; empty when
  /// none are configured.
  Future<List<EmergencyContact>> emergencyNumbers();
  Future<void> sendSos(SafetyFix fix, {SosKind? kind, String? deliveryId});
  Future<void> markSafe();
}

class ServerSafetyGateway implements SafetyGateway {
  ServerSafetyGateway(this.session);
  final RiderSession session;

  @override
  Future<List<EmergencyContact>> emergencyNumbers() async {
    final body = await session.get('/rider/settings');
    return parseEmergencyContacts(body is Map ? body['emergencyNumbers'] : null);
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

/// The last numbers the service sent, kept so the call sheet still shows the
/// country's numbers with no connection.
const _numbersCacheKey = 'safety.emergencyNumbers';

Future<List<EmergencyContact>> _cachedEmergencyNumbers() async {
  final raw = (await SharedPreferences.getInstance()).getString(_numbersCacheKey);
  if (raw == null) return const [];
  try {
    return parseEmergencyContacts(jsonDecode(raw));
  } catch (_) {
    return const [];
  }
}

Future<void> _rememberEmergencyNumbers(List<EmergencyContact> numbers) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_numbersCacheKey, jsonEncode([
    for (final n in numbers) {'service': n.service.wire, 'number': n.number},
  ]));
}

/// Removes the trusted contact earlier versions kept on the phone; trip
/// sharing was retired.
Future<void> _forgetTrustedContact() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('safety.contact.name');
  await prefs.remove('safety.contact.phone');
}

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

/// SOS and emergency calls, kept apart from general support: nothing here
/// waits on a support agent.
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

  /// Opens tel: links; injectable for tests.
  final Future<bool> Function(Uri uri)? launcher;

  @override
  State<RiderSafetyScreen> createState() => _RiderSafetyScreenState();
}

enum _SosState { idle, sending, sent }

class _RiderSafetyScreenState extends State<RiderSafetyScreen> {
  static const _danger = RiderColors.danger2;
  static const _muted = RiderColors.inkMuted;
  _SosState _sos = _SosState.idle;
  List<EmergencyContact> _numbers = const [];
  bool _markedSafe = false;

  /// The country's numbers, or 112 when none are configured.
  List<EmergencyContact> get _callOptions =>
      _numbers.isEmpty ? const [(service: EmergencyService.general, number: emergencyNumber)] : _numbers;

  @override
  void initState() {
    super.initState();
    unawaited(_loadNumbers());
    unawaited(_forgetTrustedContact().catchError((_) {}));
  }

  /// Shows the numbers saved on the phone first, then the service's current
  /// ones; a failed fetch keeps the saved numbers (or 112).
  Future<void> _loadNumbers() async {
    final cached = await _cachedEmergencyNumbers().catchError((_) => const <EmergencyContact>[]);
    if (mounted && cached.isNotEmpty) setState(() => _numbers = cached);
    try {
      final numbers = await widget.gateway.emergencyNumbers();
      if (mounted) setState(() => _numbers = numbers);
      if (numbers.isNotEmpty) await _rememberEmergencyNumbers(numbers);
    } catch (_) {
      // Offline or the service is down: keep what is saved.
    }
  }

  Future<void> _call(String number) async {
    final ok = await (widget.launcher ?? launchUrl)(Uri(scheme: 'tel', path: number));
    if (!ok && mounted) {
      showRiderNotice(context, type: RiderNoticeType.error, message: 'Could not open the dialler. Dial $number.');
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
        message: 'SOS needs your location. Call ${_callOptions.first.number} now.',
      );
      unawaited(_chooseEmergencyCall());
      return;
    }
    try {
      await widget.gateway.sendSos(fix, deliveryId: widget.deliveryId);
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
        message: '${riderErrorMessage(error, fallback: 'We could not reach SauriMart.')} Call ${_callOptions.first.number} now.',
      );
      // Nobody at SauriMart knows: put the emergency numbers one tap away.
      unawaited(_chooseEmergencyCall());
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

  /// Police, ambulance and fire for the rider's country, one tap to call.
  Future<void> _chooseEmergencyCall() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.safetyCallEmergency,
                style: const TextStyle(fontFamily: 'Boing', fontSize: 20, color: riderInk)),
            const SizedBox(height: 4),
            const Text('Choose who to call. Your phone dials straight away.',
                style: TextStyle(fontSize: 13, color: _muted)),
            const SizedBox(height: 14),
            for (final option in _callOptions) ...[
              _callOption(option, () {
                Navigator.pop(sheet);
                unawaited(_call(option.number));
              }),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _callOption(EmergencyContact option, VoidCallback onTap) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: riderBorder),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          RiderOptionIcon(option.service.icon, destructive: option.service != EmergencyService.police, blue: option.service == EmergencyService.police),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(option.service.label, style: const TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
              Text(option.number, style: const TextStyle(fontSize: 13, color: _muted)),
            ]),
          ),
          Icon(Icons.call_rounded, color: option.service.color),
        ]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          RiderHeaderControls(onBack: () => Navigator.maybePop(context)),
          const SizedBox(height: 8),
          _header(),
          const SizedBox(height: 22),
          _sos == _SosState.sent ? _sentPanel() : _sosPanel(),
          const SizedBox(height: 26),
          _sectionLabel('Call for help'),
          _card(
            child: _action(
              Icons.local_phone_rounded,
              context.l10n.safetyCallEmergency,
              _numbers.isEmpty
                  ? context.l10n.safetyCallEmergencySubtitle(emergencyNumber)
                  : _numbers.map((n) => '${n.service.label} ${n.number}').join(' · '),
              _chooseEmergencyCall,
              color: _danger,
            ),
          ),
          const SizedBox(height: 18),
          _note(Icons.help_outline_rounded, context.l10n.safetyForALostOrderPayment),
        ],
      ),
    ),
  );

  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.l10n.safetyScreenTitle,
          style: const TextStyle(fontFamily: 'Boing', fontSize: 30, color: riderInk)),
      const SizedBox(height: 6),
      const Text('Send an alert to dispatch or call emergency services.',
          style: TextStyle(fontSize: 15, height: 1.35, color: _muted)),
    ],
  );

  Widget _card({required Widget child}) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: riderBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: riderInk)),
  );

  Widget _note(IconData icon, String text) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: riderSurface, borderRadius: BorderRadius.circular(8)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 20, color: RiderColors.blue),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: RiderColors.inkSoft))),
    ]),
  );

  Widget _iconBadge(IconData icon, Color color, {double size = 44}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
    child: Icon(icon, color: color, size: size * .52),
  );

  /// The red SOS card: what it is for, and the hold-to-send button.
  Widget _sosPanel() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF6C9C6)),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF4F3), Color(0xFFFFFBFB)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          _iconBadge(Icons.emergency_share_rounded, _danger, size: 52),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Emergency SOS', style: TextStyle(fontFamily: 'Boing', fontSize: 20, color: _danger)),
              SizedBox(height: 2),
              Text('Send your location to dispatch.',
                  style: TextStyle(fontSize: 13, height: 1.35, color: _muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        _sosButton(),
        const SizedBox(height: 10),
        const Text('Hold the button to alert dispatch.',
            style: TextStyle(fontSize: 12, height: 1.35, color: _muted)),
      ],
    ),
  );

  Widget _sosButton() => Semantics(
    button: true,
    label: context.l10n.safetyHoldToSendSos,
    hint: context.l10n.safetyHoldForSos,
    onLongPress: _sendSos,
    excludeSemantics: true,
    child: GestureDetector(
      onLongPress: _sendSos,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(colors: [Color(0xFFE53935), RiderColors.danger2]),
          boxShadow: const [BoxShadow(color: Color(0x40C62828), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .22)),
            child: _sos == _SosState.sending
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                : const Icon(Icons.phone_in_talk_rounded, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'Hold to Send SOS',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 44),
        ]),
      ),
    ),
  );

  Widget _sentPanel() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _markedSafe ? const Color(0xFFBFE3CA) : const Color(0xFFF6C9C6)),
      color: _markedSafe ? const Color(0xFFF3FBF5) : const Color(0xFFFFF4F3),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          _iconBadge(
            _markedSafe ? Icons.verified_user_rounded : Icons.notifications_active_rounded,
            _markedSafe ? RiderColors.success : _danger,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: const Text('SOS sent to dispatch',
                style: TextStyle(fontFamily: 'Boing', fontSize: 18, color: riderInk)),
          ),
        ]),
        const SizedBox(height: 12),
        Text(
          _markedSafe
              ? 'Your safe update was sent. Dispatch will review the alert.'
              : 'Your alert was sent. If you are in danger, call emergency services below.',
          style: const TextStyle(height: 1.4, color: RiderColors.inkSoft),
        ),
        const SizedBox(height: 16),
        Row(children: [
          if (!_markedSafe) ...[
            Expanded(
              child: FilledButton(
                onPressed: _markSafe,
                style: FilledButton.styleFrom(
                  backgroundColor: RiderColors.success,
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
    ),
  );

  Widget _action(IconData icon, String title, String subtitle, VoidCallback onTap, {Color color = riderInk}) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        RiderOptionIcon(icon, destructive: color == _danger),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color == _danger ? _danger : riderInk)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 13, color: _muted)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A99AB)),
      ]),
    ),
  );
}
