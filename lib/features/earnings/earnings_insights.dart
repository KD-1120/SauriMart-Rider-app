import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

const _muted = RiderColors.inkMuted;

class RiderQuest {
  const RiderQuest({
    required this.id,
    required this.title,
    required this.target,
    required this.progress,
    required this.completed,
    required this.period,
    this.awarded = false,
    this.rewardMinor,
    this.currency,
    this.endsAt,
  });
  final String id, title, period;
  final int target, progress;
  final bool completed;

  /// The reward for this window has been credited to the wallet.
  final bool awarded;
  final int? rewardMinor;
  final String? currency;
  final DateTime? endsAt;

  factory RiderQuest.fromJson(Map<String, dynamic> j) => RiderQuest(
    id: '${j['id']}',
    title: '${j['title']}',
    target: (j['target'] as num?)?.toInt() ?? 1,
    progress: (j['progress'] as num?)?.toInt() ?? 0,
    completed: j['completed'] == true,
    period: '${j['period'] ?? 'DAY'}',
    awarded: j['awarded'] == true,
    rewardMinor: (j['reward_minor'] as num?)?.toInt(),
    currency: j['currency'] as String?,
    endsAt: DateTime.tryParse('${j['ends_at']}'),
  );
}

class EarningsInsights {
  const EarningsInsights({
    required this.streakDays,
    required this.streakAtRisk,
    required this.deliveredToday,
    required this.deliveredThisWeek,
    required this.peakHours,
    required this.nowLevel,
    required this.quests,
  });
  final int streakDays, deliveredToday, deliveredThisWeek;
  final bool streakAtRisk;

  /// The busiest local hours today (0-23), in clock order.
  final List<int> peakHours;

  /// How busy this hour usually is, 0..1 of the day's peak.
  final double nowLevel;
  final List<RiderQuest> quests;

  factory EarningsInsights.fromJson(Map<String, dynamic> j) {
    final streak = j['streak'] is Map ? j['streak'] as Map : const {};
    final peak = j['peak_hours'] is Map ? j['peak_hours'] as Map : const {};
    return EarningsInsights(
      streakDays: (streak['days'] as num?)?.toInt() ?? 0,
      streakAtRisk: streak['at_risk'] == true,
      deliveredToday: (j['delivered_today'] as num?)?.toInt() ?? 0,
      deliveredThisWeek: (j['delivered_this_week'] as num?)?.toInt() ?? 0,
      peakHours: [
        for (final h in (peak['top'] as List? ?? const []))
          if (h is Map && h['hour'] is num) (h['hour'] as num).toInt(),
      ],
      nowLevel: (peak['now_level'] as num?)?.toDouble() ?? 0,
      quests: [
        for (final q in (j['quests'] as List? ?? const []))
          if (q is Map<String, dynamic>) RiderQuest.fromJson(q),
      ],
    );
  }
}

abstract class EarningsInsightsGateway {
  Future<EarningsInsights> load();
}

class ServerEarningsInsightsGateway implements EarningsInsightsGateway {
  ServerEarningsInsightsGateway(this.session);
  final RiderSession session;

  @override
  Future<EarningsInsights> load() async {
    final body = await session.get('/rider/me/earnings-insights');
    return EarningsInsights.fromJson(body is Map<String, dynamic> ? body : const {});
  }
}

/// The rider's own weekly delivery goal, kept on the device.
class WeeklyGoal {
  static const _key = 'earnings.weekly_goal';
  static Future<int?> load() async => (await SharedPreferences.getInstance()).getInt(_key);
  static Future<void> save(int? goal) async {
    final prefs = await SharedPreferences.getInstance();
    if (goal == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setInt(_key, goal);
    }
  }
}

String hourLabel(int hour) {
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h${hour < 12 ? 'am' : 'pm'}';
}

/// Streak, busy hours, quests and a personal weekly goal on the Earnings tab.
/// Hidden entirely if the insights cannot load: it is encouragement, not data
/// the rider needs to act on.
class RiderEarningsInsights extends StatefulWidget {
  const RiderEarningsInsights({super.key, required this.gateway});
  final EarningsInsightsGateway gateway;

  @override
  State<RiderEarningsInsights> createState() => _RiderEarningsInsightsState();
}

class _RiderEarningsInsightsState extends State<RiderEarningsInsights> {
  EarningsInsights? _data;
  int? _goal;

  @override
  void initState() {
    super.initState();
    widget.gateway.load().then((d) {
      if (mounted) setState(() => _data = d);
    }, onError: (_) {});
    WeeklyGoal.load().then((g) {
      if (mounted) setState(() => _goal = g);
    }, onError: (_) {});
  }

