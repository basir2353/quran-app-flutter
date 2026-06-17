import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/domain/entities/dua.dart';
import 'package:quran_app/domain/repositories/dua_repository.dart';

// Repository provider
final duaRepositoryProvider = Provider<DuaRepository>((ref) {
  return sl<DuaRepository>();
});

// Initialize duas data
final duaInitializerProvider = FutureProvider<void>((ref) async {
  final repository = ref.watch(duaRepositoryProvider);
  await repository.initializeDuasData();
});

// All categories provider
final duaCategoriesProvider = FutureProvider<List<DuaCategory>>((ref) async {
  // Ensure data is initialized first
  await ref.watch(duaInitializerProvider.future);

  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.getAllCategories();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (categories) => categories,
  );
});

// Duas by category provider
final duasByCategoryProvider = FutureProvider.family<List<Dua>, int>((
  ref,
  categoryId,
) async {
  // Ensure data is initialized first
  await ref.watch(duaInitializerProvider.future);

  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.getDuasByCategory(categoryId);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (duas) => duas,
  );
});

// Morning duas provider
final morningDuasProvider = FutureProvider<List<Dua>>((ref) async {
  await ref.watch(duaInitializerProvider.future);

  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.getDuasByType(DuaType.morning);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (duas) => duas,
  );
});

// Evening duas provider
final eveningDuasProvider = FutureProvider<List<Dua>>((ref) async {
  await ref.watch(duaInitializerProvider.future);

  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.getDuasByType(DuaType.evening);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (duas) => duas,
  );
});

// All duas provider
final allDuasProvider = FutureProvider<List<Dua>>((ref) async {
  await ref.watch(duaInitializerProvider.future);

  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.getAllDuas();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (duas) => duas,
  );
});

/// Ayah -> Dua mapping loaded from assets/data/ayah_dua_mapping.json
/// Value is dua `order_index` from adhkar JSON.
final ayahToDuaOrderMappingProvider = FutureProvider<Map<String, int>>((
  ref,
) async {
  final rawJson = await rootBundle.loadString(
    'assets/data/ayah_dua_mapping.json',
  );
  final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
  final mappings = (decoded['mappings'] as List<dynamic>? ?? const <dynamic>[]);

  final result = <String, int>{};
  for (final item in mappings) {
    final map = item as Map<String, dynamic>;
    final verseKey = map['verse_key'] as String?;
    final duaOrder = map['dua_order'] as int?;
    if (verseKey != null && duaOrder != null) {
      result[verseKey] = duaOrder;
    }
  }
  return result;
});

// Favorite duas notifier
class FavoriteDuasNotifier extends StateNotifier<AsyncValue<List<Dua>>> {
  final DuaRepository _repository;

  FavoriteDuasNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    state = const AsyncValue.loading();
    final result = await _repository.getFavoriteDuas();
    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (duas) => AsyncValue.data(duas),
    );
  }

  Future<void> toggleFavorite(int duaId) async {
    await _repository.toggleFavorite(duaId);
    await loadFavorites();
  }
}

final favoriteDuasNotifierProvider =
    StateNotifierProvider<FavoriteDuasNotifier, AsyncValue<List<Dua>>>((ref) {
      final repository = ref.watch(duaRepositoryProvider);
      return FavoriteDuasNotifier(repository);
    });

// Check if a dua is favorite
final isDuaFavoriteProvider = FutureProvider.family<bool, int>((
  ref,
  duaId,
) async {
  final repository = ref.watch(duaRepositoryProvider);
  final result = await repository.isFavorite(duaId);
  return result.fold((failure) => false, (isFav) => isFav);
});
