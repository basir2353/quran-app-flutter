import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/data/models/reading_progress_model.dart';

abstract class ReadingProgressLocalDataSource {
  Future<List<ReadingProgressModel>> getAllProgress();
  Future<ReadingProgressModel?> getProgressBySurah(int surahId);
  Future<int> saveProgress(ReadingProgressModel progress);
  Future<void> deleteProgress(int surahId);
  Future<void> clearAllProgress();
}

class ReadingProgressLocalDataSourceImpl
    implements ReadingProgressLocalDataSource {
  final DatabaseService _databaseService;

  ReadingProgressLocalDataSourceImpl({required DatabaseService databaseService})
    : _databaseService = databaseService;

  @override
  Future<List<ReadingProgressModel>> getAllProgress() async {
    try {
      final results = await _databaseService.query(
        'reading_progress',
        orderBy: 'updated_at DESC',
      );
      return results
          .map((json) => ReadingProgressModel.fromJson(json))
          .toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get reading progress: $e');
    }
  }

  @override
  Future<ReadingProgressModel?> getProgressBySurah(int surahId) async {
    try {
      final results = await _databaseService.query(
        'reading_progress',
        where: 'surah_id = ?',
        whereArgs: [surahId],
        limit: 1,
      );
      if (results.isEmpty) return null;
      return ReadingProgressModel.fromJson(results.first);
    } catch (e) {
      throw DatabaseException(
        message: 'Failed to get reading progress for surah: $e',
      );
    }
  }

  @override
  Future<int> saveProgress(ReadingProgressModel progress) async {
    try {
      // Check if progress exists for this surah
      final existing = await getProgressBySurah(progress.surahId);

      if (existing != null) {
        // Update existing progress
        await _databaseService.update(
          'reading_progress',
          progress.toJson(),
          where: 'surah_id = ?',
          whereArgs: [progress.surahId],
        );
        return existing.id ?? 0;
      } else {
        // Insert new progress
        return await _databaseService.insert(
          'reading_progress',
          progress.toJson(),
        );
      }
    } catch (e) {
      throw DatabaseException(message: 'Failed to save reading progress: $e');
    }
  }

  @override
  Future<void> deleteProgress(int surahId) async {
    try {
      await _databaseService.delete(
        'reading_progress',
        where: 'surah_id = ?',
        whereArgs: [surahId],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to delete reading progress: $e');
    }
  }

  @override
  Future<void> clearAllProgress() async {
    try {
      await _databaseService.delete('reading_progress');
    } catch (e) {
      throw DatabaseException(message: 'Failed to clear reading progress: $e');
    }
  }
}
