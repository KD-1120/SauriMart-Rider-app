import '../../services/rider_services.dart';

enum PayoutType { mobileMoney, bank }

/// Only the masked account identifier should be returned by the backend.
class PayoutMethod {
  const PayoutMethod({
    required this.type,
    required this.institution,
    required this.maskedAccount,
    required this.holderName,
  });
  final PayoutType type;
  final String institution;
  final String maskedAccount;
  final String holderName;
}

/// Payout details the rider submits. SauriMart pays out from its own ledger
/// through the main SauriMart API, so the app does not look the account up
/// or confirm it with a provider: delivery-service stores the details for
/// review and shares them with that API.
class PayoutSubmission {
  const PayoutSubmission({
    required this.type,
    required this.institution,
    required this.institutionCode,
    required this.accountNumber,
    required this.accountName,
  });
  final PayoutType type;

  /// Network or bank name, and its code from `GET /rider/payout-banks`.
  final String institution;
  final String institutionCode;

  /// Mobile Money number in international form, or the bank account number.
  final String accountNumber;
  final String accountName;
}

/// A Mobile Money network or bank the payout service supports.
class PayoutInstitution {
  const PayoutInstitution({required this.code, required this.name});
  final String code;
  final String name;
}

enum PayoutReviewStatus { pending, approved, rejected, superseded }

/// The latest submission and what happened to it.
class PayoutReview {
  const PayoutReview({required this.status, required this.label, this.reason});
  final PayoutReviewStatus status;
  final String label;
  final String? reason;

  static PayoutReview? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final status = switch (raw['status']) {
      'PENDING' => PayoutReviewStatus.pending,
      'APPROVED' => PayoutReviewStatus.approved,
      'REJECTED' => PayoutReviewStatus.rejected,
      'SUPERSEDED' => PayoutReviewStatus.superseded,
      _ => null,
    };
    final label = raw['label'];
    if (status == null || label is! String) return null;
    final reason = raw['review_reason'];
    return PayoutReview(
      status: status,
      label: label,
      reason: reason is String && reason.trim().isNotEmpty ? reason.trim() : null,
    );
  }
}

/// The rider's active payout method, if any, and the latest submission.
class PayoutStatus {
  const PayoutStatus({this.method, this.review});
  final PayoutMethod? method;
  final PayoutReview? review;
}

abstract class PayoutGateway {
  /// Networks (Mobile Money) or banks the payout service supports.
  Future<List<PayoutInstitution>> institutions(PayoutType type);

  /// Submits details for review. The active method doesn't change until
  /// they are approved.
  Future<PayoutReview> submit(PayoutSubmission submission);

  Future<PayoutStatus> status();
}

/// `/rider/payout-banks` and `/rider/payout-methods` on delivery-service.
class ServerPayoutGateway implements PayoutGateway {
  ServerPayoutGateway(this.session);
  final RiderSession session;

  @override
  Future<List<PayoutInstitution>> institutions(PayoutType type) async {
    final response = await session.get(
      '/rider/payout-banks?account_type=${type == PayoutType.bank ? 'bank' : 'mobile_money'}',
    );
    final rows = response is Map ? response['banks'] : null;
    if (rows is! List) throw const FormatException('Invalid bank list');
    final seen = <String>{};
    final result = <PayoutInstitution>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final code = row['code']?.toString().trim() ?? '';
      final name = row['name']?.toString().trim() ?? '';
      if (code.isNotEmpty && name.isNotEmpty && seen.add(code)) {
        result.add(PayoutInstitution(code: code, name: name));
      }
    }
    return result..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<PayoutReview> submit(PayoutSubmission s) async {
    final mobile = s.type == PayoutType.mobileMoney;
    final response = await session.post('/rider/payout-methods', {
      'type': mobile ? 'mobile_money' : 'bank_account',
      'bank_code': s.institutionCode,
      'account_name': s.accountName,
      if (mobile) ...{'provider': s.institution, 'phone': s.accountNumber}
      else ...{'bank_name': s.institution, 'account_number': s.accountNumber},
    });
    final review = PayoutReview.fromJson(response is Map ? response['review'] : null);
    if (review == null) throw const FormatException('Invalid payout review');
    return review;
  }

  @override
  Future<PayoutStatus> status() async {
    final response = await session.get('/rider/payout-methods');
    if (response is! Map) throw const FormatException('Invalid payout status');
    return PayoutStatus(
      method: response['payout_method_verified'] == true
          ? payoutMethodFromLabel(response['payout_method_type'], response['payout_method_label'])
          : null,
      review: PayoutReview.fromJson(response['review']),
    );
  }
}

/// The active method from the service's stored label, e.g.
/// "MTN MoMo •••• 1652". Null when there isn't one.
PayoutMethod? payoutMethodFromLabel(Object? type, Object? label) {
  if (label is! String || label.trim().isEmpty) return null;
  final parts = label.split('••••');
  return PayoutMethod(
    type: type == 'bank_account' ? PayoutType.bank : PayoutType.mobileMoney,
    institution: parts.first.trim(),
    maskedAccount: displayMaskedPayoutAccount(label),
    holderName: '',
  );
}

String maskPayoutAccount(String? account) {
  final digits = account?.replaceAll(RegExp(r'\D'), '') ?? '';
  if (digits.isEmpty) return 'Not added';
  if (digits.length <= 4) return '••••';
  return '•••• ${digits.substring(digits.length - 4)}';
}

/// Safely displays either a full account identifier or an already masked one.
String displayMaskedPayoutAccount(String? account) {
  final text = account?.trim() ?? '';
  final digits = text.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return 'Not added';
  if (digits.length > 4) return '•••• ${digits.substring(digits.length - 4)}';
  if (digits.length == 4 && RegExp(r'[^\d\s+()-]').hasMatch(text)) {
    return '•••• $digits';
  }
  return '••••';
}
