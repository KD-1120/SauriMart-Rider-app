import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_dropdown.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

enum TicketStatus { open, inProgress, resolved }

extension on TicketStatus {
  String get label => switch (this) {
    TicketStatus.open => 'Open',
    TicketStatus.inProgress => 'In Progress',
    TicketStatus.resolved => 'Resolved',
  };
  Color get color => switch (this) {
    TicketStatus.open => const Color(0xFF086BC4),
    TicketStatus.inProgress => const Color(0xFFA86500),
    TicketStatus.resolved => const Color(0xFF078743),
  };
  Color get background => switch (this) {
    TicketStatus.open => const Color(0xFFE4F1FF),
    TicketStatus.inProgress => const Color(0xFFFFF1D7),
    TicketStatus.resolved => const Color(0xFFE3F6EA),
  };
}

class TicketMessage {
  const TicketMessage({
    required this.message,
    required this.date,
    required this.fromSupport,
  });
  final String message;
  final DateTime date;
  final bool fromSupport;
}

class TicketStatusEvent {
  const TicketStatusEvent({required this.status, required this.date});
  final TicketStatus status;
  final DateTime date;
}

class SupportAttachment {
  const SupportAttachment({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class SupportTicket {
  const SupportTicket({
    required this.reference,
    required this.subject,
    required this.category,
    required this.submittedAt,
    required this.status,
    this.messages = const [],
    this.history = const [],
    this.isDraft = false,
    this.attachment,
    this.id,
  });
  final String reference, subject, category;
  final DateTime submittedAt;
  final TicketStatus status;
  final List<TicketMessage> messages;
  final List<TicketStatusEvent> history;
  final bool isDraft;
  final SupportAttachment? attachment;
  final String? id;
}

abstract class SupportTicketGateway {
  Future<SupportTicket> submit({
    required String subject,
    required String category,
    required String description,
  });
  Future<SupportTicket> reply(SupportTicket ticket, String message);
}

abstract class SupportTicketAttachmentGateway implements SupportTicketGateway {
  Future<SupportTicket> submitWithAttachment({
    required String subject,
    required String category,
    required String description,
    required SupportAttachment attachment,
  });
}

class RiderSupportTickets extends StatefulWidget {
  const RiderSupportTickets({
    super.key,
    required this.tickets,
    this.gateway,
    this.onRefresh,
  });
  final List<SupportTicket> tickets;
  final SupportTicketGateway? gateway;
  final Future<List<SupportTicket>> Function()? onRefresh;
  @override
  State<RiderSupportTickets> createState() => _RiderSupportTicketsState();
}

class _RiderSupportTicketsState extends State<RiderSupportTickets> {
  TicketStatus? _filter;
  String _query = '';

  Widget _refreshable(Widget child) {
    if (widget.onRefresh == null) return child;
    return RefreshIndicator(
      color: riderAccent,
      onRefresh: () async {
        try {
          final updated = await widget.onRefresh!();
          if (mounted) {
            setState(() {
              final drafts = widget.tickets
                  .where((ticket) => ticket.isDraft)
                  .toList();
              widget.tickets
                ..clear()
                ..addAll(drafts)
                ..addAll(updated);
            });
          }
        } catch (_) {
          if (mounted) {
            showRiderNotice(
              context,
              type: RiderNoticeType.error,
              title: context.l10n.commonCouldNotRefresh,
              message: context.l10n.commonPleaseCheckYourConnectionAnd,
            );
          }
        }
      },
      child: child,
    );
  }

  Future<void> _create() async {
    final ticket = await Navigator.push<SupportTicket>(
      context,
      MaterialPageRoute(builder: (_) => _TicketForm(gateway: widget.gateway)),
    );
    if (!mounted || ticket == null) return;
    setState(() => widget.tickets.insert(0, ticket));
    final viewDetails = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _TicketConfirmation(ticket: ticket)),
    );
    if (mounted && viewDetails == true) await _details(ticket);
  }

  Future<void> _details(SupportTicket ticket) async {
    final updated = await Navigator.push<SupportTicket>(
      context,
      MaterialPageRoute(
        builder: (_) => _TicketDetails(ticket: ticket, gateway: widget.gateway),
      ),
    );
    if (!mounted || updated == null) return;
    final index = widget.tickets.indexOf(ticket);
    if (index >= 0) setState(() => widget.tickets[index] = updated);
  }

  @override
  Widget build(BuildContext context) {
    final tickets =
        widget.tickets
            .where(
              (ticket) =>
                  _filter == null ||
                  (!ticket.isDraft && ticket.status == _filter),
            )
            .where(
              (ticket) =>
                  _query.isEmpty ||
                  '${ticket.reference} ${ticket.subject} ${ticket.category}'
                      .toLowerCase()
                      .contains(_query),
            )
            .toList()
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    if (widget.tickets.isEmpty) {
      return Scaffold(
        appBar: const RiderHeaderBar(),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => _refreshable(
              SingleChildScrollView(
                physics: widget.onRefresh == null
                    ? null
                    : const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 34,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Heading(
                        'Support Tickets',
                        'Track and manage your support requests.',
                      ),
                      const SizedBox(height: 35),
                      Image.asset(
                        'assets/brand/support-empty.png',
                        height: 210,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        context.l10n.supportTicketsNoSupportTicketsYet,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 25,
                          color: riderInk,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.l10n.supportTicketsYouHavenTRaisedAny,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: RiderColors.inkSecondary),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _create,
                          icon: const Icon(Icons.add),
                          label: Text(context.l10n.supportTicketsNewTicket),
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
    return Scaffold(
      appBar: const RiderHeaderBar(),
      body: SafeArea(
        child: _refreshable(
          ListView(
            physics: widget.onRefresh == null
                ? null
                : const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              const _Heading(
                'Support Tickets',
                'Track and manage your support requests.',
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 22, 16, 22),
                decoration: BoxDecoration(
                  color: RiderColors.navyDeep,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.headset_mic_outlined,
                                color: Colors.white,
                                size: 30,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  context.l10n.supportTicketsNeedHelp,
                                  style: TextStyle(
                                    fontFamily: 'Boing',
                                    color: Colors.white,
                                    fontSize: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.supportTicketsCreateASupportTicketAnd,
                            style: const TextStyle(color: Color(0xFFD9E4F1), fontSize: 13, height: 1.4),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _create,
                            icon: const Icon(Icons.add),
                            label: Text(context.l10n.supportTicketsNewTicket),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Image.asset(
                        'assets/brand/support-agent.webp',
                        height: 125,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip(null, 'All', widget.tickets.length),
                    for (final status in TicketStatus.values)
                      _filterChip(
                        status,
                        status.label,
                        widget.tickets
                            .where((t) => !t.isDraft && t.status == status)
                            .length,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: context.l10n.supportTicketsSearchTickets,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              if (tickets.isEmpty)
                SizedBox(
                  height: 220,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.support_agent_outlined,
                          size: 60,
                          color: Color(0xFF9AAFC4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _query.isNotEmpty
                              ? 'No matching tickets'
                              : _filter == null
                              ? 'No support tickets yet'
                              : 'No ${_filter!.label.toLowerCase()} tickets',
                          style: const TextStyle(
                            fontFamily: 'Boing',
                            fontSize: 20,
                            color: riderInk,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.l10n.supportTicketsNeedAHandCreateA,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final ticket in tickets) ...[
                  _TicketCard(ticket: ticket, onTap: () => _details(ticket)),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(TicketStatus? status, String label, int count) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text('$label ($count)'),
      selected: _filter == status,
      onSelected: (_) => setState(() => _filter = status),
      selectedColor: RiderColors.navyDeep,
      labelStyle: TextStyle(color: _filter == status ? Colors.white : riderInk),
      showCheckmark: false,
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontFamily: 'Boing',
          fontSize: 30,
          color: riderInk,
        ),
      ),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: RiderColors.inkSecondary)),
    ],
    ),
  );
}

String _date(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = date.toLocal();
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.ticket);
  final SupportTicket ticket;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: ticket.isDraft
          ? const Color(0xFFECEFF2)
          : ticket.status.background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      ticket.isDraft ? 'Not sent' : ticket.status.label,
      style: TextStyle(
        color: ticket.isDraft ? riderInk : ticket.status.color,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onTap});
  final SupportTicket ticket;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: riderBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ticket.subject, style: const TextStyle(fontFamily: 'Boing', fontSize: 17, color: riderInk)),
            const SizedBox(height: 4),
            Text('${ticket.isDraft ? 'Draft' : ticket.reference}  ·  ${ticket.category}  ·  ${_date(ticket.submittedAt)}',
                style: const TextStyle(color: RiderColors.inkMuted, fontSize: 12)),
          ])),
          const SizedBox(width: 8),
          _StatusBadge(ticket),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: RiderColors.inkMuted, size: 20),
        ]),
      ),
    ),
  );
}

