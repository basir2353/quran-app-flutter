import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/data/models/dua_model.dart';

abstract class DuaLocalDataSource {
  Future<List<DuaCategoryModel>> getAllCategories();
  Future<List<DuaModel>> getDuasByCategory(int categoryId);
  Future<List<DuaModel>> getDuasByType(int type);
  Future<List<DuaModel>> getAllDuas();
  Future<DuaModel?> getDuaById(int id);
  Future<List<DuaModel>> getFavoriteDuas();
  Future<void> toggleFavorite(int duaId);
  Future<bool> isFavorite(int duaId);
  Future<void> initializeDuasData();
  Future<bool> hasDuasData();
}

/// Daily-life category definition: id, name_arabic, name_english, icon, asset path
const List<
  ({
    int id,
    String nameArabic,
    String nameEnglish,
    String icon,
    String assetPath,
  })
>
_dailyLifeCategoryDefs = [
  (
    id: 4,
    nameArabic: 'دعاء السفر',
    nameEnglish: 'Journey / Travel',
    icon: 'travel',
    assetPath: 'assets/data/duas_journey.json',
  ),
  (
    id: 5,
    nameArabic: 'دعاء الطعام والشراب',
    nameEnglish: 'Meal / Eating & Drinking',
    icon: 'food',
    assetPath: 'assets/data/duas_meal.json',
  ),
  (
    id: 6,
    nameArabic: 'أذكار النوم',
    nameEnglish: 'Sleep / Bedtime',
    icon: 'sleep',
    assetPath: 'assets/data/duas_sleep.json',
  ),
  (
    id: 7,
    nameArabic: 'دعاء الخروج من البيت',
    nameEnglish: 'Leaving Home',
    icon: 'door_exit',
    assetPath: 'assets/data/duas_leaving_home.json',
  ),
  (
    id: 8,
    nameArabic: 'دعاء دخول البيت',
    nameEnglish: 'Entering Home',
    icon: 'door_enter',
    assetPath: 'assets/data/duas_entering_home.json',
  ),
  (
    id: 9,
    nameArabic: 'أذكار الوضوء',
    nameEnglish: 'Wudu (Ablution)',
    icon: 'wudu',
    assetPath: 'assets/data/duas_wudu.json',
  ),
  (
    id: 10,
    nameArabic: 'آداب قضاء الحاجة',
    nameEnglish: 'Restroom / Toilet',
    icon: 'misc',
    assetPath: 'assets/data/duas_restroom.json',
  ),
  (
    id: 11,
    nameArabic: 'دعاء دخول المسجد',
    nameEnglish: 'Entering Mosque',
    icon: 'prayer',
    assetPath: 'assets/data/duas_entering_mosque.json',
  ),
  (
    id: 12,
    nameArabic: 'دعاء الخروج من المسجد',
    nameEnglish: 'Leaving Mosque',
    icon: 'prayer',
    assetPath: 'assets/data/duas_leaving_mosque.json',
  ),
];

class DuaLocalDataSourceImpl implements DuaLocalDataSource {
  final DatabaseService _databaseService;

  DuaLocalDataSourceImpl({required DatabaseService databaseService})
    : _databaseService = databaseService;

  @override
  Future<bool> hasDuasData() async {
    try {
      final count = await _databaseService.count('duas');
      return count > 0;
    } catch (e) {
      return false;
    }
  }

