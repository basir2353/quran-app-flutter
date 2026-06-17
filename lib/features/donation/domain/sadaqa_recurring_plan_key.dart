/// Stable key for a Sadaqa recurring "plan" row (matches dedupe logic on Payments).
String sadaqaRecurringPlanKey(Map<String, dynamic> d) {
  final sub = d['subscriptionId']?.toString().trim() ?? '';
  if (sub.isNotEmpty) return 'sub:$sub';
  final amt = _toAmountKey(d['amount']);
  final cyc = d['recurringCycle']?.toString() ?? '';
  return '$cyc|$amt';
}

String _toAmountKey(dynamic v) {
  final n = v is num
      ? v.toDouble()
      : double.tryParse(v?.toString() ?? '0') ?? 0;
  return n.toStringAsFixed(2);
}
