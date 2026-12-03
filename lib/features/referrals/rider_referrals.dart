import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';

const _navy = riderInk;
const _orange = riderAccent;
const _muted = Color(0xFF526581);

class ReferralRecord {
  const ReferralRecord({required this.name, required this.status});
  final String name;
  final String status;
}

class RiderReferrals extends StatelessWidget {
  const RiderReferrals({
    super.key,
    this.code,
    this.successfulReferrals = 0,
    this.totalEarned = '0.00',
    this.referrals = const [],
    this.onShare,
    this.currency = 'GHS',
    this.onRefresh,
  });
  final String? code;
  final int successfulReferrals;
  final String totalEarned;
  final List<ReferralRecord> referrals;
  final ValueChanged<String>? onShare;
  final String currency;
  final Future<void> Function()? onRefresh;

  Widget _refreshable(BuildContext context, Widget child) {
    if (onRefresh == null) return child;
    return RefreshIndicator(
      color: riderAccent,
      onRefresh: () async {
        try {
          await onRefresh!();
        } catch (_) {
          if (context.mounted) {
            showRiderNotice(
              context,
              type: RiderNoticeType.error,
              title: 'Could not refresh',
              message: 'Please check your connection and try again.',
            );
          }
        }
      },
      child: child,
    );
  }

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      showRiderNotice(
        context,
        type: RiderNoticeType.success,
        title: 'Copied',
        message: 'Referral code copied.',
      );
    }
  }

  void _share(BuildContext context, String value) {
    if (onShare != null) {
      onShare!(value);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Share your referral code',
                style: TextStyle(
                  color: _navy,
                  fontFamily: 'Boing',
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                'Join me as a SauriMart rider! Use my referral code: $value',
                style: const TextStyle(color: _muted, fontSize: 16),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _copy(context, value);
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy code'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final referralCode = code?.trim() ?? '';
    final hasCode = referralCode.isNotEmpty;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFD),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: _refreshable(
                context,
                ListView(
                  physics: onRefresh == null
                      ? null
                      : const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.maybePop(context),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFEDF1F5),
                            foregroundColor: _navy,
                            minimumSize: const Size.square(46),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: Text(
                            'Refer a Friend',
                            style: TextStyle(
                              color: _navy,
                              fontSize: 24,
                              fontFamily: 'Boing',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: CustomPaint(
                        painter: const _ReferralHeroPainter(),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 22, 10, 26),
                          child: Row(
                            children: [
                              const Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Invite a Friend,\nEarn Rewards',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        height: 1.1,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      'Invite friends to join SauriMart.',
                                      style: TextStyle(
                                        color: Color(0xFFE3EAF4),
                                        fontSize: 15,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Image.asset(
                                  'assets/brand/referral-header-gift.webp',
                                  height: 140,
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F4F7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Referral Code',
                            style: TextStyle(
                              color: Color(0xFF45566C),
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) => Wrap(
                              spacing: 8,
                              runSpacing: 10,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                Text(
                                  hasCode ? referralCode : 'Not available',
                                  style: TextStyle(
                                    color: _navy,
                                    fontSize: hasCode ? 30 : 21,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: hasCode
                                          ? () => _copy(context, referralCode)
                                          : null,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: _navy,
                                      ),
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Copy Code'),
                                    ),
                                    FilledButton.icon(
                                      onPressed: hasCode
                                          ? () => _share(context, referralCode)
                                          : null,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: _orange,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(
                                        Icons.share_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Share'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE7ECF2)),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _Stat(
                                icon: Icons.people_alt_rounded,
                                label: 'Successful Referrals',
                                value: '$successfulReferrals',
                              ),
                            ),
                            Container(
                              width: 1,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              color: const Color(0xFFDCE4EC),
                            ),
                            Expanded(
                              child: _Stat(
                                icon: Icons.monetization_on_rounded,
                                label: 'Total Earned',
                                value: '$currency $totalEarned',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    const Text(
                      'How it Works',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 22,
                        fontFamily: 'Boing',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _Step(
                      number: '1',
                      text: 'Share your unique referral code with a friend.',
                      last: false,
                    ),
                    const _Step(
                      number: '2',
                      text: 'Your friend completes the current qualification requirements.',
                      last: false,
                    ),
                    const _Step(
                      number: '3',
                      text: 'Referral rewards are subject to the current program terms.',
                      last: true,
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Your Referrals',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 22,
                        fontFamily: 'Boing',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (referrals.isEmpty) ...[
                      Center(
                        child: Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDF1F5),
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: const Icon(
                            Icons.people_rounded,
                            color: Color(0xFFBAC4D0),
                            size: 44,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No referrals yet',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Share your code to get started.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted),
                      ),
                    ] else
                      for (final referral in referrals)
                        Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person_outline),
                            ),
                            title: Text(referral.name),
                            subtitle: Text(referral.status),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F3EF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: _orange),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 21,
                  fontFamily: 'Boing',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.last});
  final String number, text;
  final bool last;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 46,
          child: Column(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xFFF8F3EF),
                child: Text(
                  number,
                  style: const TextStyle(
                    color: _orange,
                    fontSize: 19,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: const Color(0xFFDCE4EC),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 4, bottom: last ? 0 : 16),
            child: Text(
              text,
              style: const TextStyle(color: _navy, fontSize: 15, height: 1.35),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReferralHeroPainter extends CustomPainter {
  const _ReferralHeroPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _navy);
    final path = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(
        size.width * .18,
        size.height - 24,
        size.width * .55,
        size.height - 9,
      )
      ..quadraticBezierTo(
        size.width * .9,
        size.height + 4,
        size.width,
        size.height - 28,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = _orange);
  }

  @override
  bool shouldRepaint(_ReferralHeroPainter oldDelegate) => false;
}
