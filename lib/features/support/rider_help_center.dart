import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../shared/rider_feedback.dart';
import '../../l10n/l10n.dart';

enum HelpTopic { earnings, account, vehicle, deliveries }

class HelpFaq {
  const HelpFaq(this.question, this.answer, this.topic);
  final String question, answer;
  final HelpTopic topic;
}

const riderHelpFaqs = <HelpFaq>[
  HelpFaq(
    'How do I get paid for completed deliveries?',
    'Your earnings are added to your balance. Set up a payout method to receive automatic payouts when your balance reaches the minimum threshold.',
    HelpTopic.earnings,
  ),
  HelpFaq(
    'How long does identity verification take?',
    'Review times can vary. Check Identity Verification for your current status or contact support if you need help.',
    HelpTopic.account,
  ),
  HelpFaq(
    'Can I change my vehicle after submitting it?',
    'Open your vehicle details to update your vehicle information. Changes may need to be reviewed.',
    HelpTopic.vehicle,
  ),
  HelpFaq(
    'What should I do if a customer is unreachable at drop-off?',
    'Contact dispatch support for help with the delivery and follow their instructions.',
    HelpTopic.deliveries,
  ),
  HelpFaq(
    'How do I report an issue with a delivery request?',
    'Contact dispatch support or raise a support ticket with the details of the issue.',
    HelpTopic.deliveries,
  ),
];

class RiderHelpCenter extends StatefulWidget {
  const RiderHelpCenter({
    super.key,
    this.onChat,
    this.supportEmail = 'support@saurimart.com',
    this.faqs = riderHelpFaqs,
  });
  final VoidCallback? onChat;
  final String supportEmail;
  final List<HelpFaq> faqs;
  @override
  State<RiderHelpCenter> createState() => _RiderHelpCenterState();
}

class _RiderHelpCenterState extends State<RiderHelpCenter> {
  final _search = TextEditingController();
  HelpTopic? _topic;
  HelpFaq? _expanded;
  @override
  void initState() {
    super.initState();
    _search.addListener(_changed);
  }

  void _changed() => setState(() => _expanded = null);
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _chat() {
    if (widget.onChat != null) {
      widget.onChat!();
      return;
    }
    showRiderNotice(
      context,
      message: context.l10n.helpCenterDispatchChatWillBeAvailable,
    );
  }

  Future<void> _email() async {
    final uri = Uri(scheme: 'mailto', path: widget.supportEmail);
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {
      /* Keep the address visible for manual use. */
    }
    if (!opened && mounted) {
      showRiderNotice(
        context,
        type: RiderNoticeType.warning,
        title: context.l10n.helpCenterEmailAppUnavailable,
        message: context.l10n.helpCenterCouldNotOpenAnEmail(widget.supportEmail),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    const topicKeywords = <HelpTopic, String>{
      HelpTopic.earnings: 'earnings payouts payments payment money',
      HelpTopic.account: 'account identity verification',
      HelpTopic.vehicle: 'vehicle equipment bike',
      HelpTopic.deliveries: 'delivery orders drop-off customer',
    };
    final visible = widget.faqs
        .where(
          (faq) =>
              (_topic == null || faq.topic == _topic) &&
              (query.isEmpty ||
                  topicKeywords[faq.topic]!.contains(query) ||
                  '${faq.question} ${faq.answer}'.toLowerCase().contains(
                    query,
                  )),
        )
        .toList();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RiderPageHeader(
                title: context.l10n.helpCenterHelpCenter,
                subtitle: context.l10n.helpCenterFindAnswersAndGetSupport,
                onBack: () => Navigator.pop(context),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RiderColors.accentSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.helpCenterHowCanWeHelpYou,
                            style: TextStyle(
                              fontFamily: 'Boing',
                              color: riderInk,
                              fontSize: 23,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            context.l10n.helpCenterFindAnswersToCommonQuestions,
                            style: TextStyle(color: RiderColors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Image.asset(
                      'assets/brand/help-center.png',
                      width: 105,
                      height: 100,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: context.l10n.helpCenterSearchForAQuestion,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                context.l10n.helpCenterBrowseByTopic,
                style: TextStyle(
                  fontFamily: 'Boing',
                  color: riderInk,
                  fontSize: 21,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final topic in HelpTopic.values)
                      SizedBox(
                        width: (constraints.maxWidth - 8) / 2,
                        child: _topicTile(topic),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.helpCenterFrequentlyAskedQuestions,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        color: riderInk,
                        fontSize: 21,
                      ),
                    ),
                  ),
                  if (_topic != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _topic = null;
                        _expanded = null;
                      }),
                      child: Text(context.l10n.helpCenterClearTopic),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (visible.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    context.l10n.helpCenterNoMatchingQuestionsTryAnother,
                  ),
                ),
              for (final faq in visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _faqTile(faq),
                ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RiderColors.tintBlueGrey,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.headset_mic_outlined,
                          color: riderInk,
                          size: 32,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.helpCenterStillNeedHelp,
                                style: TextStyle(
                                  fontFamily: 'Boing',
                                  color: riderInk,
                                  fontSize: 20,
                                ),
                              ),
                              Text(context.l10n.helpCenterGetInTouchWithOur),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _chat,
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: Text(context.l10n.helpCenterChatWithSupport),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.mail_outline,
                          color: riderInk,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(context.l10n.helpCenterOrEmailUsAt),
                        TextButton(
                          onPressed: _email,
                          child: Text(widget.supportEmail),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topicTile(HelpTopic topic) {
    final (label, icon) = switch (topic) {
      HelpTopic.earnings => (
        'Earnings & Payouts',
        Icons.account_balance_wallet_outlined,
      ),
      HelpTopic.account => ('Account & Verification', Icons.badge_outlined),
      HelpTopic.vehicle => ('Vehicle & Equipment', Icons.two_wheeler_outlined),
      HelpTopic.deliveries => (
        'Deliveries & Orders',
        Icons.inventory_2_outlined,
      ),
    };
    final selected = _topic == topic;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? RiderColors.accentSoft : Colors.white,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: selected ? riderAccent : riderBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: InkWell(
          onTap: () => setState(() {
            _topic = selected ? null : topic;
            _expanded = null;
          }),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
            child: Column(
              children: [
                Icon(icon, color: riderAccent, size: 29),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: riderInk, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _faqTile(HelpFaq faq) {
    final open = _expanded == faq;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => setState(() => _expanded = open ? null : faq),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        faq.question,
                        style: const TextStyle(
                          color: riderInk,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      color: riderInk,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                faq.answer,
                style: const TextStyle(color: RiderColors.inkSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
