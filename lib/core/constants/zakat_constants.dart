/// Zakat (obligatory alms) calculation constants.
/// Nisab: 7.5 tola gold or 52.5 tola chaandi (silver) or equivalent value in money.
class ZakatConstants {
  ZakatConstants._();

  /// Nisab for gold: 7.5 tola.
  static const double nisabGoldTola = 7.5;

  /// Nisab for silver (chaandi): 52.5 tola.
  static const double nisabSilverTola = 52.5;

  /// Zakat rate on wealth: 2.5% (1/40).
  static const double zakatRate = 0.025;

  /// Default nisab values (value of 7.5 tola gold / 52.5 tola chaandi) per currency.
  /// Approximate; user can edit. Update periodically as gold/silver prices change.
  static const Map<String, double> defaultNisabByCurrency = {
    // Approximate nisab in ETB (live metal prices used when API succeeds).
    'ETB': 330000,
    'USD': 5850,
    'PKR': 1620000,
    'SAR': 22000,
    'AED': 21500,
    'GBP': 4600,
    'EUR': 5400,
    'INR': 485000,
  };
}
