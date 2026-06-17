import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Simple model holding per-tola prices for gold and silver in a given currency.
class MetalPrices {
  const MetalPrices({
    required this.goldPricePerTola,
    required this.silverPricePerTola,
  });

  final double goldPricePerTola;
  final double silverPricePerTola;
}

// 1 troy oz = 31.1034768 g, 1 tola = 11.6638038 g → 1 tola = (11.6638038/31.1034768) troy oz
const double _tolaPerTroyOz = 11.6638038 / 31.1034768;

/// Single API: MoneyConvert – free, no key, 182+ currencies + gold (XAU) and silver (XAG).
/// https://moneyconvert.net/api/ – updated every 5 minutes.
const String _moneyConvertUrl = 'https://cdn.moneyconvert.net/api/latest.json';

final _metalPriceDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
});

double _parseNum(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

/// Fetches USD-based rates from MoneyConvert (currencies + XAU, XAG).
/// rates[XAU] = oz of gold per 1 USD → 1 oz gold = 1/rates[XAU] USD.
/// rates[currency] = units per 1 USD (e.g. rates[PKR] = 279).
final _moneyConvertRatesProvider =
    FutureProvider.autoDispose<Map<String, double>>((ref) async {
      final dio = ref.watch(_metalPriceDioProvider);
      final res = await dio.get(_moneyConvertUrl);
      final data = res.data as Map<String, dynamic>?;
      if (data == null) throw Exception('No data');
      final rates = data['rates'];
      if (rates is! Map) throw Exception('No rates');
      return Map<String, double>.from(
        rates.map((k, v) => MapEntry(k.toString(), _parseNum(v))),
      );
    });

/// Live metal prices (gold & silver) per tola in the given currency.
/// Uses a single API: MoneyConvert (no key, free, includes XAU/XAG and all currencies).
final metalPricesProvider = FutureProvider.autoDispose
    .family<MetalPrices?, String>((ref, currency) async {
      final currencyUpper = currency.toUpperCase();
      try {
        final rates = await ref.watch(_moneyConvertRatesProvider.future);
        final xau = rates['XAU'];
        final xag = rates['XAG'];
        final rate = rates[currencyUpper] ?? rates[currency];
        if (xau == null ||
            xag == null ||
            rate == null ||
            xau <= 0 ||
            xag <= 0 ||
            rate <= 0) {
          return null;
        }
        // 1 USD = xau oz gold  =>  1 oz gold = 1/xau USD  =>  price per tola in target currency:
        // (1/xau) * rate * _tolaPerTroyOz
        final goldPerTola = (1 / xau) * rate * _tolaPerTroyOz;
        final silverPerTola = (1 / xag) * rate * _tolaPerTroyOz;

        return MetalPrices(
          goldPricePerTola: goldPerTola,
          silverPricePerTola: silverPerTola,
        );
      } catch (_) {
        return null;
      }
    });
