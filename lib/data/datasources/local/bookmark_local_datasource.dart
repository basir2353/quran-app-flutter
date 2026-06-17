import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/services/database_service.dart';
import 'package:quran_app/data/models/bookmark_model.dart';

abstract class BookmarkLocalDataSource {
  Future<List<BookmarkModel>> getAllBookmarks();
  Future<BookmarkModel?> getBookmark(int surahId, int ayahId);
  Future<int> addBookmark(BookmarkModel bookmark);
  Future<void> removeBookmark(int id);
  Future<void> removeBookmarkByAyah(int surahId, int ayahId);
  Future<bool> isBookmarked(int surahId, int ayahId);
  Future<void> updateBookmarkNote(int id, String? note);
}

class BookmarkLocalDataSourceImpl implements BookmarkLocalDataSource {
  final DatabaseService _databaseService;

  BookmarkLocalDataSourceImpl({required DatabaseService databaseService})
    : _databaseService = databaseService;

  @override
  Future<List<BookmarkModel>> getAllBookmarks() async {
    try {
      final results = await _databaseService.query(
        'bookmarks',
        orderBy: 'created_at DESC',
      );
      return results.map((json) => BookmarkModel.fromJson(json)).toList();
    } catch (e) {
      throw DatabaseException(message: 'Failed to get all bookmarks: $e');
    }
  }

  @override
  Future<BookmarkModel?> getBookmark(int surahId, int ayahId) async {
    try {
      final results = await _databaseService.query(
        'bookmarks',
        where: 'surah_id = ? AND ayah_id = ?',
        whereArgs: [surahId, ayahId],
        limit: 1,
      );
      if (results.isEmpty) return null;
      return BookmarkModel.fromJson(results.first);
    } catch (e) {
      throw DatabaseException(message: 'Failed to get bookmark: $e');
    }
  }

  @override
  Future<int> addBookmark(BookmarkModel bookmark) async {
    try {
      return await _databaseService.insert('bookmarks', bookmark.toJson());
    } catch (e) {
      throw DatabaseException(message: 'Failed to add bookmark: $e');
    }
  }

  @override
  Future<void> removeBookmark(int id) async {
    try {
      await _databaseService.delete(
        'bookmarks',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to remove bookmark: $e');
    }
  }

  @override
  Future<void> removeBookmarkByAyah(int surahId, int ayahId) async {
    try {
      await _databaseService.delete(
        'bookmarks',
        where: 'surah_id = ? AND ayah_id = ?',
        whereArgs: [surahId, ayahId],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to remove bookmark: $e');
    }
  }

  @override
  Future<bool> isBookmarked(int surahId, int ayahId) async {
    try {
      final count = await _databaseService.count(
        'bookmarks',
        where: 'surah_id = ? AND ayah_id = ?',
        whereArgs: [surahId, ayahId],
      );
      return count > 0;
    } catch (e) {
      throw DatabaseException(message: 'Failed to check bookmark status: $e');
    }
  }

  @override
  Future<void> updateBookmarkNote(int id, String? note) async {
    try {
      await _databaseService.update(
        'bookmarks',
        {'note': note},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw DatabaseException(message: 'Failed to update bookmark note: $e');
    }
  }
}
