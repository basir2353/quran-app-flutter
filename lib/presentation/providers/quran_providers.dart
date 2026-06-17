import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/juz.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/domain/repositories/quran_repository.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

// Repository provider
final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return sl<QuranRepository>();
});

// Surahs provider - API first
final surahsProvider = FutureProvider<List<Surah>>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final apiResult = await repository.fetchChaptersFromApi();
  return apiResult.fold((failure) => throw Exception(failure.message), (
    surahs,
  ) {
    debugPrint('[SurahsProvider] Loaded ${surahs.length} surahs from API');
    return surahs;
  });
});

// Single surah provider
final surahProvider = FutureProvider.family<Surah, int>((ref, surahId) async {
  final surahs = await ref.watch(surahsProvider.future);
  return surahs.firstWhere((surah) => surah.id == surahId);
});

// Ayahs by surah provider
final ayahsBySurahProvider = FutureProvider.family<List<Ayah>, int>((
  ref,
  surahId,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  const perPage = 50;
  var page = 1;
  final ayahs = <Ayah>[];

  while (true) {
    final result = await repository.fetchVersesByChapterFromApi(
      surahId,
      words: false,
      page: page,
      perPage: perPage,
    );

    final pageVerses = result.fold<List<Ayah>?>(
      (failure) => throw Exception(failure.message),
      (verses) => verses.map((v) => v.toAyahModel()).cast<Ayah>().toList(),
    );

    if (pageVerses == null || pageVerses.isEmpty) break;
    ayahs.addAll(pageVerses);
    if (pageVerses.length < perPage) break;
    page++;
  }

  return ayahs;
});

// Ayahs by page provider
final ayahsByPageProvider = FutureProvider.family<List<Ayah>, int>((
  ref,
  page,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.fetchVersesByPageFromApi(page, words: false);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (verses) => verses.map((v) => v.toAyahModel()).cast<Ayah>().toList(),
  );
});

// Ayahs by juz provider
final ayahsByJuzProvider = FutureProvider.family<List<Ayah>, int>((
  ref,
  juz,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  const perPage = 50;
  var page = 1;
  final ayahs = <Ayah>[];

  while (true) {
    final result = await repository.fetchVersesByJuzFromApi(
      juz,
      words: false,
      page: page,
      perPage: perPage,
    );

    final pageVerses = result.fold<List<Ayah>?>(
      (failure) => throw Exception(failure.message),
      (verses) => verses.map((v) => v.toAyahModel()).cast<Ayah>().toList(),
    );

    if (pageVerses == null || pageVerses.isEmpty) break;
    ayahs.addAll(pageVerses);
    if (pageVerses.length < perPage) break;
    page++;
  }

  return ayahs;
});

// All Juz provider - dynamically calculated from database
final allJuzProvider = FutureProvider<List<Juz>>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getAllJuz();
  return result.fold((failure) => throw Exception(failure.message), (juzList) {
    debugPrint('[AllJuzProvider] Loaded ${juzList.length} juz');
    return juzList;
  });
});

// Search provider with debounce
final searchQueryProvider = StateProvider<String>((ref) => '');

// Debounced search query - waits 300ms after user stops typing
final debouncedSearchQueryProvider = FutureProvider<String>((ref) async {
  final query = ref.watch(searchQueryProvider);

  // Don't debounce empty queries
  if (query.isEmpty) return '';

  // Don't debounce very short queries
  if (query.length < 2) return '';

  // Wait for 300ms before executing search
  await Future.delayed(const Duration(milliseconds: 300));

  // Check if query is still the same after debounce
  final currentQuery = ref.read(searchQueryProvider);
  if (currentQuery != query) {
    throw Exception('Query changed during debounce');
  }

  return query;
});

final searchResultsProvider = FutureProvider<List<Ayah>>((ref) async {
  final debouncedQuery = await ref
      .watch(debouncedSearchQueryProvider.future)
      .catchError((_) => '');
  if (debouncedQuery.isEmpty) return [];

  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.searchAyahs(debouncedQuery);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (ayahs) => ayahs,
  );
});

// Search result types
enum SearchResultType { surah, ayah }

// Unified search result
class SearchResult {
  final SearchResultType type;
  final Surah? surah;
  final Ayah? ayah;
  final String? surahNameArabic;
  final String? surahNameEnglish;

  const SearchResult.surah(Surah s)
    : type = SearchResultType.surah,
      surah = s,
      ayah = null,
      surahNameArabic = null,
      surahNameEnglish = null;

