import 'package:dartz/dartz.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/local/reading_progress_local_datasource.dart';
import 'package:quran_app/data/models/reading_progress_model.dart';
import 'package:quran_app/domain/entities/reading_progress.dart';
import 'package:quran_app/domain/repositories/reading_progress_repository.dart';

class ReadingProgressRepositoryImpl implements ReadingProgressRepository {
  final ReadingProgressLocalDataSource _localDataSource;

  ReadingProgressRepositoryImpl({
    required ReadingProgressLocalDataSource localDataSource,
  }) : _localDataSource = localDataSource;

  @override
  ResultFuture<List<ReadingProgress>> getAllProgress() async {
    try {
      final progressList = await _localDataSource.getAllProgress();
      return Right(progressList);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<ReadingProgress?> getProgressBySurah(int surahId) async {
    try {
      final progress = await _localDataSource.getProgressBySurah(surahId);
      return Right(progress);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<int> saveProgress(ReadingProgress progress) async {
    try {
      final progressModel = ReadingProgressModel.fromEntity(progress);
      final id = await _localDataSource.saveProgress(progressModel);
      return Right(id);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> deleteProgress(int surahId) async {
    try {
      await _localDataSource.deleteProgress(surahId);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> clearAllProgress() async {
    try {
      await _localDataSource.clearAllProgress();
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }
}
