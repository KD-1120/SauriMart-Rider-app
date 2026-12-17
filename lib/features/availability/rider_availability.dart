import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = RiderColors.inkMuted;
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// One weekly window, market-local; [day] is ISO (Monday = 1).
class AvailabilityWindow {
  const AvailabilityWindow(this.day, this.start, this.end, {this.active = true});
  final int day;
  final String start, end;
  final bool active;

  factory AvailabilityWindow.fromJson(Map<String, dynamic> j) =>
      AvailabilityWindow((j['day'] as num).toInt(), '${j['start']}', '${j['end']}', active: j['active'] != false);
  Map<String, dynamic> toJson() => {'day': day, 'start': start, 'end': end, 'active': active};
}

class RiderShift {
  const RiderShift({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.seatsLeft,
    required this.mine,
    required this.changeable,
    this.area,
    this.note,
  });
  final String id;
  final DateTime startsAt, endsAt;
  final int seatsLeft;
  final bool mine, changeable;
  final String? area, note;

  factory RiderShift.fromJson(Map<String, dynamic> j) => RiderShift(
    id: '${j['id']}',
    startsAt: DateTime.parse('${j['starts_at']}').toLocal(),
    endsAt: DateTime.parse('${j['ends_at']}').toLocal(),
    seatsLeft: (j['seats_left'] as num?)?.toInt() ?? 0,
    mine: j['mine'] == true,
    changeable: j['changeable'] != false,
    area: j['area_label'] as String?,
    note: j['note'] as String?,
  );
}

abstract class AvailabilityGateway {
  Future<List<AvailabilityWindow>> availability();
  Future<List<AvailabilityWindow>> saveAvailability(List<AvailabilityWindow> windows);
  Future<List<RiderShift>> shifts();
  Future<void> book(String shiftId);
  Future<void> cancel(String shiftId);
}

class ServerAvailabilityGateway implements AvailabilityGateway {
  ServerAvailabilityGateway(this.session);
  final RiderSession session;

  List<AvailabilityWindow> _windows(dynamic body) => [
    for (final w in (body is Map ? body['availability'] as List? ?? const [] : const []))
      if (w is Map<String, dynamic>) AvailabilityWindow.fromJson(w),
  ];

  @override
  Future<List<AvailabilityWindow>> availability() async => _windows(await session.get('/rider/availability'));

  @override
  Future<List<AvailabilityWindow>> saveAvailability(List<AvailabilityWindow> windows) async => _windows(
    await session.request('PUT', '/rider/availability', body: {'availability': [for (final w in windows) w.toJson()]}),
  );

  @override
  Future<List<RiderShift>> shifts() async {
    final body = await session.get('/rider/shifts');
    return [
      for (final s in (body is Map ? body['data'] as List? ?? const [] : const []))
        if (s is Map<String, dynamic>) RiderShift.fromJson(s),
    ];
  }

  @override
  Future<void> book(String shiftId) => session.post('/rider/shifts/${Uri.encodeComponent(shiftId)}/booking', const {});

  @override
  Future<void> cancel(String shiftId) => session.request('DELETE', '/rider/shifts/${Uri.encodeComponent(shiftId)}/booking');
}

String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String shiftLabel(RiderShift s) {
  String two(int n) => n.toString().padLeft(2, '0');
  final day = weekdayNames[s.startsAt.weekday - 1].substring(0, 3);
  return '$day ${s.startsAt.day}/${s.startsAt.month} · ${two(s.startsAt.hour)}:${two(s.startsAt.minute)}–${two(s.endsAt.hour)}:${two(s.endsAt.minute)}';
}

/// Weekly availability and dispatch-published shifts, from Account or the
/// end of onboarding. Availability tells dispatch when to expect the rider;
/// a booked shift is a commitment for a specific time.
class RiderAvailabilityScreen extends StatefulWidget {
  const RiderAvailabilityScreen({super.key, required this.gateway, this.isOnline, this.setOnline});
  final AvailabilityGateway gateway;
  final bool Function()? isOnline;
  final Future<void> Function(bool)? setOnline;