  Future<void> _editGoal() async {
    final result = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => _WeeklyGoalScreen(goal: _goal, delivered: _data?.deliveredThisWeek ?? 0),
    ));
    if (result == null) return;
    final goal = result == 0 ? null : result;
    await WeeklyGoal.save(goal);
    if (mounted) setState(() => _goal = goal);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RiderColors.borderBlueGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.local_fire_department_outlined, color: d.streakDays > 0 ? riderAccent : _muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                d.streakDays == 0
                    ? 'Start a streak with a delivery today'
                    : context.l10n.streakDays(d.streakDays),
                style: const TextStyle(fontWeight: FontWeight.w800, color: riderInk, fontSize: 16),
              ),
            ),
          ]),
          if (d.streakAtRisk)
            Padding(
              padding: EdgeInsets.only(top: 4, left: 32),
              child: Text(context.l10n.earningsInsightsDeliverTodayToKeepIt, style: TextStyle(color: riderAccentText)),
            ),
          if (d.peakHours.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.schedule_outlined, color: riderInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Busiest today: ${d.peakHours.map(hourLabel).join(', ')}',
                  style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 32),
              child: Text(
                d.nowLevel >= 0.66 ? 'Right now is usually busy.' : d.nowLevel >= 0.33 ? 'Right now is usually steady.' : 'Right now is usually quiet.',
                style: const TextStyle(color: _muted),
              ),
            ),
          ],
          const SizedBox(height: 14),
          _goalRow(d),
          for (final q in d.quests) ...[const SizedBox(height: 14), _quest(q)],
        ],
      ),
    );
  }

  Widget _goalRow(EarningsInsights d) {
    final goal = _goal;
    if (goal == null) {
      return TextButton.icon(
        onPressed: _editGoal,
        icon: const Icon(Icons.flag_outlined),
        label: Text(context.l10n.earningsInsightsSetAWeeklyGoal),
      );
    }
    return InkWell(
      onTap: _editGoal,
      child: _progress(
        Icons.flag_outlined,
        'Weekly goal',
        '${d.deliveredThisWeek} of $goal deliveries',
        d.deliveredThisWeek / goal,
      ),
    );
  }

  Widget _quest(RiderQuest q) {
    final paid = q.rewardMinor != null && q.rewardMinor! > 0;
    final money = paid ? '${riderCurrencySymbol(q.currency ?? 'GHS')}${(q.rewardMinor! / 100).toStringAsFixed(2)}' : '';
    final reward = paid ? ' · $money bonus' : '';
    return _progress(
      q.completed ? Icons.emoji_events : Icons.emoji_events_outlined,
      q.title,
      q.completed ? (q.awarded && paid ? 'Completed · Bonus credited: $money' : 'Completed$reward') : '${q.progress} of ${q.target} ${q.period == 'WEEK' ? 'this week' : 'today'}$reward',
      q.progress / q.target,
    );
  }

  Widget _progress(IconData icon, String title, String detail, double value) => Row(
    children: [
      Icon(icon, color: riderInk),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: riderInk)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: riderAccent,
              backgroundColor: const Color(0xFFEFF2F6),
            ),
          ),
          const SizedBox(height: 4),
          Text(detail, style: const TextStyle(color: _muted, fontSize: 13)),
        ]),
      ),
    ],
  );
}

class _WeeklyGoalScreen extends StatefulWidget {
  const _WeeklyGoalScreen({required this.goal, required this.delivered});
  final int? goal;
  final int delivered;

  @override
  State<_WeeklyGoalScreen> createState() => _WeeklyGoalScreenState();
}

class _WeeklyGoalScreenState extends State<_WeeklyGoalScreen> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.goal?.toString() ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final goal = int.tryParse(_controller.text.trim());
    if (goal == null || goal < 1 || goal > 1000) {
      setState(() => _error = 'Enter a number from 1 to 1000.');
      return;
    }
    Navigator.pop(context, goal);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: riderSurface,
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
      RiderPageHeader(title: 'Your weekly goal', subtitle: 'Choose a delivery target that works for you.', onBack: () => Navigator.maybePop(context)),
      const SizedBox(height: 22),
      Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: const Color(0xFFFFF4E9), borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Container(width: 72, height: 72, decoration: const BoxDecoration(color: Color(0xFFFFE5CE), shape: BoxShape.circle),
            child: const Icon(Icons.flag_rounded, size: 42, color: riderAccent)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Every delivery counts', style: TextStyle(fontFamily: 'Boing', color: riderInk, fontSize: 19)),
            const SizedBox(height: 6),
            Text('${widget.delivered} deliveries completed this week.', style: const TextStyle(color: _muted)),
          ])),
        ])),
      const SizedBox(height: 26),
      const Text('Deliveries per week', style: TextStyle(color: riderInk, fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      const Text('Pick a suggestion or enter your own target.', style: TextStyle(color: _muted)),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final n in [10, 20, 30, 40])
        ChoiceChip(label: Text('$n'), selected: _controller.text == '$n', onSelected: (_) => setState(() { _controller.text = '$n'; _error = null; }))]),
      const SizedBox(height: 16),
      TextField(controller: _controller, keyboardType: TextInputType.number,
        onChanged: (_) => setState(() => _error = null),
        decoration: InputDecoration(labelText: 'Your target', suffixText: 'deliveries', errorText: _error, border: const OutlineInputBorder())),
      const SizedBox(height: 16),
      const Text('Your goal is personal and saved on this device. You can change it anytime.', style: TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(height: 24),
      FilledButton(onPressed: _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: riderAccent), child: const Text('Save')),
      if (widget.goal != null) TextButton(onPressed: () => Navigator.pop(context, 0), child: const Text('Remove goal')),
    ])),
  );
}
