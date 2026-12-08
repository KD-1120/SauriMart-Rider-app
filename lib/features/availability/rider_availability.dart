import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526581);
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// One weekly window, market-local; [day] is ISO (Monday = 1).
class AvailabilityWindow {
  const AvailabilityWindow(this.day, this.start, this.end);
  final int day;
  final String start, end;

  factory AvailabilityWindow.fromJson(Map<String, dynamic> j) =>
      AvailabilityWindow((j['day'] as num).toInt(), '${j['start']}', '${j['end']}');
  Map<String, dynamic> toJson() => {'day': day, 'start': start, 'end': end};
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
  }

  Future<void> _chooseDay() async {
    final day = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: Colors.white,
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
      setState(() {
        _windows = saved;
        _dirty = false;
      });
      showRiderNotice(context, type: RiderNoticeType.success, message: context.l10n.availabilityAvailabilitySaved);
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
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
          Switch(value: widget.isOnline?.call() ?? false, activeColor: riderAccent,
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
      child: RiderPageHeader(title: 'Shifts & availability', subtitle: 'Plan your usual hours and book a shift.',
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
                const SizedBox(height: 28),
                _availabilitySection(),
              ],
            ),
          )),
  ]));

  Widget _availabilitySection() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF9F3),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFFE8D4)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: const Color(0xFFFFE9D6), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.calendar_month_outlined, color: riderAccent),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l10n.availabilityWhenYouUsuallyRide,
            style: const TextStyle(fontFamily: 'Boing', fontSize: 19, color: riderInk)),
          const SizedBox(height: 5),
          const Text('Share your usual hours to help us plan coverage.',
            style: TextStyle(color: _muted, fontSize: 13, height: 1.4)),
        ])),
      ]),
      const SizedBox(height: 18),
      if (_windows!.isEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF0E5DC))),
          child: const Column(children: [
            Icon(Icons.more_time_rounded, color: riderAccent, size: 32),
            SizedBox(height: 8),
            Text('Make time for deliveries', textAlign: TextAlign.center,
              style: TextStyle(color: riderInk, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Add the days and times that work for you.', textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 12)),
          ]),
        )
      else
        for (var day = 1; day <= 7; day++)
          if (_windows!.any((window) => window.day == day)) _dayRow(day),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: _saving ? null : _chooseDay,
        style: OutlinedButton.styleFrom(foregroundColor: riderAccent,
          side: const BorderSide(color: riderAccent), minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        icon: const Icon(Icons.add_circle_outline),
        label: const Text('Add availability', style: TextStyle(fontWeight: FontWeight.w700)),
      )),
      if (_dirty || _saving) ...[
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: _dirty && !_saving ? _save : null,
          style: FilledButton.styleFrom(backgroundColor: riderAccent, minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: Text(_saving ? 'Saving…' : 'Save availability'),
        )),
      ],
      const SizedBox(height: 12),
      const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: 16, color: _muted),
        SizedBox(width: 6),
        Expanded(child: Text('You can still go online at any time.', style: TextStyle(color: _muted, fontSize: 12))),
      ]),
    ]),
  );

  Widget _dayRow(int day) {
    final windows = _windows!.where((w) => w.day == day).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF0E5DC))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(weekdayNames[day - 1], style: const TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final w in windows)
                    InputChip(
                      label: Text('${w.start}–${w.end}'),
                      onDeleted: _saving ? null : () => setState(() {
                        _windows = [..._windows!]..remove(w);
                        _dirty = true;
                      }),
                    ),
                ]),
      ]),
    );
  }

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