  @override
  State<RiderAvailabilityScreen> createState() => _RiderAvailabilityScreenState();
}

class _RiderAvailabilityScreenState extends State<RiderAvailabilityScreen> {
  List<AvailabilityWindow>? _windows;
  List<RiderShift>? _shifts;
  Object? _error;
  bool _saving = false, _dirty = false;
  bool _changingOnline = false;
  bool _showDetails = false;
  final _busyShift = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final results = await Future.wait([widget.gateway.availability(), widget.gateway.shifts()]);
      if (!mounted) return;
      setState(() {
        _windows = results[0] as List<AvailabilityWindow>;
        _shifts = results[1] as List<RiderShift>;
        _dirty = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _addWindow(int day) async {
    final start = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0), helpText: 'From');
    if (start == null || !mounted) return;
    final end = await showTimePicker(context: context, initialTime: TimeOfDay(hour: (start.hour + 4).clamp(0, 23), minute: start.minute), helpText: 'Until');
    if (end == null || !mounted) return;
    final s = _hhmm(start), e = _hhmm(end);
    final sameDay = _windows!.where((w) => w.day == day);
    if (e.compareTo(s) <= 0) {
      showRiderNotice(context, type: RiderNoticeType.warning, message: context.l10n.availabilityTheEndTimeMustBe);
      return;
    }
    if (sameDay.any((w) => s.compareTo(w.end) < 0 && e.compareTo(w.start) > 0)) {
      showRiderNotice(context, type: RiderNoticeType.warning, message: context.l10n.availabilityThatOverlapsAnotherTimeOn(weekdayNames[day - 1]));
      return;
    }
    setState(() {
      _windows = [..._windows!, AvailabilityWindow(day, s, e)]
        ..sort((a, b) => a.day != b.day ? a.day - b.day : a.start.compareTo(b.start));
      _dirty = true;
    });
    await _save();
  }

