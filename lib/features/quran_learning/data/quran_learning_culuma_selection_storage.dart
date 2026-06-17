import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class QuranLearningCulumaSelectionStorage {
  static const _selectedCulumaIdsKey = 'quran_learning_selected_culuma_ids';

  Future<List<String>> loadSelectedCulumaIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_selectedCulumaIdsKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final ids = <String>[];
      for (final item in decoded) {
        final id = item?.toString().trim() ?? '';
        if (id.isNotEmpty && !ids.contains(id)) {
          ids.add(id);
        }
      }
      return ids;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveSelectedCulumaIds(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final unique = <String>[];
    for (final item in ids) {
      final id = item.trim();
      if (id.isNotEmpty && !unique.contains(id)) {
        unique.add(id);
      }
    }
    if (unique.isEmpty) {
      await prefs.remove(_selectedCulumaIdsKey);
      return;
    }
    await prefs.setString(_selectedCulumaIdsKey, jsonEncode(unique));
  }
}
