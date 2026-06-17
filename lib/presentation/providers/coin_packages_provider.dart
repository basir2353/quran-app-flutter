import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';

/// Server-driven coin packs for the wallet (same source as admin portal CRUD).
final coinPackagesProvider = FutureProvider.autoDispose<CoinPackagesData>((
  ref,
) async {
  final svc = ref.watch(authServiceProvider);
  final data = await svc.fetchCoinPackages();
  final list = data['packages'] as List? ?? [];
  final packs = list
      .map((e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
      .where((m) => m['id'] != null)
      .toList();
  return CoinPackagesData(
    packages: packs,
    simulatedEnabled: data['simulatedPurchaseEnabled'] == true,
  );
});

class CoinPackagesData {
  const CoinPackagesData({
    required this.packages,
    required this.simulatedEnabled,
  });

  final List<Map<String, dynamic>> packages;
  final bool simulatedEnabled;
}
