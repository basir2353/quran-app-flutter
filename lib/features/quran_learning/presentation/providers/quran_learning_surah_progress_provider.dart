import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/domain/entities/reading_progress.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/reading_progress_providers.dart';

/// One row for the Quran Learning "Surah Progress" section (from local reading progress).
class QlSurahProgressVm {
  const QlSurahProgressVm({
    required this.surahName,
    required this.completedAyahs,
    required this.totalAyahs,
    required this.progressPercent,
  });

  final String surahName;
  final int completedAyahs;
  final int totalAyahs;
  final int progressPercent;

  bool get isComplete => totalAyahs > 0 && completedAyahs >= totalAyahs;
}

/// Resolves [reading_progress] rows against the local Quran DB (surahs + ayahs).
///
/// Reads progress directly from [ReadingProgressRepository] so rows stay in sync
/// with the database even while [readingProgressNotifierProvider] is in a loading
/// state (which previously produced an empty list and looked “stuck”).
final quranLearningSurahProgressVmsProvider =
    FutureProvider.autoDispose<List<QlSurahProgressVm>>((ref) async {
      ref.watch(readingProgressNotifierProvider);

      final progressRepo = ref.read(readingProgressRepositoryProvider);
      final progressResult = await progressRepo.getAllProgress();
      final list = progressResult.fold<List<ReadingProgress>>(
        (failure) => throw Exception(failure.message),
        (rows) => rows,
      );
      if (list.isEmpty) return const [];

      // [getAllProgress] is ordered by updated_at DESC — keep first row per surah only.
      final seenSurah = <int>{};
      final deduped = <ReadingProgress>[];
      for (final p in list) {
        if (seenSurah.add(p.surahId)) deduped.add(p);
      }

      final surahs = await ref.watch(surahsProvider.future);
      final bySurahId = {for (final s in surahs) s.id: s};

      final out = <QlSurahProgressVm>[];

      for (final ReadingProgress p in deduped) {
        final Surah? surah = bySurahId[p.surahId];
        if (surah == null) continue;
        final total = surah.ayahCount;
        if (total < 1) continue;
        // [ReadingProgress.ayahId] is the verse index within the surah (same field passed as
        // `ayahId:` to saveProgress from surah / mushaf / juz / khatmah screens), not the
        // ayahs table primary key. Resolving via getAyahById was wrong for every surah after 1.
        final inSurah = p.ayahId.clamp(1, total);
        final pct = total > 0
            ? ((inSurah / total) * 100).round().clamp(0, 100)
            : 0;
        out.add(
          QlSurahProgressVm(
            surahName: surah.nameEnglish,
            completedAyahs: inSurah,
            totalAyahs: total,
            progressPercent: pct,
          ),
        );
      }

      out.sort((a, b) => b.progressPercent.compareTo(a.progressPercent));
      return out;
    });

int _readingStreakFromDaySet(Set<DateTime> normalized) {
  if (normalized.isEmpty) return 0;
  var cursor = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  if (!normalized.contains(cursor)) {
    cursor = cursor.subtract(const Duration(days: 1));
    if (!normalized.contains(cursor)) return 0;
  }
  var n = 0;
  while (normalized.contains(cursor)) {
    n++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return n;
}

/// Consecutive calendar days (ending today or yesterday) with any saved reading position update.
final quranLearningReadingStreakProvider = Provider.autoDispose<int>((ref) {
  final async = ref.watch(readingProgressNotifierProvider);
  final list = async.maybeWhen(
    data: (d) => d,
    orElse: () => async.valueOrNull ?? const <ReadingProgress>[],
  );
  if (list.isEmpty) return 0;
  final set = <DateTime>{};
  for (final p in list) {
    set.add(DateTime(p.updatedAt.year, p.updatedAt.month, p.updatedAt.day));
  }
  return _readingStreakFromDaySet(set);
});
