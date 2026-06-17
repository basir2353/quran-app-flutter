import 'package:dartz/dartz.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/local/khatmah_local_datasource.dart';
import 'package:quran_app/data/models/khatmah_model.dart';
import 'package:quran_app/domain/entities/khatmah.dart';
import 'package:quran_app/domain/repositories/khatmah_repository.dart';

class KhatmahRepositoryImpl implements KhatmahRepository {
  final KhatmahLocalDataSource _localDataSource;

  KhatmahRepositoryImpl({required KhatmahLocalDataSource localDataSource})
    : _localDataSource = localDataSource;

  @override
  ResultFuture<Khatmah?> getActiveKhatmah() async {
    try {
      final khatmah = await _localDataSource.getActiveKhatmah();
      return Right(khatmah);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<int> createKhatmah(Khatmah khatmah) async {
    try {
      final model = KhatmahModel.fromEntity(khatmah);
      final id = await _localDataSource.createKhatmah(model);
      return Right(id);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> updateCurrentPage(int id, int page) async {
    try {
      await _localDataSource.updateCurrentPage(id, page);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> updateStatus(int id, String status) async {
    try {
      await _localDataSource.updateStatus(id, status);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> deleteKhatmah(int id) async {
    try {
      await _localDataSource.deleteKhatmah(id);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }
}
