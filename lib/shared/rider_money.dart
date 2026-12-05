String riderCurrencySymbol(String currency) => switch (currency.toUpperCase()) {
  'GHS' => 'GH₵',
  'NGN' => '₦',
  _ => '$currency ',
};

/// A minor-unit amount (pesewas, kobo) with its currency symbol.
String formatRiderMinor(int minor, String currency) =>
    '${minor < 0 ? '−' : ''}${riderCurrencySymbol(currency)}${(minor.abs() / 100).toStringAsFixed(2)}';
