import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/chapter_api_model.dart';
import 'package:quran_app/data/models/api/juz_api_model.dart';
import 'package:quran_app/data/models/api/search_api_model.dart';
import 'package:quran_app/data/models/api/translation_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

// ==================== CHAPTERS FROM API ====================

/// Fetch chapters from API
final chaptersFromApiProvider = FutureProvider<List<Surah>>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.fetchChaptersFromApi();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (chapters) => chapters,
  );
});

/// Get chapter info from API
final chapterInfoProvider = FutureProvider.family<ChapterInfoModel, int>((
  ref,
  chapterId,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getChapterInfo(chapterId);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (info) => info,
  );
});

// ==================== VERSES FROM API ====================

/// Parameters for fetching verses
class VerseParams {
  final int chapterNumber;
  final String language;
  final bool words;
  final int page;
  final int perPage;
  final String? translations;
  final int? audio;

  const VerseParams({
    required this.chapterNumber,
    this.language = 'en',
    this.words = true,
    this.page = 1,
    this.perPage = 50,
    this.translations,
    this.audio,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VerseParams &&
          chapterNumber == other.chapterNumber &&
          language == other.language &&
          words == other.words &&
          page == other.page &&
          perPage == other.perPage &&
          translations == other.translations &&
          audio == other.audio;

  @override
  int get hashCode =>
      chapterNumber.hashCode ^
      language.hashCode ^
      words.hashCode ^
      page.hashCode ^
      perPage.hashCode ^
      translations.hashCode ^
      audio.hashCode;
}

/// Fetch verses by chapter from API with rich data
final versesFromApiProvider =
    FutureProvider.family<List<VerseApiModel>, VerseParams>((
      ref,
      params,
    ) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.fetchVersesByChapterFromApi(
        params.chapterNumber,
        language: params.language,
        words: params.words,
        page: params.page,
        perPage: params.perPage,
        translations: params.translations,
        audio: params.audio,
      );
      return result.fold(
        (failure) => throw Exception(failure.message),
        (verses) => verses,
      );
    });

/// Fetch verses by page from API
final versesByPageFromApiProvider =
    FutureProvider.family<List<VerseApiModel>, int>((ref, pageNumber) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.fetchVersesByPageFromApi(pageNumber);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (verses) => verses,
      );
    });

/// Fetch verses by juz from API
final versesByJuzFromApiProvider =
    FutureProvider.family<List<VerseApiModel>, int>((ref, juzNumber) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.fetchVersesByJuzFromApi(juzNumber);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (verses) => verses,
      );
    });

/// Fetch a specific verse by key from API
final verseByKeyProvider = FutureProvider.family<VerseApiModel, String>((
  ref,
  verseKey,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.fetchVerseByKeyFromApi(verseKey);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (verse) => verse,
  );
});

/// Fetch a random verse from API (verse of the day)
final randomVerseProvider = FutureProvider<VerseApiModel>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final translationId = ref.watch(translationLanguageProvider);
  final result = await repository.fetchRandomVerseFromApi(
    translations: translationId.toString(),
  );
  return result.fold(
    (failure) => throw Exception(failure.message),
    (verse) => verse,
  );
});

// ==================== JUZ FROM API ====================

/// Get all juz from API
final juzListProvider = FutureProvider<List<JuzApiModel>>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getAllJuzFromApi();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (juz) => juz,
  );
});

// ==================== SEARCH FROM API ====================

/// Search parameters
class SearchParams {
  final String query;
  final int size;
  final int page;
  final String language;

  const SearchParams({
    required this.query,
    this.size = 20,
    this.page = 0,
    this.language = 'en',
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchParams &&
          query == other.query &&
          size == other.size &&
          page == other.page &&
          language == other.language;

  @override
  int get hashCode =>
      query.hashCode ^ size.hashCode ^ page.hashCode ^ language.hashCode;
}

/// Search query state
final apiSearchQueryProvider = StateProvider<String>((ref) => '');

/// Search results from API
final apiSearchResultsProvider = FutureProvider<SearchResultApiModel?>((
  ref,
) async {
  final query = ref.watch(apiSearchQueryProvider);
  if (query.isEmpty) return null;

  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.searchFromApi(query);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (searchResult) => searchResult,
  );
});

// ==================== AUDIO ====================

/// Additional reciters available via the quran.com chapter_recitations API
/// but not returned by the /resources/recitations endpoint.
final _extraReciters = <ReciterApiModel>[
  ReciterApiModel(id: 13, reciterName: 'Saad Al-Ghamdi'),
  ReciterApiModel(id: 14, reciterName: 'Faris Abbad'),
  ReciterApiModel(id: 18, reciterName: 'Salah Bukhatir'),
  ReciterApiModel(id: 19, reciterName: 'Ahmad bin Ali Al-Ajamy'),
  ReciterApiModel(id: 22, reciterName: 'Muhammad Ayyoub'),
  ReciterApiModel(id: 43, reciterName: 'Salah Al-Budair'),
  ReciterApiModel(id: 52, reciterName: 'Maher Al-Muaiqly'),
  ReciterApiModel(id: 103, reciterName: 'Ibrahim Al-Akhdar'),
  ReciterApiModel(id: 109, reciterName: 'Abdur Rashid Sufi'),
  ReciterApiModel(id: 158, reciterName: 'Ali Jabir'),
  ReciterApiModel(id: 162, reciterName: 'Abdullah Al-Juhany'),
  ReciterApiModel(id: 163, reciterName: 'Abdullah Basfar'),
  ReciterApiModel(id: 167, reciterName: 'Ali Hudhaify'),
];

/// Get list of reciters (API reciters merged with extended reciter list)
final recitersProvider = FutureProvider<List<ReciterApiModel>>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getReciters();
  return result.fold((failure) => List<ReciterApiModel>.from(_extraReciters), (
    apiReciters,
  ) {
    final apiIds = apiReciters.map((r) => r.id).toSet();
    return [
      ...apiReciters,
      ..._extraReciters.where((r) => !apiIds.contains(r.id)),
    ];
  });
});