  /// Returns true if daily-life categories (e.g. category 4) already exist.
  Future<bool> _hasDailyLifeCategories() async {
    try {
      final results = await _databaseService.query(
        'dua_categories',
        where: 'id = ?',
        whereArgs: [4],
        limit: 1,
      );
      return results.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Inserts daily-life categories 4-12 and their duas from assets. Idempotent if categories already exist.
  Future<void> _insertDailyLifeCategoriesAndDuas() async {
    if (await _hasDailyLifeCategories()) return;
    for (final def in _dailyLifeCategoryDefs) {
      final list = await _loadDuasFromAsset(def.assetPath);
      final category = DuaCategoryModel(
        id: def.id,
        nameArabic: def.nameArabic,
        nameEnglish: def.nameEnglish,
        icon: def.icon,
        duaCount: list.length,
      );
      await _databaseService.insert('dua_categories', category.toJson());
      for (final duaJson in list) {
        final dua = DuaModel.fromRawJson(duaJson, def.id);
        await _databaseService.insert('duas', dua.toJson());
      }
    }
  }

  Future<List<Map<String, dynamic>>> _loadDuasFromAsset(String path) async {
    try {
      final jsonString = await rootBundle.loadString(path);
      final decoded = json.decode(jsonString);
      if (decoded is! List) return [];
      return List<Map<String, dynamic>>.from(
        decoded.map((e) => e as Map<String, dynamic>),
      );
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> initializeDuasData() async {
    try {
      final hasData = await hasDuasData();
      if (!hasData) {
        // Full seed: categories 1-3 and adhkar
        final jsonString = await rootBundle.loadString(
          'assets/data/adhkar.json',
        );
        final List<dynamic> jsonData = json.decode(jsonString);

        final categories = [
          DuaCategoryModel(
            id: 1,
            nameArabic: 'أذكار الصباح والمساء',
            nameEnglish: 'Morning & Evening Adhkar',
            icon: 'sunrise',
            duaCount: jsonData.length,
          ),
          DuaCategoryModel(
            id: 2,
            nameArabic: 'أذكار الصباح',
            nameEnglish: 'Morning Adhkar',
            icon: 'sunrise',
            duaCount: jsonData
                .where((d) => d['type'] == 1 || d['type'] == 0)
                .length,
          ),
          DuaCategoryModel(
            id: 3,
            nameArabic: 'أذكار المساء',
            nameEnglish: 'Evening Adhkar',
            icon: 'sunset',
            duaCount: jsonData
                .where((d) => d['type'] == 2 || d['type'] == 0)
                .length,
          ),
        ];

        for (final category in categories) {
          await _databaseService.insert('dua_categories', category.toJson());
        }

        for (final duaJson in jsonData) {
          final dua = DuaModel.fromRawJson(duaJson as Map<String, dynamic>, 1);
          await _databaseService.insert('duas', dua.toJson());
        }
      }

      // Add daily-life categories 4-12 (for fresh install or migration)
      await _insertDailyLifeCategoriesAndDuas();
    } catch (e) {
      throw DatabaseException(message: 'Failed to initialize duas data: $e');
    }
  }

  @override
  Future<List<DuaCategoryModel>> getAllCategories() async {
    try {
      final results = await _databaseService.query(
        'dua_categories',
        orderBy: 'id ASC',
      );
      return results.map((json) => DuaCategoryModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get dua categories: $e');
    }
  }

  @override
  Future<List<DuaModel>> getDuasByCategory(int categoryId) async {
    try {
      // Category 1 = All (adhkar), 2 = Morning (type 0 or 1), 3 = Evening (type 0 or 2), 4+ = daily-life by category_id
      String? where;
      List<Object?>? whereArgs;

      if (categoryId == 2) {
        where = 'type IN (0, 1)';
      } else if (categoryId == 3) {
        where = 'type IN (0, 2)';
      } else if (categoryId >= 4) {
        where = 'category_id = ?';
        whereArgs = [categoryId];
      }

      final results = await _databaseService.query(
        'duas',
        where: where,
        whereArgs: whereArgs,
        orderBy: 'order_index ASC',
      );

      // Check favorites for each dua
      final duas = <DuaModel>[];
      for (final json in results) {
        final isFav = await isFavorite(json['id'] as int);
        duas.add(DuaModel.fromJson({...json, 'is_favorite': isFav ? 1 : 0}));
      }
      return duas;
    } catch (e) {
      throw DatabaseException(message: 'Failed to get duas by category: $e');
    }
  }

  @override
  Future<List<DuaModel>> getDuasByType(int type) async {
    try {
      final results = await _databaseService.query(
        'duas',
        where: type == 0 ? null : 'type = ? OR type = 0',
        whereArgs: type == 0 ? null : [type],
        orderBy: 'order_index ASC',
      );

      final duas = <DuaModel>[];
      for (final json in results) {
        final isFav = await isFavorite(json['id'] as int);
        duas.add(DuaModel.fromJson({...json, 'is_favorite': isFav ? 1 : 0}));
      }
      return duas;
    } catch (e) {
      throw DatabaseException(message: 'Failed to get duas by type: $e');
    }
  }

  @override
  Future<List<DuaModel>> getAllDuas() async {
    try {
      final results = await _databaseService.query(
        'duas',
        orderBy: 'order_index ASC',
      );

      final duas = <DuaModel>[];
      for (final json in results) {
        final isFav = await isFavorite(json['id'] as int);
        duas.add(DuaModel.fromJson({...json, 'is_favorite': isFav ? 1 : 0}));
      }
      return duas;
    } catch (e) {
      throw DatabaseException(message: 'Failed to get all duas: $e');
    }
  }

  @override
  Future<DuaModel?> getDuaById(int id) async {
    try {
      final results = await _databaseService.query(
        'duas',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (results.isEmpty) return null;
      final isFav = await isFavorite(id);
      return DuaModel.fromJson({
        ...results.first,
        'is_favorite': isFav ? 1 : 0,
      });
    } catch (e) {
      throw DatabaseException(message: 'Failed to get dua by id: $e');
    }
  }

  @override
  Future<List<DuaModel>> getFavoriteDuas() async {
    try {
      final results = await _databaseService.rawQuery('''
        SELECT d.* FROM duas d
        INNER JOIN favorite_duas f ON d.id = f.dua_id
        ORDER BY f.created_at DESC
      ''');

      return results
          .map((json) => DuaModel.fromJson({...json, 'is_favorite': 1}))
          .toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get favorite duas: $e');
    }
  }

  @override
  Future<void> toggleFavorite(int duaId) async {
    try {
      final isFav = await isFavorite(duaId);
      if (isFav) {
        await _databaseService.delete(
          'favorite_duas',
          where: 'dua_id = ?',
          whereArgs: [duaId],
        );
      } else {
        await _databaseService.insert('favorite_duas', {
          'dua_id': duaId,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      throw DatabaseException(message: 'Failed to toggle favorite: $e');
    }
  }

  @override
  Future<bool> isFavorite(int duaId) async {
    try {
      final count = await _databaseService.count(
        'favorite_duas',
        where: 'dua_id = ?',
        whereArgs: [duaId],
      );
      return count > 0;
    } catch (e) {
      return false;
    }
  }
}
