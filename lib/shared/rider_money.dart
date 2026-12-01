String riderCurrencySymbol(String currency) => switch (currency.toUpperCase()) {
  'GHS' => 'GH₵',
  'NGN' => '₦',
  _ => '$currency ',
};
