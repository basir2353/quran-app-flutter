/// Default ISO currency for user-facing amounts (Ethiopian Birr).
const String kAppDefaultCurrency = 'ETB';

/// Formats a monetary amount for UI. [currency] is an ISO 4217 code.
String formatAppMoney(double n, String currency) {
  final c = currency.trim().toUpperCase();
  switch (c) {
    case 'ETB':
      final whole = n == n.roundToDouble();
      final s = whole ? n.toInt().toString() : n.toStringAsFixed(2);
      return 'Br $s';
    case 'GBP':
      final whole = n == n.roundToDouble();
      final s = whole ? n.toInt().toString() : n.toStringAsFixed(2);
      return '£$s';
    case 'USD':
      final whole = n == n.roundToDouble();
      final s = whole ? n.toInt().toString() : n.toStringAsFixed(2);
      return '\$$s';
    case 'EUR':
      final whole = n == n.roundToDouble();
      final s = whole ? n.toInt().toString() : n.toStringAsFixed(2);
      return '€$s';
    default:
      return '$c ${n.toStringAsFixed(2)}';
  }
}

/// Compact glyph for inline amounts (e.g. before a number in a list row).
String appCurrencyGlyph(String currency) {
  switch (currency.trim().toUpperCase()) {
    case 'ETB':
      return 'Br';
    case 'GBP':
      return '£';
    case 'USD':
      return r'$';
    case 'EUR':
      return '€';
    default:
      return currency.trim().toUpperCase();
  }
}
