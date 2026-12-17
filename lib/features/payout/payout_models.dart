import '../../services/rider_services.dart';

/// The rail an approved account is paid over. Payout methods are configured
/// per country in delivery-service; each one pays over one of these.
enum PayoutType { mobileMoney, bank }

PayoutType payoutTypeFromRail(Object? rail) => rail == 'bank_account' ? PayoutType.bank : PayoutType.mobileMoney;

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

/// A Mobile Money network or bank a method offers.
class PayoutInstitution {
  const PayoutInstitution({required this.code, required this.name});
  final String code;
  final String name;
}

enum PayoutFieldKeyboard { phone, number, text, name }

/// One detail a payout method collects, from `GET /rider/payout-config`.
/// The service applies the same rules when the details are submitted.
class PayoutFieldConfig {
  const PayoutFieldConfig({
    required this.key,
    required this.label,
    required this.keyboard,
    this.required = true,
    this.hint,
    this.minLength,
    this.maxLength,
    this.pattern,
    this.icon,
  });
  final String key, label;
  final String? hint;
  final PayoutFieldKeyboard keyboard;
  final bool required;

  /// Length of the normalised value: national digits for phones, digits for
  /// numbers, characters for text.
  final int? minLength, maxLength;
  final String? pattern;

  /// `phone`, `bank`, `person` or `number`; null shows no icon.
  final String? icon;

  static PayoutFieldConfig? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['key'], label = raw['label'];
    final keyboard = PayoutFieldKeyboard.values.where((k) => k.name == raw['keyboard']).firstOrNull;
    if (key is! String || key.isEmpty || label is! String || label.isEmpty || keyboard == null) return null;
    final pattern = raw['pattern'];
    return PayoutFieldConfig(
      key: key,
      label: label,
      keyboard: keyboard,
      required: raw['required'] != false,
      hint: raw['hint'] is String ? raw['hint'] as String : null,
      minLength: raw['min_length'] is int ? raw['min_length'] as int : null,
      maxLength: raw['max_length'] is int ? raw['max_length'] as int : null,
      pattern: pattern is String && pattern.isNotEmpty ? pattern : null,
      icon: raw['icon'] is String ? raw['icon'] as String : null,
    );
  }

  /// The value as the service measures it: national digits for a phone
  /// (without [dialCode] or a leading 0), digits for a number, tidy text.
  String measured(String input, {String? dialCode}) {
    switch (keyboard) {
      case PayoutFieldKeyboard.phone:
        var digits = input.replaceAll(RegExp(r'\D'), '');
        final dial = dialCode ?? '';
        final rest = digits.length - dial.length;
        if (dial.isNotEmpty && digits.startsWith(dial) && rest <= (maxLength ?? 15) && rest >= (minLength ?? 1)) {
          digits = digits.substring(dial.length);
        } else if (digits.startsWith('0')) {
          digits = digits.substring(1);
        }
        return digits;
      case PayoutFieldKeyboard.number:
        return input.replaceAll(RegExp(r'\D'), '');
      case PayoutFieldKeyboard.text:
      case PayoutFieldKeyboard.name:
        return input.trim().replaceAll(RegExp(r'\s+'), ' ');
    }
  }

  /// Whether [input] passes this field's rules.
  bool accepts(String input, {String? dialCode}) {
    final value = measured(input, dialCode: dialCode);
    if (value.isEmpty) return !required;
    if (minLength != null && value.length < minLength!) return false;
    if (maxLength != null && value.length > maxLength!) return false;
    if (pattern != null) {
      try {
        if (!RegExp('^(?:$pattern)\$').hasMatch(value)) return false;
      } on FormatException {
        return true; // The service checks it too.
      }
    }
    return true;
  }
}

