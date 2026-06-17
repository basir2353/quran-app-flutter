import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/culuma_api.dart';
import '../../data/quran_learning_auth_service.dart';
import '../../data/quran_learning_culuma_selection_storage.dart';
import 'quran_learning_session_provider.dart';

Future<QuranLearningAuthService> _getAuthedSvc(Ref ref) async {
  final svc = ref.watch(quranLearningAuthServiceProvider);
  final token = await svc.getStoredToken();
  if (token != null && token.isNotEmpty) svc.setAuthToken(token);
  return svc;
}

/// All published Culumas (with isPurchased populated for the logged-in student).
final culumasProvider = FutureProvider.autoDispose
    .family<List<CulumaModel>, CulumaFilter>((ref, filter) async {
      final svc = await _getAuthedSvc(ref);
      return fetchCulumas(
        svc.dio,
        search: filter.search,
        category: filter.category,
        contentType: filter.contentType,
        sort: filter.sort,
      );
    });

/// Culumas the student has purchased.
final myCulumasProvider = FutureProvider.autoDispose<List<CulumaModel>>((
  ref,
) async {
  ref.watch(culumasPurchaseTickProvider); // invalidated after purchase
  final svc = await _getAuthedSvc(ref);
  final purchased = await fetchMyCulumas(svc.dio);
  final purchasedIds = purchased.map((e) => e.id).toSet();
  final fromEnrolledCourse = await fetchCulumaModelsLinkedFromQuranCourses(
    svc.dio,
    alreadyHaveIds: purchasedIds,
  );
  var list = <CulumaModel>[...purchased, ...fromEnrolledCourse];
  final storage = QuranLearningCulumaSelectionStorage();
  final selectedIds = await storage.loadSelectedCulumaIds();
  if (selectedIds.isEmpty) return list;

  final selectedSet = selectedIds.toSet();
  final alreadyInMy = list.map((e) => e.id).toSet();
  final missingIds = selectedSet.difference(alreadyInMy);
  if (missingIds.isEmpty) return list;

  final allCulumas = await fetchCulumas(svc.dio, limit: 200);
  final selectedCulumas = allCulumas
      .where((e) => missingIds.contains(e.id))
      .map(_asSelectedCuluma)
      .toList();

  return [...selectedCulumas, ...list];
});

final selectedCulumaIdsProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  ref.watch(culumasPurchaseTickProvider);
  final storage = QuranLearningCulumaSelectionStorage();
  return storage.loadSelectedCulumaIds();
});

final selectedCulumaSelectionStorageProvider =
    Provider<QuranLearningCulumaSelectionStorage>(
      (ref) => QuranLearningCulumaSelectionStorage(),
    );

CulumaModel _asSelectedCuluma(CulumaModel culuma) {
  return CulumaModel(
    id: culuma.id,
    title: culuma.title,
    description: culuma.description,
    contentType: culuma.contentType,
    priceAmount: culuma.priceAmount,
    currency: culuma.currency,
    category: culuma.category,
    durationSecs: culuma.durationSecs,
    isFeatured: culuma.isFeatured,
    allowDownload: culuma.allowDownload,
    thumbnailUrl: culuma.thumbnailUrl,
    contentUrl: culuma.contentUrl,
    previewUrl: culuma.previewUrl,
    textContent: culuma.textContent,
    purchaseCount: culuma.purchaseCount,
    isPurchased: true,
    isFree: culuma.isFree,
    progress: culuma.progress,
    courseItems: culuma.courseItems,
    isLinkedFromQuranCourse: false,
  );
}

/// Single culuma detail (content unlocked if purchased).
final culumaDetailProvider = FutureProvider.autoDispose
    .family<CulumaModel?, String>((ref, id) async {
      ref.watch(culumasPurchaseTickProvider);
      final svc = await _getAuthedSvc(ref);
      return fetchCulumaDetail(svc.dio, id);
    });

/// Bump to force refresh of purchase-sensitive providers after buying.
final culumasPurchaseTickProvider = StateProvider<int>((ref) => 0);

/// Filter state for the Culuma list.
class CulumaFilter {
  const CulumaFilter({
    this.search = '',
    this.category,
    this.contentType,
    this.sort = 'newest',
  });

  final String search;
  final String? category;
  final String? contentType;
  final String sort;

  CulumaFilter copyWith({
    String? search,
    String? category,
    String? contentType,
    String? sort,
  }) {
    return CulumaFilter(
      search: search ?? this.search,
      category: category ?? this.category,
      contentType: contentType ?? this.contentType,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CulumaFilter &&
      other.search == search &&
      other.category == category &&
      other.contentType == contentType &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(search, category, contentType, sort);
}

/// Mutable filter notifier used by the Culuma list screen.
final culumaFilterProvider = StateProvider.autoDispose<CulumaFilter>(
  (ref) => const CulumaFilter(),
);
