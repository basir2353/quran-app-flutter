import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/dua.dart';

abstract class DuaRepository {
  ResultFuture<List<DuaCategory>> getAllCategories();
  ResultFuture<List<Dua>> getDuasByCategory(int categoryId);
  ResultFuture<List<Dua>> getDuasByType(DuaType type);
  ResultFuture<List<Dua>> getAllDuas();
  ResultFuture<Dua?> getDuaById(int id);
  ResultFuture<List<Dua>> getFavoriteDuas();
  ResultFuture<void> toggleFavorite(int duaId);
  ResultFuture<bool> isFavorite(int duaId);
  ResultFuture<void> initializeDuasData();
  ResultFuture<bool> hasDuasData();
}