  Future<void> _chooseDay() async {
    final day = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: riderSurface,
        body: SafeArea(child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            RiderPageHeader(
              title: 'Choose a day',
              subtitle: 'Select a day, then choose your hours.',
              onBack: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 24),
            for (var day = 1; day <= 7; day++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: riderBorder),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: CircleAvatar(backgroundColor: const Color(0xFFFFF1E5),
                      child: Text(weekdayNames[day - 1].substring(0, 1), style: const TextStyle(color: riderAccent, fontWeight: FontWeight.w700))),
                    title: Text(weekdayNames[day - 1], style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right, color: riderAccent),
                    onTap: () => Navigator.pop(context, day),
                  ),
                ),
              ),
          ],
        )),
      ),
    ));
    if (day != null && mounted) await _addWindow(day);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = await widget.gateway.saveAvailability(_windows!);
      if (!mounted) return;
      final inactiveRequested = _windows!.where((w) => !w.active);
      final unsupported = inactiveRequested.any((w) => !saved.any((s) => s.day == w.day && s.start == w.start && s.end == w.end && !s.active));
      setState(() {
        _windows = saved;
        _dirty = false;
      });
      showRiderNotice(context, type: unsupported ? RiderNoticeType.error : RiderNoticeType.success,
        message: unsupported ? 'Inactive availability is not supported by the service yet.' : context.l10n.availabilityAvailabilitySaved);
    } catch (e) {
      if (mounted) showRiderNotice(context, type: RiderNoticeType.error, message: riderErrorMessage(e, fallback: 'Availability was not saved.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleShift(RiderShift s) async {
    setState(() => _busyShift.add(s.id));
    try {
      s.mine ? await widget.gateway.cancel(s.id) : await widget.gateway.book(s.id);
      final shifts = await widget.gateway.shifts();
      if (mounted) setState(() => _shifts = shifts);
    } catch (e) {
      if (!mounted) return;
      final message = e is RiderApiException && e.statusCode != null && e.statusCode! < 500 ? e.message : riderErrorMessage(e);
      showRiderNotice(context, type: RiderNoticeType.error, message: message);
    } finally {
      if (mounted) setState(() => _busyShift.remove(s.id));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_showDetails,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) {
        setState(() {
        _showDetails = false;
      });
      }
    },
    child: Scaffold(
    backgroundColor: riderSurface,
    body: _windows == null
        ? Center(
            child: _error == null
                ? const CircularProgressIndicator(color: riderAccent)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(riderErrorMessage(_error!), textAlign: TextAlign.center),
                    TextButton(onPressed: _load, child: Text(context.l10n.commonRetry)),
                  ]),
          )
        : _showDetails ? _details() : _overview(),
    ),
  );

  Widget _overview() => SafeArea(child: ListView(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
    children: [
      RiderPageHeader(title: 'Availability & Shifts',
        subtitle: 'Tell us when you’re available to take deliveries.',
        onBack: () => Navigator.maybePop(context)),
      const SizedBox(height: 24),
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
          border: Border.all(color: riderBorder), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 8)]),
        child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
          _overviewIcon(Icons.calendar_today_outlined),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Go online anytime', style: TextStyle(color: riderInk, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Be available to receive delivery requests whenever you’re ready.', style: TextStyle(color: _muted, fontSize: 12)),
          ])),
          Switch(value: widget.isOnline?.call() ?? false, activeThumbColor: riderAccent,
            onChanged: widget.setOnline == null || _changingOnline ? null : (value) async {
              setState(() => _changingOnline = true);
              try { await widget.setOnline!(value); } finally {
                if (mounted) setState(() => _changingOnline = false);
              }
            }),
        ])),
      ),
      if (widget.setOnline == null)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Go to Home to change your online status.', style: TextStyle(color: _muted, fontSize: 12))),
      const SizedBox(height: 14),
      Material(color: const Color(0xFFFFF7EF), borderRadius: BorderRadius.circular(18),
        child: InkWell(borderRadius: BorderRadius.circular(18), onTap: () => setState(() => _showDetails = true),
          child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            _overviewIcon(Icons.bolt_rounded),
            const SizedBox(width: 12),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Shifts (Optional)', style: TextStyle(color: riderInk, fontWeight: FontWeight.w700)),
              SizedBox(height: 4),
              Text('Book a shift to help us plan coverage and get more delivery opportunities.', style: TextStyle(color: _muted, fontSize: 12)),
            ])),
            const Icon(Icons.chevron_right, color: riderAccent),
          ])))),
      const SizedBox(height: 48),
      const Icon(Icons.sports_motorsports_rounded, color: riderAccent, size: 120),
      const SizedBox(height: 20),
      Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(color: (widget.isOnline?.call() ?? false) ? const Color(0xFFE4F5EC) : const Color(0xFFF2F4F6), borderRadius: BorderRadius.circular(30)),
        child: Text((widget.isOnline?.call() ?? false) ? '✓  You’re available' : 'You’re offline',
          style: TextStyle(color: (widget.isOnline?.call() ?? false) ? const Color(0xFF087C52) : _muted, fontWeight: FontWeight.w700)))),
    ],
  ));

  Widget _overviewIcon(IconData icon) => Container(width: 48, height: 48,
    decoration: BoxDecoration(color: const Color(0xFFFFEEDF), borderRadius: BorderRadius.circular(14)),
    child: Icon(icon, color: riderAccent));

  Widget _details() => SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: RiderPageHeader(
        title: 'Shifts & availability',
        subtitle: 'Plan your usual hours and book a shift.',
        onBack: () => setState(() => _showDetails = false))),
    Expanded(child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                Text(context.l10n.availabilityBookAShift, style: const TextStyle(fontWeight: FontWeight.w800, color: riderInk, fontSize: 17)),
                const SizedBox(height: 4),
                Text(context.l10n.availabilityShiftsDispatchHasOpenedFor, style: const TextStyle(color: _muted)),
                const SizedBox(height: 12),
                if (_shifts!.isEmpty)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(context.l10n.availabilityNoShiftsAreOpenRight, style: const TextStyle(color: _muted))),
                if (_shifts!.any((s) => s.mine)) ...[
                  const Text('Your shifts', style: TextStyle(color: riderInk, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final s in _shifts!.where((s) => s.mine)) _shiftCard(s),
                ],
                if (_shifts!.any((s) => !s.mine)) ...[
                  const Text('Available shifts', style: TextStyle(color: riderInk, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final s in _shifts!.where((s) => !s.mine)) _shiftCard(s),
                ],
                const SizedBox(height: 24),
                const Text('Availability', style: TextStyle(fontWeight: FontWeight.w800, color: riderInk, fontSize: 17)),
                const SizedBox(height: 10),
                if (_windows!.isEmpty)
                  const Text('No availability added yet.', style: TextStyle(color: _muted))
                else
                  for (final window in _windows!) _availabilityRow(window),
                if (_dirty) TextButton(onPressed: _saving ? null : _save, child: const Text('Retry saving availability')),
              ],
            ),
          )),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _saving ? null : _chooseDay,
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Add availability'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        )),
      ),
  ]));

  Widget _availabilityRow(AvailabilityWindow window) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: riderBorder)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(backgroundColor: const Color(0xFFFFF1E5),
          child: Text(weekdayNames[window.day - 1].substring(0, 1),
            style: const TextStyle(color: riderAccent, fontWeight: FontWeight.w700))),
        title: Text(weekdayNames[window.day - 1], style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600)),
        subtitle: Text('${window.start} – ${window.end}', style: const TextStyle(color: _muted)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: 'Remove availability',
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFFFFF1F0),
            foregroundColor: const Color(0xFFC63B32),
            shape: const CircleBorder(),
          ),
          icon: const Icon(Icons.delete_outline_rounded, size: 20),
          onPressed: _saving ? null : () async {
            setState(() {
              _windows = [..._windows!]..remove(window);
              _dirty = true;
            });
            await _save();
          },
        ),
        Semantics(
          label: '${weekdayNames[window.day - 1]} ${window.start} to ${window.end} active',
          child: Switch(
          value: window.active,
          activeThumbColor: riderAccent,
          onChanged: _saving ? null : (active) async {
            setState(() {
              _windows = [for (final w in _windows!)
                if (identical(w, window)) AvailabilityWindow(w.day, w.start, w.end, active: active) else w];
              _dirty = true;
            });
            await _save();
          },
          ),
        ),
        ]),
      ),
    ),
  );
  Widget _shiftCard(RiderShift s) {
    final busy = _busyShift.contains(s.id);
    final full = !s.mine && s.seatsLeft == 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: s.mine ? const Color(0xFFFFF7F0) : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: s.mine ? riderAccent : riderBorder)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(shiftLabel(s), style: const TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
              const SizedBox(height: 2),
              Text(
                [
                  if (s.area != null) s.area!,
                  s.mine ? 'Booked' : full ? 'Full' : context.l10n.shiftPlacesLeft(s.seatsLeft),
                  if (!s.changeable) 'Changes closed',
                  if (s.note != null) s.note!,
                ].join(' · '),
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: riderAccent))
          else if (s.mine)
            TextButton(onPressed: s.changeable ? () => _toggleShift(s) : null, child: Text(context.l10n.commonCancel))
          else
            FilledButton(onPressed: full || !s.changeable ? null : () => _toggleShift(s), child: Text(context.l10n.availabilityBook)),
        ]),
      ),
    );
  }
}