  const SearchResult.ayah(Ayah a, {String? nameArabic, String? nameEnglish})
    : type = SearchResultType.ayah,
      surah = null,
      ayah = a,
      surahNameArabic = nameArabic,
      surahNameEnglish = nameEnglish;
}

// Surah search results provider
final surahSearchResultsProvider = FutureProvider<List<Surah>>((ref) async {
  final debouncedQuery = await ref
      .watch(debouncedSearchQueryProvider.future)
      .catchError((_) => '');
  if (debouncedQuery.isEmpty) return [];

  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.searchSurahs(debouncedQuery);
  return result.fold((failure) => [], (surahs) => surahs);
});

// Combined search results (surahs first, then ayahs)
final combinedSearchResultsProvider = FutureProvider<List<SearchResult>>((
  ref,
) async {
  final debouncedQuery = await ref
      .watch(debouncedSearchQueryProvider.future)
      .catchError((_) => '');
  if (debouncedQuery.isEmpty) return [];

  // Get surah and ayah results in parallel
  final surahsFuture = ref.watch(surahSearchResultsProvider.future);
  final ayahsFuture = ref.watch(searchResultsProvider.future);
  final allSurahsFuture = ref.watch(surahsProvider.future);

  final results = await Future.wait([
    surahsFuture,
    ayahsFuture,
    allSurahsFuture,
  ]);
  final surahs = results[0] as List<Surah>;
  final ayahs = results[1] as List<Ayah>;
  final allSurahs = results[2] as List<Surah>;

  // Map surah id to surah for quick lookup
  final surahMap = {for (var s in allSurahs) s.id: s};

  final combinedResults = <SearchResult>[];

  // Add surah results first
  for (final surah in surahs) {
    combinedResults.add(SearchResult.surah(surah));
  }

  // Add ayah results
  for (final ayah in ayahs) {
    final surah = surahMap[ayah.surahId];
    combinedResults.add(
      SearchResult.ayah(
        ayah,
        nameArabic: surah?.nameArabic ?? '',
        nameEnglish: surah?.nameEnglish ?? 'Surah ${ayah.surahId}',
      ),
    );
  }

  return combinedResults;
});

// Data initialization provider
final dataInitializationProvider = FutureProvider<void>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  // Avoid full API sync on startup; it can take a very long time and
  // keep splash in a "loading forever" state while fetching all chapters.
  final result = await repository.initializeData();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (_) => null,
  );
});

// Has data provider
final hasDataProvider = FutureProvider<bool>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.hasData();
  return result.fold((failure) => false, (hasData) => hasData);
});

// Daily verses provider - 3 random verses that refresh on each app start
// Using autoDispose to get new verses each time the provider is first read
final dailyVersesProvider = FutureProvider.autoDispose<List<DailyVerseInfo>>((
  ref,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final translationId = ref.watch(translationLanguageProvider);

  // Get 3 random ayahs (empty list if DB/API setup fails — avoid crashing the shell).
  final ayahsResult = await repository.getRandomAyahs(3);
  final ayahs = ayahsResult.fold<List<Ayah>>((_) => [], (list) => list);
  if (ayahs.isEmpty) return [];

  final List<DailyVerseInfo> verses = [];
  for (final ayah in ayahs) {
    final surahResult = await repository.getSurahById(ayah.surahId);
    final surahName = surahResult.fold(
      (_) => 'Surah ${ayah.surahId}',
      (surah) => surah.nameEnglish,
    );
    final verseKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';
    final verseWithTranslationResult = await repository.fetchVerseByKeyFromApi(
      verseKey,
      translations: translationId.toString(),
      words: false,
    );
    final translatedText = verseWithTranslationResult.fold(
      (_) => ayah.textSimple ?? ayah.textArabic,
      (verse) {
        if (verse.translations != null && verse.translations!.isNotEmpty) {
          return verse.translations!.first.text;
        }
        return ayah.textSimple ?? ayah.textArabic;
      },
    );
    verses.add(
      DailyVerseInfo(
        ayah: ayah,
        surahName: surahName,
        translation: translatedText,
      ),
    );
  }
  return verses;
});

// Data class to hold verse with surah name
class DailyVerseInfo {
  final Ayah ayah;
  final String surahName;
  final String translation;

  const DailyVerseInfo({
    required this.ayah,
    required this.surahName,
    required this.translation,
  });
}
