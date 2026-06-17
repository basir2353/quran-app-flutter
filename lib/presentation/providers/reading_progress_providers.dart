import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/domain/entities/reading_progress.dart';
import 'package:quran_app/domain/repositories/reading_progress_repository.dart';

// Repository provider
final readingProgressRepositoryProvider = Provider<ReadingProgressRepository>((
  ref,
) {
  return sl<ReadingProgressRepository>();
});

// Reading progress notifier for managing state
class ReadingProgressNotifier
    extends StateNotifier<AsyncValue<List<ReadingProgress>>> {
  final ReadingProgressRepository _repository;

  ReadingProgressNotifier(this._repository)
    : super(const AsyncValue.loading()) {
    loadProgress();
  }

  Future<void> loadProgress() async {
    state = const AsyncValue.loading();
    final result = await _repository.getAllProgress();
    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (progressList) => AsyncValue.data(progressList),
    );
  }

  Future<void> saveProgress({
    required int surahId,
    required int ayahId,
    required int page,
    required int juz,
  }) async {
    final progress = ReadingProgress(
      surahId: surahId,
      ayahId: ayahId,
      page: page,
      juz: juz,
      updatedAt: DateTime.now(),
    );

    await _repository.saveProgress(progress);
    await loadProgress();
  }

  Future<void> deleteProgress(int surahId) async {
    await _repository.deleteProgress(surahId);
    await loadProgress();
  }

  Future<void> clearAllProgress() async {
    await _repository.clearAllProgress();
    await loadProgress();
  }
}

final readingProgressNotifierProvider =
    StateNotifierProvider<
      ReadingProgressNotifier,
      AsyncValue<List<ReadingProgress>>
    >((ref) {
      final repository = ref.watch(readingProgressRepositoryProvider);
      return ReadingProgressNotifier(repository);
    });

// Get progress for a specific surah
final surahProgressProvider = Provider.family<ReadingProgress?, int>((
  ref,
  surahId,
) {
  final progressAsync = ref.watch(readingProgressNotifierProvider);
  return progressAsync.whenOrNull(
    data: (progressList) {
      try {
        return progressList.firstWhere((p) => p.surahId == surahId);
      } catch (_) {
        return null;
      }
    },
  );
});

// Get the most recent reading progress (for "Last Read" feature)
final lastReadProgressProvider = Provider<ReadingProgress?>((ref) {
  final progressAsync = ref.watch(readingProgressNotifierProvider);
  return progressAsync.whenOrNull(
    data: (progressList) => progressList.isNotEmpty ? progressList.first : null,
  );
});
