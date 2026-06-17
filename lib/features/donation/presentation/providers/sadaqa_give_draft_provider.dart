import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Draft from [SadaqaGiveScreen]: amount + recurring preference before org selection.
class SadaqaGiveDraft {
  const SadaqaGiveDraft({required this.amount, required this.isRecurring});

  final double amount;
  final bool isRecurring;
}

final sadaqaGiveDraftProvider = StateProvider<SadaqaGiveDraft?>((ref) => null);
