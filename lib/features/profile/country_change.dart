import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../l10n/l10n.dart';

const _muted = Color(0xFF526077);

const countryChangeMarkets = {'GH': 'Ghana', 'NG': 'Nigeria'};

class CountryChangeRequest {
  const CountryChangeRequest({
    required this.id,
    required this.fromCountry,
    required this.toCountry,
    required this.status,
    this.reviewNote,
  });
  final String id, fromCountry, toCountry, status;
  final String? reviewNote;

  bool get pending => status == 'PENDING';

  factory CountryChangeRequest.fromJson(Map<String, dynamic> j) =>
      CountryChangeRequest(
        id: '${j['id']}',
        fromCountry: '${j['from_country']}',
        toCountry: '${j['to_country']}',
        status: '${j['status']}',
        reviewNote: j['review_note'] as String?,
      );
}

abstract class CountryChangeGateway {
  Future<CountryChangeRequest?> current();
  Future<CountryChangeRequest> request(String toCountry, String reason);
  Future<void> cancel();
}

class ServerCountryChangeGateway implements CountryChangeGateway {
  ServerCountryChangeGateway(this.session);
  final RiderSession session;

  @override
  Future<CountryChangeRequest?> current() async {
    final body = await session.get('/rider/country-change');
    final request = body is Map ? body['request'] : null;
    return request is Map<String, dynamic>
        ? CountryChangeRequest.fromJson(request)
        : null;
  }

  @override
  Future<CountryChangeRequest> request(String toCountry, String reason) async {
    final body = await session.post('/rider/country-change', {
      'to_country': toCountry,
      'reason': reason,
    });
    return CountryChangeRequest.fromJson(
      body is Map<String, dynamic> ? body : const {},
    );
  }

  @override
  Future<void> cancel() => session.request('DELETE', '/rider/country-change');
}

/// Asks why the rider is moving; returns the reason or null if cancelled.
Future<String?> askCountryChangeReason(
  BuildContext context,
  String toCountry,
) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(context.l10n.countryChangeMoveTo(countryChangeMarkets[toCountry] ?? toCountry)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Support reviews country changes. Before approval your wallet '
              'balance must be withdrawn, and afterwards you verify your ID '
              'and payout account for the new country.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.l10n.countryChangeWhyAreYouMoving,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: controller.text.trim().length < 10
                ? null
                : () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.l10n.countryChangeSendRequest),
          ),
        ],
      ),
    ),
  );
}

/// Where the rider's country change stands: waiting (with cancel) or not
/// approved (with the reviewer's note). Nothing once approved or withdrawn.
class CountryChangeStatusCard extends StatelessWidget {
  const CountryChangeStatusCard({
    super.key,
    required this.request,
    required this.onCancel,
  });
  final CountryChangeRequest request;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final to = countryChangeMarkets[request.toCountry] ?? request.toCountry;
    final rejected = request.status == 'REJECTED';
    if (!request.pending && !rejected) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: rejected ? const Color(0xFFFFF1F0) : const Color(0xFFF1F4F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rejected ? Icons.info_outline : Icons.schedule_outlined,
            color: riderInk,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rejected
                      ? 'Move to $to not approved'
                      : 'Move to $to waiting for review',
                  style: const TextStyle(
                    color: riderInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  rejected
                      ? (request.reviewNote ?? 'Contact support for details.')
                      : 'We will let you know. Withdraw your wallet balance so it can be approved.',
                  style: const TextStyle(color: _muted),
                ),
                if (request.pending)
                  TextButton(
                    onPressed: onCancel,
                    child: Text(context.l10n.countryChangeWithdrawRequest),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String countryChangeError(Object error) => riderErrorMessage(
  error,
  fallback: 'Could not send your request. Please try again.',
);
