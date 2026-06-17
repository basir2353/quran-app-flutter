import 'package:quran_app/core/network/api_service.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/chapter_api_model.dart';
import 'package:quran_app/data/models/api/juz_api_model.dart';
import 'package:quran_app/data/models/api/search_api_model.dart';
import 'package:quran_app/data/models/api/translation_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/data/models/ayah_model.dart';
import 'package:quran_app/data/models/surah_model.dart';

/// Abstract interface for remote Quran data source
abstract class QuranRemoteDataSource {
  /// Get all chapters from API
  Future<List<SurahModel>> getChapters({String language = 'en'});

  /// Get a specific chapter by ID
  Future<SurahModel> getChapter(int chapterId, {String language = 'en'});

  /// Get chapter info
  Future<ChapterInfoModel> getChapterInfo(
    int chapterId, {
    String language = 'en',
  });

  /// Get verses by chapter
  Future<VersesResponse> getVersesByChapter(
    int chapterNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
    int? audio,
  });

  /// Get all verses for a chapter (handles pagination)
  Future<List<AyahModel>> getAllVersesByChapter(int chapterNumber);

  /// Get verses by page
  Future<VersesResponse> getVersesByPage(
    int pageNumber, {
    String language = 'en',
    bool words = true,
    String? translations,
  });

  /// Get verses by juz
  Future<VersesResponse> getVersesByJuz(
    int juzNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
  });

  /// Get a specific verse by key
  Future<VerseApiModel> getVerseByKey(
    String verseKey, {
    String language = 'en',
    bool words = true,
    String? translations,
    int? audio,
  });

  /// Get a random verse
  Future<VerseApiModel> getRandomVerse({
    String language = 'en',
    bool words = true,
    String? translations,
  });

  /// Get all juz
  Future<List<JuzApiModel>> getAllJuz();

  /// Search the Quran
  Future<SearchResultApiModel> search(
    String query, {
    int size = 20,
    int page = 0,
    String language = 'en',
  });

  /// Get available reciters
  Future<List<ReciterApiModel>> getReciters({String language = 'en'});

  /// Get chapter audio
  Future<ChapterAudioApiModel> getChapterAudio(
    int reciterId,
    int chapterNumber, {
    bool segments = false,
  });

  /// Get available translations
  Future<List<TranslationResourceApiModel>> getTranslations({
    String language = 'en',
  });

  /// Get available tafsirs
  Future<List<TafsirResourceApiModel>> getTafsirs({String language = 'en'});

  /// Get tafsir for a verse
  Future<TafsirContentApiModel> getVerseTafsir(
    int tafsirId,
    String verseKey, {
    String languageCode = 'en',
  });
}

/// Implementation of QuranRemoteDataSource
class QuranRemoteDataSourceImpl implements QuranRemoteDataSource {
  final ApiService _apiService;

  QuranRemoteDataSourceImpl({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  @override
  Future<List<SurahModel>> getChapters({String language = 'en'}) async {
    final chapters = await _apiService.getChapters(language: language);
    return chapters.map((c) => c.toSurahModel()).toList();
  }

  @override
  Future<SurahModel> getChapter(int chapterId, {String language = 'en'}) async {
    final chapter = await _apiService.getChapter(chapterId, language: language);
    return chapter.toSurahModel();
  }

  @override
  Future<ChapterInfoModel> getChapterInfo(
    int chapterId, {
    String language = 'en',
  }) async {
    return _apiService.getChapterInfo(chapterId, language: language);
  }

  @override
  Future<VersesResponse> getVersesByChapter(
    int chapterNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
    int? audio,
  }) async {
    return _apiService.getVersesByChapter(
      chapterNumber,
      language: language,
      words: words,
      page: page,
      perPage: perPage,
      translations: translations,
      audio: audio,
    );
  }

  @override
  Future<List<AyahModel>> getAllVersesByChapter(int chapterNumber) async {
    final allVerses = <AyahModel>[];
    int page = 1;
    bool hasMore = true;

    while (hasMore) {
      final response = await _apiService.getVersesByChapter(
        chapterNumber,
        page: page,
        perPage: 50,
        words: false, // Don't need word-level data for local storage
      );

      allVerses.addAll(response.verses.map((v) => v.toAyahModel()));
      hasMore = response.hasMore;
      page++;
    }

    return allVerses;
  }

  @override
  Future<VersesResponse> getVersesByPage(
    int pageNumber, {
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    return _apiService.getVersesByPage(
      pageNumber,
      language: language,
      words: words,
      translations: translations,
    );
  }

  @override
  Future<VersesResponse> getVersesByJuz(
    int juzNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
  }) async {
    return _apiService.getVersesByJuz(
      juzNumber,
      language: language,
      words: words,
      page: page,
      perPage: perPage,
      translations: translations,
    );
  }

  @override
  Future<VerseApiModel> getVerseByKey(
    String verseKey, {
    String language = 'en',
    bool words = true,
    String? translations,
    int? audio,
  }) async {
    return _apiService.getVerseByKey(
      verseKey,
      language: language,
      words: words,
      translations: translations,
      audio: audio,
    );
  }

  @override
  Future<VerseApiModel> getRandomVerse({
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    return _apiService.getRandomVerse(
      language: language,
      words: words,
      translations: translations,
    );
  }

  @override
  Future<List<JuzApiModel>> getAllJuz() async {
    return _apiService.getAllJuz();
  }

  @override
  Future<SearchResultApiModel> search(
    String query, {
    int size = 20,
    int page = 0,
    String language = 'en',
  }) async {
    return _apiService.search(
      query,
      size: size,
      page: page,
      language: language,
    );
  }

  @override
  Future<List<ReciterApiModel>> getReciters({String language = 'en'}) async {
    return _apiService.getReciters(language: language);
  }

  @override
  Future<ChapterAudioApiModel> getChapterAudio(
    int reciterId,
    int chapterNumber, {
    bool segments = false,
  }) async {
    return _apiService.getChapterAudio(
      reciterId,
      chapterNumber,
      segments: segments,
    );
  }

  @override
  Future<List<TranslationResourceApiModel>> getTranslations({
    String language = 'en',
  }) async {
    return _apiService.getTranslations(language: language);
  }

  @override
  Future<List<TafsirResourceApiModel>> getTafsirs({
    String language = 'en',
  }) async {
    return _apiService.getTafsirs(language: language);
  }

  @override
  Future<TafsirContentApiModel> getVerseTafsir(
    int tafsirId,
    String verseKey, {
    String languageCode = 'en',
  }) async {
    return _apiService.getVerseTafsir(
      tafsirId,
      verseKey,
      languageCode: languageCode,
    );
  }
}
