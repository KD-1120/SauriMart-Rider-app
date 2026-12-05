import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';
import 'rider_policy_gateway.dart';
import '../../l10n/l10n.dart';

class RiderPolicies extends StatefulWidget {
  const RiderPolicies({
    super.key,
    required this.gateway,
    required this.country,
    this.authenticated = true,
  });
  final PolicyGateway gateway;
  final String country;
  final bool authenticated;
  @override
  State<RiderPolicies> createState() => _RiderPoliciesState();
}

class _PolicyData {
  const _PolicyData(this.policies, this.status);
  final List<RiderPolicy> policies;
  final RiderPolicyStatus? status;
}

class _RiderPoliciesState extends State<RiderPolicies> {
  late Future<_PolicyData> _data;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _data = _load();
  }

  Future<_PolicyData> _load() async {
    if (!RegExp(r'^[A-Za-z]{2}$').hasMatch(widget.country)) {
      throw StateError('Country unavailable');
    }
    final policies = await widget.gateway.list(widget.country);
    final status = widget.authenticated ? await widget.gateway.status() : null;
    return _PolicyData(policies, status);
  }

  Future<void> _open(RiderPolicy policy, RiderPolicy? requirement) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _PolicyDocument(
          gateway: widget.gateway,
          country: widget.country,
          policy: policy,
          canAccept: requirement != null && requirement.acceptedAt == null,
        ),
      ),
    );
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: FutureBuilder<_PolicyData>(
            future: _data,
            builder: (context, snapshot) => ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
              children: [
                RiderPageHeader(
                  title: context.l10n.policiesTermsPolicies,
                  subtitle: context.l10n.policiesReviewYourCurrentPoliciesAnd,
                  horizontalInset: 18,
                  onBack: () => Navigator.maybePop(context),
                ),
                const SizedBox(height: 22),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (snapshot.hasError) ...[
                  Text(
                    context.l10n.policiesCouldNotLoadPoliciesCheck,
                  ),
                  TextButton(
                    onPressed: () => setState(_reload),
                    child: Text(context.l10n.commonRetry),
                  ),
                ] else if (snapshot.data!.policies.isEmpty)
                  Text(context.l10n.policiesNoPoliciesAreCurrentlyAvailable)
                else
                  for (final policy in snapshot.data!.policies)
                    Builder(
                      builder: (context) {
                        final matches =
                            snapshot.data!.status?.requirements.where(
                              (p) => p.id == policy.id,
                            ) ??
                            <RiderPolicy>[];
                        final requirement = matches.isEmpty
                            ? null
                            : matches.first;
                        final deadline = requirement?.deadline?.toLocal();
                        final state = requirement == null
                            ? 'View policy'
                            : requirement.acceptedAt != null
                            ? 'Accepted ${MaterialLocalizations.of(context).formatMediumDate(requirement.acceptedAt!.toLocal())}'
                            : requirement.overdue
                            ? 'Acceptance overdue'
                            : deadline == null
                            ? 'Acceptance pending'
                            : 'Accept by ${MaterialLocalizations.of(context).formatMediumDate(deadline)}';
                        return Card(
                          child: ListTile(
                            title: Text(policy.title),
                            subtitle: Text(
                              context.l10n.policiesVersion(policy.version, state),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(policy, requirement),
                          ),
                        );
                      },
                    ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PolicyDocument extends StatefulWidget {
  const _PolicyDocument({
    required this.gateway,
    required this.country,
    required this.policy,
    required this.canAccept,
  });
  final PolicyGateway gateway;
  final String country;
  final RiderPolicy policy;
  final bool canAccept;
  @override
  State<_PolicyDocument> createState() => _PolicyDocumentState();
}

class _PolicyDocumentState extends State<_PolicyDocument> {
  late Future<RiderPolicy> _document;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _document = widget.gateway.version(widget.country, widget.policy);
  }

  Future<void> _accept(RiderPolicy document) async {
    if (_busy || document.id != widget.policy.id) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.gateway.accept(document.id);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not record acceptance. The policy may have changed. Go back and refresh, then review it again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: FutureBuilder<RiderPolicy>(
            future: _document,
            builder: (context, snapshot) => ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
              children: [
                RiderPageHeader(
                  title: widget.policy.title,
                  subtitle: context.l10n.policiesVersion2(widget.policy.version),
                  horizontalInset: 18,
                  onBack: () => Navigator.maybePop(context),
                ),
                const SizedBox(height: 22),
                if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (snapshot.hasError ||
                    snapshot.data?.markdown == null ||
                    snapshot.data?.id != widget.policy.id) ...[
                  Text(
                    context.l10n.policiesCouldNotLoadThisPolicy,
                  ),
                  TextButton(
                    onPressed: () => setState(
                      () => _document = widget.gateway.version(
                        widget.country,
                        widget.policy,
                      ),
                    ),
                    child: Text(context.l10n.commonRetry),
                  ),
                ] else ...[
                  _SafePolicyMarkdown(snapshot.data!.markdown!),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  if (widget.canAccept) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : () => _accept(snapshot.data!),
                      child: Text(_busy ? 'Saving…' : 'Accept policy'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Restricted Markdown: headings, paragraphs, lists, emphasis and HTTP(S) links.
/// HTML is shown as text and embedded images are never loaded.
class _SafePolicyMarkdown extends StatelessWidget {
  const _SafePolicyMarkdown(this.source);
  final String source;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final line in source.split('\n')) _line(context, line)],
  );
  Widget _line(BuildContext context, String line) {
    final heading = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
    final list = RegExp(r'^\s*[-*+]\s+(.+)$').firstMatch(line);
    final value =
        heading?.group(2) ?? (list == null ? line : '• ${list.group(1)}');
    final spans = <InlineSpan>[];
    final tokens = RegExp(
      r'!?\[([^\]]+)\]\(([^)]+)\)|\*\*([^*]+)\*\*|\*([^*]+)\*',
    );
    var offset = 0;
    for (final match in tokens.allMatches(value)) {
      spans.add(TextSpan(text: value.substring(offset, match.start)));
      final uri = Uri.tryParse(match.group(2) ?? '');
      if (match.group(1) != null &&
          !match.group(0)!.startsWith('!') &&
          uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: InkWell(
              onTap: () => launchUrl(uri, mode: LaunchMode.externalApplication),
              child: Text(
                match.group(1)!,
                style: const TextStyle(
                  color: riderAccentText,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        );
      } else if (match.group(3) != null || match.group(4) != null) {
        spans.add(
          TextSpan(
            text: match.group(3) ?? match.group(4),
            style: TextStyle(
              fontWeight: match.group(3) != null ? FontWeight.bold : null,
              fontStyle: match.group(4) != null ? FontStyle.italic : null,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: match.group(1) ?? match.group(0)));
      }
      offset = match.end;
    }
    spans.add(TextSpan(text: value.substring(offset)));
    return Padding(
      padding: EdgeInsets.only(bottom: line.isEmpty ? 8 : 5),
      child: Text.rich(
        TextSpan(
          children: spans,
          style: TextStyle(
            color: riderInk,
            height: 1.5,
            fontSize: heading == null ? 15 : 20,
            fontWeight: heading == null ? FontWeight.normal : FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
