/// LMS course fees are in Ethiopian Birr (ETB).
const double kLmsDefaultEnrollmentFeeEtb = 500;

/// Human-readable course fee (Birr).
String formatLmsCourseFeeEt(double amount) {
  if (amount <= 0) return 'Free';
  final whole = amount == amount.roundToDouble();
  final s = whole ? amount.toInt().toString() : amount.toStringAsFixed(2);
  return 'Br $s';
}