class _TicketForm extends StatefulWidget {
  const _TicketForm({this.gateway});
  final SupportTicketGateway? gateway;
  @override
  State<_TicketForm> createState() => _TicketFormState();
}

class _TicketFormState extends State<_TicketForm> {
  final _subject = TextEditingController(),
      _description = TextEditingController();
  String? _category, _error;
  bool _busy = false;
  SupportAttachment? _attachment;
  @override
  void initState() {
    super.initState();
    _subject.addListener(_change);
    _description.addListener(_change);
  }

  void _change() => setState(() {});
  @override
  void dispose() {
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _valid =>
      _category != null &&
      _subject.text.trim().isNotEmpty &&
      _description.text.trim().isNotEmpty;

  Future<void> _pickAttachment() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true,
      );
      if (!mounted || result == null) return;
      final file = result.files.single;
      final ext = file.extension?.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'pdf'}.contains(ext) ||
          file.size > 5 * 1024 * 1024 ||
          file.bytes == null ||
          file.bytes!.isEmpty) {
        setState(
          () => _error = 'Choose a JPG, PNG or PDF file no larger than 5 MB.',
        );
        return;
      }
      setState(() {
        _attachment = SupportAttachment(name: file.name, bytes: file.bytes!);
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the file picker. Please try again.',
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_valid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final gateway = widget.gateway;
      final ticket = gateway == null
          ? SupportTicket(
              reference: '',
              subject: _subject.text.trim(),
              category: _category!,
              submittedAt: now,
              status: TicketStatus.open,
              isDraft: true,
              attachment: _attachment,
              messages: [
                TicketMessage(
                  message: _description.text.trim(),
                  date: now,
                  fromSupport: false,
                ),
              ],
            )
          : _attachment != null && gateway is SupportTicketAttachmentGateway
          ? await gateway.submitWithAttachment(
              subject: _subject.text.trim(),
              category: _category!,
              description: _description.text.trim(),
              attachment: _attachment!,
            )
          : _attachment != null
          ? throw UnsupportedError(
              'Attachments are not supported by this service.',
            )
          : await gateway.submit(
              subject: _subject.text.trim(),
              category: _category!,
              description: _description.text.trim(),
            );
      if (mounted) Navigator.pop(context, ticket);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => _TicketError(
              attachmentUnsupported:
                  _attachment != null &&
                  widget.gateway is! SupportTicketAttachmentGateway,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RiderPageHeader(
              title: context.l10n.supportTicketsCreateNewTicket,
              subtitle: context.l10n.supportTicketsTellUsWhatSGoing,
              horizontalInset: 18,
              onBack: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: RiderColors.accentSoft3,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.headset_mic_outlined, color: riderInk, size: 32),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.supportTicketsNeedAssistance,
                          style: TextStyle(
                            fontFamily: 'Boing',
                            color: riderInk,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          context.l10n.supportTicketsLogAnIssueAskA,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(context.l10n.supportTicketsTicketSubject),
            const SizedBox(height: 8),
            TextField(
              controller: _subject,
              maxLength: 100,
              enabled: !_busy,
              decoration: InputDecoration(
                hintText: context.l10n.supportTicketsEGPayoutNotReceived,
              ),
            ),
            const SizedBox(height: 12),
            Text(context.l10n.supportTicketsCategory),
            const SizedBox(height: 8),
            RiderDropdown<String>(
              value: _category,
              label: context.l10n.supportTicketsCategory2,
              hint: context.l10n.supportTicketsSelectACategory,
              options:
                  const [
                        'Earnings & Payouts',
                        'Delivery',
                        'Account',
                        'App Bug',
                        'Other',
                      ]
                      .map(
                        (category) => RiderDropdownOption(
                          value: category,
                          label: category,
                        ),
                      )
                      .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _category = value),
            ),
            const SizedBox(height: 18),
            Text(context.l10n.supportTicketsMessageDetails),
            const SizedBox(height: 8),
            TextField(
              controller: _description,
              maxLength: 500,
              minLines: 5,
              maxLines: 8,
              enabled: !_busy,
              decoration: InputDecoration(
                hintText: context.l10n.supportTicketsPleaseProvideAsMuchDetail,
              ),
            ),
            const SizedBox(height: 12),
            Text(context.l10n.supportTicketsAttachmentOptional),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickAttachment,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _attachment?.name ?? 'Add attachment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      context.l10n.supportTicketsJpgPngOrPdfUp,
                      style: TextStyle(fontSize: 12, fontFamily: 'Poppins'),
                    ),
                  ],
                ),
              ),
            ),
            if (_attachment != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _attachment = null),
                  child: Text(context.l10n.supportTicketsRemoveAttachment),
                ),
              ),
            if (widget.gateway == null)
              Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  context.l10n.supportTicketsYourTicketWillBeSaved,
                  style: TextStyle(color: RiderColors.inkMuted),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: RiderInlineNotice(message: _error!),
              ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _valid && !_busy ? _submit : null,
                child: Text(
                  _busy
                      ? 'Please wait…'
                      : widget.gateway == null
                      ? 'Save Ticket'
                      : 'Submit Ticket',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TicketConfirmation extends StatelessWidget {
  const _TicketConfirmation({required this.ticket});
  final SupportTicket ticket;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(backgroundColor: riderSurface),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              ticket.isDraft ? Icons.save_outlined : Icons.check_circle_outline,
              color: riderAccent,
              size: 74,
            ),
            const SizedBox(height: 18),
            Text(
              ticket.isDraft ? 'Ticket saved' : 'Ticket Submitted',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Boing',
                color: riderInk,
                fontSize: 28,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              ticket.isDraft
                  ? 'Your ticket is saved for this session and has not been sent to support.'
                  : 'Your request has been submitted. Reference: ${ticket.reference}',
              textAlign: TextAlign.center,
            ),
            if (!ticket.isDraft) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: riderBorder),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      ticket.reference,
                      style: const TextStyle(
                        fontFamily: 'Boing',
                        fontSize: 20,
                        color: riderInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(ticket.subject, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    _StatusBadge(ticket),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 26),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l10n.supportTicketsViewTicketDetails),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.supportTicketsBackToTickets),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TicketError extends StatelessWidget {
  const _TicketError({required this.attachmentUnsupported});
  final bool attachmentUnsupported;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(backgroundColor: riderSurface),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 70),
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFC9362D),
              size: 80,
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.supportTicketsCouldnTSubmitTicket,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Boing',
                color: riderInk,
                fontSize: 27,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              attachmentUnsupported
                  ? 'Attachments are not supported by the connected service. Remove the attachment and try again.'
                  : 'We couldn’t submit your request. Your details are still here; please check your connection and try again.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.supportTicketsReturnToTicket),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TicketDetails extends StatefulWidget {
  const _TicketDetails({required this.ticket, this.gateway});
  final SupportTicket ticket;
  final SupportTicketGateway? gateway;
  @override
  State<_TicketDetails> createState() => _TicketDetailsState();
}

