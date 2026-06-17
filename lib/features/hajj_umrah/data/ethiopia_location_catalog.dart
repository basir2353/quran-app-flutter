import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const String kEthiopiaOtherCityLabel = 'Other (specify below)';

/// Ethiopia regions and cities loaded from [assets/data/ethiopia_regions_cities.json].
/// Call [ensureLoaded] during app startup (see [main.dart]).
class EthiopiaLocationCatalog {
  EthiopiaLocationCatalog._();
  static final EthiopiaLocationCatalog instance = EthiopiaLocationCatalog._();

  Map<String, dynamic>? _data;

  Future<void> ensureLoaded() async {
    if (_data != null) return;
    try {
      final raw = await rootBundle.loadString(
        'assets/data/ethiopia_regions_cities.json',
      );
      _data = json.decode(raw) as Map<String, dynamic>;
      _normalize();
    } catch (e, st) {
      assert(() {
        debugPrint('EthiopiaLocationCatalog: $e\n$st');
        return true;
      }());
      _data = Map<String, dynamic>.from(_fallbackData);
    }
  }

  void _normalize() {
    final ro = _data!['regionsOrdered'] as List<dynamic>?;
    final cbr = _data!['citiesByRegion'] as Map<String, dynamic>?;
    if (ro == null || cbr == null) {
      _data = Map<String, dynamic>.from(_fallbackData);
    }
  }

  static final Map<String, dynamic> _fallbackData = {
    'regionsOrdered': ['Addis Ababa', 'Oromia'],
    'regionCapitals': {'Addis Ababa': 'Addis Ababa', 'Oromia': 'Adama'},
    'citiesByRegion': {
      'Addis Ababa': ['Addis Ababa', kEthiopiaOtherCityLabel],
      'Oromia': ['Adama', kEthiopiaOtherCityLabel],
    },
  };

  List<String> get regionsOrdered =>
      List<String>.from(_data!['regionsOrdered'] as List);

  List<String> citiesForRegion(String region) {
    final cbr = _data!['citiesByRegion'] as Map<String, dynamic>;
    final list = cbr[region] as List<dynamic>?;
    if (list == null) return [kEthiopiaOtherCityLabel];
    return list.cast<String>();
  }

  String defaultCityForRegion(String region) {
    final caps = _data!['regionCapitals'] as Map<String, dynamic>?;
    final cities = citiesForRegion(region);
    final c = caps?[region] as String?;
    if (c != null && cities.contains(c)) return c;
    return cities.firstWhere(
      (x) => x != kEthiopiaOtherCityLabel,
      orElse: () => cities.first,
    );
  }
}

String formatEthiopiaCityRegion(String region, String city) {
  if (city.trim().isEmpty) return region;
  return '$city, $region';
}
