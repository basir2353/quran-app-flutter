import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/reading_progress.dart';

abstract class ReadingProgressRepository {
  ResultFuture<List<ReadingProgress>> getAllProgress();
  ResultFuture<ReadingProgress?> getProgressBySurah(int surahId);
  ResultFuture<int> saveProgress(ReadingProgress progress);
  ResultFuture<void> deleteProgress(int surahId);
  ResultFuture<void> clearAllProgress();
}