/// A payout method riders in this country can choose, and what it needs.
class PayoutMethodConfig {
  const PayoutMethodConfig({
    required this.id,
    required this.label,
    required this.icon,
    required this.type,
    required this.institutionLabel,
    required this.institutionHint,
    required this.fields,
    this.description,
    this.dialCode,
    this.institutions,
    this.help,
  });
  final String id, label, icon;
  final String? description, dialCode, help;
  final PayoutType type;
  final String institutionLabel, institutionHint;

  /// A fixed list shipped with the config; null means load it from
  /// `/rider/payout-banks`.
  final List<PayoutInstitution>? institutions;
  final List<PayoutFieldConfig> fields;

  static PayoutMethodConfig? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], label = raw['label'], institution = raw['institution'];
    if (id is! String || id.isEmpty || label is! String || label.isEmpty || institution is! Map) return null;
    final fields = [
      for (final f in raw['fields'] is List ? raw['fields'] as List : const []) ?PayoutFieldConfig.fromJson(f),
    ];
    // The service always sends both; without them the method can't be saved.
    if (!fields.any((f) => f.key == 'account_number') || !fields.any((f) => f.key == 'account_name')) return null;
    final options = institution['options'];
    return PayoutMethodConfig(
      id: id,
      label: label,
      icon: raw['icon'] is String ? raw['icon'] as String : 'bank',
      type: payoutTypeFromRail(raw['rail']),
      description: raw['description'] is String ? raw['description'] as String : null,
      dialCode: raw['dial_code'] is String ? raw['dial_code'] as String : null,
      help: raw['help'] is String ? raw['help'] as String : null,
      institutionLabel: institution['label'] is String ? institution['label'] as String : 'Provider',
      institutionHint: institution['hint'] is String ? institution['hint'] as String : 'Select an option',
      institutions: institution['source'] == 'static' && options is List ? _institutions(options) : null,
      fields: fields,
    );
  }
}

/// Unique, named entries from a provider list, sorted by name.
List<PayoutInstitution> _institutions(List<dynamic> rows) {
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
  /// The payout methods for the rider's country, in display order.
  Future<List<PayoutMethodConfig>> methods();

  /// Networks or banks for [method].
  Future<List<PayoutInstitution>> institutions(PayoutMethodConfig method);

  /// Submits details for review. The active method doesn't change until
  /// they are approved. [values] maps each configured field key to its input;
  /// the service normalises and checks them.
  Future<PayoutReview> submit(PayoutMethodConfig method, PayoutInstitution institution, Map<String, String> values);

  Future<PayoutStatus> status();
}

/// `/rider/payout-config`, `/rider/payout-banks` and `/rider/payout-methods`
/// on delivery-service. SauriMart pays out from its own ledger through the
/// main SauriMart API, so the app doesn't look the account up: the service
/// stores the details for review.
class ServerPayoutGateway implements PayoutGateway {
  ServerPayoutGateway(this.session);
  final RiderSession session;

  @override
  Future<List<PayoutMethodConfig>> methods() async {
    final response = await session.get('/rider/payout-config');
    final rows = response is Map ? response['methods'] : null;
    if (rows is! List) throw const FormatException('Invalid payout configuration');
    return [for (final row in rows) ?PayoutMethodConfig.fromJson(row)];
  }

  @override
  Future<List<PayoutInstitution>> institutions(PayoutMethodConfig method) async {
    final fixed = method.institutions;
    if (fixed != null) return fixed;
    final response = await session.get('/rider/payout-banks?method=${Uri.encodeQueryComponent(method.id)}');
    final rows = response is Map ? response['banks'] : null;
    if (rows is! List) throw const FormatException('Invalid bank list');
    return _institutions(rows);
  }

  @override
  Future<PayoutReview> submit(PayoutMethodConfig method, PayoutInstitution institution, Map<String, String> values) async {
    final response = await session.post('/rider/payout-methods', {
      'method': method.id,
      'institution_code': institution.code,
      'institution_name': institution.name,
      'fields': values,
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
    type: payoutTypeFromRail(type),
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
