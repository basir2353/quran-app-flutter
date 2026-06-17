import 'package:dartz/dartz.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/local/dua_local_datasource.dart';
import 'package:quran_app/domain/entities/dua.dart';
import 'package:quran_app/domain/repositories/dua_repository.dart';

class DuaRepositoryImpl implements DuaRepository {
  final DuaLocalDataSource _localDataSource;

  DuaRepositoryImpl({required DuaLocalDataSource localDataSource})
    : _localDataSource = localDataSource;

  @override
  ResultFuture<List<DuaCategory>> getAllCategories() async {
    try {
      final categories = await _localDataSource.getAllCategories();
      return Right(categories);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Dua>> getDuasByCategory(int categoryId) async {
    try {
      final duas = await _localDataSource.getDuasByCategory(categoryId);
      return Right(duas);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Dua>> getDuasByType(DuaType type) async {
    try {
      final duas = await _localDataSource.getDuasByType(type.value);
      return Right(duas);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Dua>> getAllDuas() async {
    try {
      final duas = await _localDataSource.getAllDuas();
      return Right(duas);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<Dua?> getDuaById(int id) async {
    try {
      final dua = await _localDataSource.getDuaById(id);
      return Right(dua);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Dua>> getFavoriteDuas() async {
    try {
      final duas = await _localDataSource.getFavoriteDuas();
      return Right(duas);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> toggleFavorite(int duaId) async {
    try {
      await _localDataSource.toggleFavorite(duaId);
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<bool> isFavorite(int duaId) async {
    try {
      final isFav = await _localDataSource.isFavorite(duaId);
      return Right(isFav);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> initializeDuasData() async {
    try {
      await _localDataSource.initializeDuasData();
      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<bool> hasDuasData() async {
    try {
      final hasData = await _localDataSource.hasDuasData();
      return Right(hasData);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }
}
