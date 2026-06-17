import 'package:dartz/dartz.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/local/bookmark_local_datasource.dart';
import 'package:quran_app/data/models/bookmark_model.dart';
import 'package:quran_app/domain/entities/bookmark.dart';
import 'package:quran_app/domain/repositories/bookmark_repository.dart';

class BookmarkRepositoryImpl implements BookmarkRepository {
  final BookmarkLocalDataSource _localDataSource;

  BookmarkRepositoryImpl({required BookmarkLocalDataSource localDataSource})
    : _localDataSource = localDataSource;

  @override
  ResultFuture<List<Bookmark>> getAllBookmarks() async {
    try {
      final bookmarks = await _localDataSource.getAllBookmarks();
      return Right(bookmarks);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<Bookmark?> getBookmark(int surahId, int ayahId) async {
    try {
      final bookmark = await _localDataSource.getBookmark(surahId, ayahId);
      return Right(bookmark);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<int> addBookmark(Bookmark bookmark) async {
    try {
      final bookmarkModel = BookmarkModel.fromEntity(bookmark);
      final id = await _localDataSource.addBookmark(bookmarkModel);
      return Right(id);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> removeBookmark(int id) async {
    try {
      await _localDataSource.removeBookmark(id);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> toggleBookmark(int surahId, int ayahId) async {
    try {
      final isBookmarked = await _localDataSource.isBookmarked(surahId, ayahId);
      if (isBookmarked) {
        await _localDataSource.removeBookmarkByAyah(surahId, ayahId);
      } else {
        final bookmark = BookmarkModel(
          surahId: surahId,
          ayahId: ayahId,
          createdAt: DateTime.now(),
        );
        await _localDataSource.addBookmark(bookmark);
      }
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<bool> isBookmarked(int surahId, int ayahId) async {
    try {
      final isBookmarked = await _localDataSource.isBookmarked(surahId, ayahId);
      return Right(isBookmarked);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> updateBookmarkNote(int id, String? note) async {
    try {
      await _localDataSource.updateBookmarkNote(id, note);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }
}
