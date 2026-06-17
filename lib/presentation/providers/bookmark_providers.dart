import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/domain/entities/bookmark.dart';
import 'package:quran_app/domain/repositories/bookmark_repository.dart';

// Repository provider
final bookmarkRepositoryProvider = Provider<BookmarkRepository>((ref) {
  return sl<BookmarkRepository>();
});

// All bookmarks provider
final bookmarksProvider = FutureProvider<List<Bookmark>>((ref) async {
  final repository = ref.watch(bookmarkRepositoryProvider);
  final result = await repository.getAllBookmarks();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (bookmarks) => bookmarks,
  );
});

// Bookmark notifier for managing bookmark state
class BookmarkNotifier extends StateNotifier<AsyncValue<List<Bookmark>>> {
  final BookmarkRepository _repository;

  BookmarkNotifier(this._repository) : super(const AsyncValue.loading()) {
    _loadBookmarks();
  }

  Future<void> _loadBookmarks() async {
    state = const AsyncValue.loading();
    final result = await _repository.getAllBookmarks();
    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (bookmarks) => AsyncValue.data(bookmarks),
    );
  }

  Future<void> toggleBookmark(int surahId, int ayahId) async {
    final result = await _repository.toggleBookmark(surahId, ayahId);
    result.fold((failure) => null, (_) => _loadBookmarks());
  }

  Future<void> removeBookmark(int id) async {
    final result = await _repository.removeBookmark(id);
    result.fold((failure) => null, (_) => _loadBookmarks());
  }

  Future<void> updateNote(int id, String? note) async {
    final result = await _repository.updateBookmarkNote(id, note);
    result.fold((failure) => null, (_) => _loadBookmarks());
  }

  void refresh() => _loadBookmarks();
}

final bookmarkNotifierProvider =
    StateNotifierProvider<BookmarkNotifier, AsyncValue<List<Bookmark>>>((ref) {
      final repository = ref.watch(bookmarkRepositoryProvider);
      return BookmarkNotifier(repository);
    });

// Check if specific ayah is bookmarked
final isBookmarkedProvider =
    FutureProvider.family<bool, ({int surahId, int ayahId})>((
      ref,
      params,
    ) async {
      final repository = ref.watch(bookmarkRepositoryProvider);
      final result = await repository.isBookmarked(
        params.surahId,
        params.ayahId,
      );
      return result.fold((failure) => false, (isBookmarked) => isBookmarked);
    });
