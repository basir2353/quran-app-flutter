import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/domain/entities/name_item.dart';

const String _asmaAssetPath = 'assets/data/asma_ul_husna.json';
const String _rasulAssetPath = 'assets/data/names_of_rasul.json';

/// Loads a list of names from a JSON asset.
/// JSON format: [ {"index": 1, "arabic": "...", "transliteration": "...", "meaning": "..."}, ... ]
Future<List<NameItem>> _loadNamesFromAsset(String assetPath) async {
  final raw = await rootBundle.loadString(assetPath);
  final list = json.decode(raw) as List<dynamic>;
  return list.map((e) => NameItem.fromJson(e as Map<String, dynamic>)).toList();
}

/// Provider for 99 Names of Allah (Asma'ul Husna).
final asmaUlHusnaProvider = FutureProvider<List<NameItem>>((ref) {
  return _loadNamesFromAsset(_asmaAssetPath);
});

/// Provider for names of Rasul (Prophet Muhammad ﷺ).
final namesOfRasulProvider = FutureProvider<List<NameItem>>((ref) {
  return _loadNamesFromAsset(_rasulAssetPath);
});