class _TicketDetailsState extends State<_TicketDetails> {
  late SupportTicket _ticket;
  final _message = TextEditingController();
  bool _busy = false, _changed = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _ticket = widget.ticket;
    _message.addListener(_change);
  }

  void _change() => setState(() {});
  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _reply() async {
    if (_busy ||
        _message.text.trim().isEmpty ||
        widget.gateway == null ||
        _ticket.isDraft) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.gateway!.reply(_ticket, _message.text.trim());
      if (mounted) {
        setState(() {
          _ticket = result;
          _changed = true;
        });
        _message.clear();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not send your message. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_changed,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) Navigator.pop(context, _ticket);
    },
    child: Scaffold(
      backgroundColor: riderSurface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  RiderHeaderControls(onBack: () => Navigator.pop(context, _changed ? _ticket : null)),
                  const SizedBox(height: 6),
                  Text(context.l10n.supportTicketsTicketDetails,
                      style: const TextStyle(fontFamily: 'Boing', fontSize: 26, color: riderInk)),
                  const SizedBox(height: 16),
                  _summary(),
                  if (_ticket.attachment != null) ...[
                    const SizedBox(height: 14),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(side: const BorderSide(color: riderBorder), borderRadius: BorderRadius.circular(14)),
                      leading: const Icon(Icons.attach_file, color: riderAccent),
                      title: Text(context.l10n.supportTicketsAttachment),
                      subtitle: Text(_ticket.attachment!.name),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    context.l10n.supportTicketsConversation,
                    style: TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 20,
                      color: riderInk,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_ticket.messages.isEmpty) Text(context.l10n.supportTicketsNoMessagesYet,
                      style: const TextStyle(color: RiderColors.inkMuted)),
                  for (final message in _ticket.messages)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: message.fromSupport ? const Color(0xFFF2F6FA) : const Color(0xFFFFF6EF),
                        border: Border.all(color: riderBorder),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.fromSupport ? 'Support' : 'You',
                            style: const TextStyle(
                              fontFamily: 'Boing',
                              color: riderInk,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(message.message, style: const TextStyle(color: riderInk, height: 1.4)),
                          const SizedBox(height: 5),
                          Text(
                            _date(message.date),
                            style: const TextStyle(
                              color: RiderColors.inkMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    context.l10n.supportTicketsStatusHistory,
                    style: TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 20,
                      color: riderInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_ticket.history.isEmpty)
                    Text(
                      _ticket.isDraft
                          ? 'Not sent to support.'
                          : 'No status history available.',
                      style: const TextStyle(color: RiderColors.inkMuted),
                    ),
                  for (final event in _ticket.history)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                        Icons.circle,
                        size: 12,
                        color: event.status.color,
                      ),
                      title: Text(event.status.label),
                      subtitle: Text(_date(event.date)),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: RiderInlineNotice(message: _error!),
              ),
            if (widget.gateway == null || _ticket.isDraft)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Text(
                  context.l10n.supportTicketsMessagingIsAvailableOnceSupport,
                  style: TextStyle(color: RiderColors.inkMuted),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: riderBorder))),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _message,
                        enabled: !_busy,
                        decoration: InputDecoration(
                          hintText: context.l10n.supportTicketsWriteAMessage,
                          filled: true,
                          fillColor: riderSurface,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: !_busy && _message.text.trim().isNotEmpty
                          ? _reply
                          : null,
                      style: IconButton.styleFrom(backgroundColor: riderInk, foregroundColor: Colors.white),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send_rounded),
                      tooltip: context.l10n.commonSendMessage,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _summary() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: RiderColors.surfaceWarm,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_ticket.subject, style: const TextStyle(fontFamily: 'Boing', fontSize: 18, color: riderInk)),
        const SizedBox(height: 4),
        Text('${_ticket.isDraft ? 'Draft' : _ticket.reference}  ·  ${_ticket.category}  ·  ${_date(_ticket.submittedAt)}',
            style: const TextStyle(color: RiderColors.inkMuted, fontSize: 12)),
      ])),
      const SizedBox(width: 10),
      _StatusBadge(_ticket),
    ]),
  );
}
