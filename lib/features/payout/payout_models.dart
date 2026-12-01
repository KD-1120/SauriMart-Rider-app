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

class PayoutDraft {
  const PayoutDraft({
    required this.type,
    required this.institution,
    required this.accountNumber,
    this.bankCode,
  });
  final PayoutType type;
  final String institution;
  final String accountNumber;
  final String? bankCode;
}

/// Returned only after the payment provider confirms the account-holder name.
class PayoutAccountMatch {
  const PayoutAccountMatch({
    required this.holderName,
    required this.maskedAccount,
    required this.token,
  });
  final String holderName;
  final String maskedAccount;
  final String token;
}

class PayoutChallenge {
  const PayoutChallenge({required this.token, this.codeLength});
  final String token;
  final int? codeLength;
}

/// Implement this boundary using the backend/payment provider. Tokens are opaque.
abstract class PayoutGateway {
  /// Resolve the account without changing the active payout method.
  Future<PayoutAccountMatch> lookupAccount(PayoutDraft draft);

  /// Send an authorization code bound to this confirmed account.
  Future<PayoutChallenge> requestOtp(PayoutAccountMatch account);

  /// Verify the challenge and persist the payout method as one backend operation.
  /// Throw on failure; never replace the active method before verification.
  Future<PayoutMethod> verifyOtp(PayoutChallenge challenge, String code);
}

/// Implement when the backend can confirm and save a resolved account.
abstract class PayoutConfirmationGateway implements PayoutGateway {
  Future<PayoutMethod> confirmAccount(PayoutAccountMatch account);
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
