import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/data/models/ayah_model.dart';
import 'package:quran_app/data/models/surah_model.dart';

abstract class QuranLocalDataSource {
  Future<List<SurahModel>> getAllSurahs();
  Future<SurahModel> getSurahById(int id);
  Future<List<AyahModel>> getAyahsBySurah(int surahId);
  Future<List<AyahModel>> getAyahsByPage(int page);
  Future<List<AyahModel>> getAyahsByJuz(int juz);
  Future<List<Map<String, dynamic>>> getAllJuzMetadata();
  Future<AyahModel> getAyahById(int id);
  Future<List<AyahModel>> searchAyahs(String query);
  Future<List<SurahModel>> searchSurahs(String query);
  Future<List<AyahModel>> getRandomAyahs(int count);
  Future<void> insertSurahs(List<SurahModel> surahs);
  Future<void> insertAyahs(List<AyahModel> ayahs);
  Future<bool> hasData();
  Future<bool> hasCompleteData();
  Future<void> clearQuranData();
}

class QuranLocalDataSourceImpl implements QuranLocalDataSource {
  final DatabaseService _databaseService;

  QuranLocalDataSourceImpl({required DatabaseService databaseService})
    : _databaseService = databaseService;

  @override
  Future<List<SurahModel>> getAllSurahs() async {
    try {
      final results = await _databaseService.query('surahs', orderBy: 'id ASC');
      return results.map((json) => SurahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get all surahs: $e');
    }
  }

  @override
  Future<SurahModel> getSurahById(int id) async {
    try {
      final results = await _databaseService.query(
        'surahs',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (results.isEmpty) {
        throw NotFoundException(message: 'Surah with id $id not found');
      }
      return SurahModel.fromJson(results.first);
    } catch (e) {
      if (e is NotFoundException) rethrow;
      throw DatabaseException(message: 'Failed to get surah by id: $e');
    }
  }

  @override
  Future<List<AyahModel>> getAyahsBySurah(int surahId) async {
    try {
      final results = await _databaseService.query(
        'ayahs',
        where: 'surah_id = ?',
        whereArgs: [surahId],
        orderBy: 'ayah_number_in_surah ASC',
      );
      return results.map((json) => AyahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get ayahs by surah: $e');
    }
  }

  @override
  Future<List<AyahModel>> getAyahsByPage(int page) async {
    try {
      final results = await _databaseService.query(
        'ayahs',
        where: 'page = ?',
        whereArgs: [page],
        orderBy: 'id ASC',
      );
      return results.map((json) => AyahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get ayahs by page: $e');
    }
  }

  @override
  Future<List<AyahModel>> getAyahsByJuz(int juz) async {
    try {
      final results = await _databaseService.query(
        'ayahs',
        where: 'juz = ?',
        whereArgs: [juz],
        orderBy: 'id ASC',
      );
      return results.map((json) => AyahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get ayahs by juz: $e');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getAllJuzMetadata() async {
    try {
      // Query to get first and last ayah of each juz along with count
      final results = await _databaseService.rawQuery('''
        SELECT
          juz,
          MIN(id) as first_ayah_id,
          MAX(id) as last_ayah_id,
          COUNT(*) as total_ayahs
        FROM ayahs
        GROUP BY juz
        ORDER BY juz ASC
        ''', []);

      final List<Map<String, dynamic>> juzList = [];

      for (final row in results) {
        final juzNumber = row['juz'] as int;
        final firstAyahId = row['first_ayah_id'] as int;
        final lastAyahId = row['last_ayah_id'] as int;
        final totalAyahs = row['total_ayahs'] as int;

        // Get first ayah details
        final firstAyahResult = await _databaseService.query(
          'ayahs',
          where: 'id = ?',
          whereArgs: [firstAyahId],
          limit: 1,
        );

        // Get last ayah details
        final lastAyahResult = await _databaseService.query(
          'ayahs',
          where: 'id = ?',
          whereArgs: [lastAyahId],
          limit: 1,
        );

        if (firstAyahResult.isNotEmpty && lastAyahResult.isNotEmpty) {
          final firstAyah = firstAyahResult.first;
          final lastAyah = lastAyahResult.first;

          juzList.add({
            'id': juzNumber,
            'start_surah': firstAyah['surah_id'],
            'start_ayah': firstAyah['ayah_number_in_surah'],
            'end_surah': lastAyah['surah_id'],
            'end_ayah': lastAyah['ayah_number_in_surah'],
            'total_ayahs': totalAyahs,
            'first_ayah_text': firstAyah['text_arabic'],
          });
        }
      }

      return juzList;
    } catch (e) {
      throw DatabaseException(message: 'Failed to get all juz metadata: $e');
    }
  }

  @override
  Future<AyahModel> getAyahById(int id) async {
    try {
      final results = await _databaseService.query(
        'ayahs',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (results.isEmpty) {
        throw NotFoundException(message: 'Ayah with id $id not found');
      }
      return AyahModel.fromJson(results.first);
    } catch (e) {
      if (e is NotFoundException) rethrow;
      throw DatabaseException(message: 'Failed to get ayah by id: $e');
    }
  }

  @override
  Future<List<AyahModel>> searchAyahs(String query) async {
    try {
      final results = await _databaseService.rawQuery(
        '''
        SELECT * FROM ayahs
        WHERE text_arabic LIKE ? OR text_simple LIKE ? OR text_uthmani LIKE ?
        ORDER BY id ASC
        LIMIT 50
        ''',
        ['%$query%', '%$query%', '%$query%'],
      );
      return results.map((json) => AyahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to search ayahs: $e');
    }
  }

  @override
  Future<List<SurahModel>> searchSurahs(String query) async {
    try {
      final results = await _databaseService.rawQuery(
        '''
        SELECT * FROM surahs
        WHERE name_arabic LIKE ?
           OR name_english LIKE ?
           OR name_english_translation LIKE ?
           OR CAST(id AS TEXT) = ?
        ORDER BY id ASC
        ''',
        ['%$query%', '%$query%', '%$query%', query],
      );
      return results.map((json) => SurahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to search surahs: $e');
    }
  }

  @override
  Future<List<AyahModel>> getRandomAyahs(int count) async {
    try {
      final results = await _databaseService.rawQuery(
        '''
        SELECT * FROM ayahs
        ORDER BY RANDOM()
        LIMIT ?
        ''',
        [count],
      );
      return results.map((json) => AyahModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get random ayahs: $e');
    }
  }

  @override
  Future<void> insertSurahs(List<SurahModel> surahs) async {
    try {
      final dataList = surahs.map((s) => s.toJson()).toList();
      await _databaseService.insertBatch('surahs', dataList);
    } catch (e) {
      throw DatabaseException(message: 'Failed to insert surahs: $e');
    }
  }

  @override
  Future<void> insertAyahs(List<AyahModel> ayahs) async {
    try {
      final dataList = ayahs.map((a) => a.toJson()).toList();
      await _databaseService.insertBatch('ayahs', dataList);
    } catch (e) {
      throw DatabaseException(message: 'Failed to insert ayahs: $e');
    }
  }

  @override
  Future<bool> hasData() async {
    try {
      return await _databaseService.hasData('surahs');
    } catch (e) {
      throw DatabaseException(message: 'Failed to check if data exists: $e');
    }
  }

  @override
  Future<bool> hasCompleteData() async {
    try {
      return await _databaseService.hasCompleteQuranData();
    } catch (e) {
      throw DatabaseException(
        message: 'Failed to check if complete data exists: $e',
      );
    }
  }

  @override
  Future<void> clearQuranData() async {
    try {
      await _databaseService.clearQuranData();
    } catch (e) {
      throw DatabaseException(message: 'Failed to clear Quran data: $e');
    }
  }
}
