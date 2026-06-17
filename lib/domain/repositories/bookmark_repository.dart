import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/bookmark.dart';

abstract class BookmarkRepository {
  ResultFuture<List<Bookmark>> getAllBookmarks();
  ResultFuture<Bookmark?> getBookmark(int surahId, int ayahId);
  ResultFuture<int> addBookmark(Bookmark bookmark);
  ResultFuture<void> removeBookmark(int id);
  ResultFuture<void> toggleBookmark(int surahId, int ayahId);
  ResultFuture<bool> isBookmarked(int surahId, int ayahId);
  ResultFuture<void> updateBookmarkNote(int id, String? note);
}