/// Selected reciter state
final selectedReciterIdProvider = StateProvider<int?>((ref) => null);

/// Audio parameters
class AudioParams {
  final int reciterId;
  final int chapterNumber;
  final bool segments;

  const AudioParams({
    required this.reciterId,
    required this.chapterNumber,
    this.segments = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioParams &&
          reciterId == other.reciterId &&
          chapterNumber == other.chapterNumber &&
          segments == other.segments;

  @override
  int get hashCode =>
      reciterId.hashCode ^ chapterNumber.hashCode ^ segments.hashCode;
}

/// Get chapter audio from API
final chapterAudioProvider =
    FutureProvider.family<ChapterAudioApiModel, AudioParams>((
      ref,
      params,
    ) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.getChapterAudio(
        params.reciterId,
        params.chapterNumber,
        segments: params.segments,
      );
      return result.fold(
        (failure) => throw Exception(failure.message),
        (audio) => audio,
      );
    });

// ==================== TRANSLATIONS ====================

/// Get available translations
final translationsProvider = FutureProvider<List<TranslationResourceApiModel>>((
  ref,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getTranslations();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (translations) => translations,
  );
});

/// Provider for verses with translations for a specific surah
final versesWithTranslationProvider =
    FutureProvider.family<List<VerseApiModel>, int>((ref, surahId) async {
      final repository = ref.watch(quranRepositoryProvider);
      final translationId = ref.watch(translationLanguageProvider);

      final result = await repository.fetchVersesByChapterFromApi(
        surahId,
        translations: translationId.toString(),
        words: false, // Don't need word-by-word for this view
        perPage: 300, // Get all verses in one request
      );

      return result.fold(
        (failure) => throw Exception(failure.message),
        (verses) => verses,
      );
    });

// ==================== TAFSIRS ====================

/// Get available tafsirs
final tafsirsProvider = FutureProvider<List<TafsirResourceApiModel>>((
  ref,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.getTafsirs();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (tafsirs) => tafsirs,
  );
});

/// Get available tafsirs for a specific language
final tafsirsForLanguageProvider =
    FutureProvider.family<List<TafsirResourceApiModel>, String>((
      ref,
      languageCode,
    ) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.getTafsirs(language: languageCode);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (tafsirs) => tafsirs,
      );
    });

/// Default tafsir ID based on current translation language.
/// Falls back to English Ibn Kathir (169) when no tafsir exists for that language.
final defaultTafsirIdForTranslationProvider = FutureProvider<int>((ref) async {
  final translationId = ref.watch(translationLanguageProvider);
  final languageCode =
      AppConstants.translationIdToLanguageCode[translationId] ?? 'en';

  try {
    final tafsirs = await ref.watch(
      tafsirsForLanguageProvider(languageCode).future,
    );
    if (tafsirs.isNotEmpty) {
      return tafsirs.first.id;
    }
  } catch (_) {
    // Fall through to fallback
  }
  return AppConstants.defaultTafsirId;
});

/// Selected tafsir ID state
final selectedTafsirIdProvider = StateProvider<int?>((ref) => null);

/// Tafsir parameters
class TafsirParams {
  final int tafsirId;
  final String verseKey;
  final String languageCode;

  const TafsirParams({
    required this.tafsirId,
    required this.verseKey,
    this.languageCode = 'en',
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TafsirParams &&
          tafsirId == other.tafsirId &&
          verseKey == other.verseKey &&
          languageCode == other.languageCode;

  @override
  int get hashCode =>
      tafsirId.hashCode ^ verseKey.hashCode ^ languageCode.hashCode;
}

/// Get tafsir for a verse
final verseTafsirProvider =
    FutureProvider.family<TafsirContentApiModel, TafsirParams>((
      ref,
      params,
    ) async {
      final repository = ref.watch(quranRepositoryProvider);
      final result = await repository.getVerseTafsir(
        params.tafsirId,
        params.verseKey,
        languageCode: params.languageCode,
      );
      return result.fold(
        (failure) => throw Exception(failure.message),
        (tafsir) => tafsir,
      );
    });

// ==================== SYNC ====================

/// Sync data from API to local database
final syncDataProvider = FutureProvider<void>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.syncDataFromApi();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (_) => null,
  );
});

/// Initialize data from API (first time setup)
final initializeFromApiProvider = FutureProvider<void>((ref) async {
  final repository = ref.watch(quranRepositoryProvider);
  final result = await repository.initializeDataFromApi();
  return result.fold(
    (failure) => throw Exception(failure.message),
    (_) => null,
  );
});
