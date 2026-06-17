import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/chapter_api_model.dart';
import 'package:quran_app/data/models/api/juz_api_model.dart';
import 'package:quran_app/data/models/api/search_api_model.dart';
import 'package:quran_app/data/models/api/translation_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/juz.dart';
import 'package:quran_app/domain/entities/surah.dart';

abstract class QuranRepository {
  // ==================== LOCAL DATA (Offline) ====================
  ResultFuture<List<Surah>> getAllSurahs();
  ResultFuture<Surah> getSurahById(int id);
  ResultFuture<List<Ayah>> getAyahsBySurah(int surahId);
  ResultFuture<List<Ayah>> getAyahsByPage(int page);
  ResultFuture<List<Ayah>> getAyahsByJuz(int juz);
  ResultFuture<List<Juz>> getAllJuz();
  ResultFuture<Ayah> getAyahById(int id);
  ResultFuture<List<Ayah>> searchAyahs(String query);
  ResultFuture<List<Surah>> searchSurahs(String query);
  ResultFuture<List<Ayah>> getRandomAyahs(int count);
  ResultFuture<void> initializeData();
  ResultFuture<bool> hasData();

  // ==================== REMOTE DATA (API) ====================

  /// Fetch chapters from API and optionally cache locally
  ResultFuture<List<Surah>> fetchChaptersFromApi({String language = 'en'});

  /// Fetch verses by chapter from API with rich data (translations, audio, words)
  ResultFuture<List<VerseApiModel>> fetchVersesByChapterFromApi(
    int chapterNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
    int? audio,
  });

  /// Fetch verses by page from API
  ResultFuture<List<VerseApiModel>> fetchVersesByPageFromApi(
    int pageNumber, {
    String language = 'en',
    bool words = true,
    String? translations,
  });

  /// Fetch verses by juz from API
  ResultFuture<List<VerseApiModel>> fetchVersesByJuzFromApi(
    int juzNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
  });

  /// Fetch a specific verse by key from API
  ResultFuture<VerseApiModel> fetchVerseByKeyFromApi(
    String verseKey, {
    String language = 'en',
    bool words = true,
    String? translations,
    int? audio,
  });

  /// Fetch a random verse from API
  ResultFuture<VerseApiModel> fetchRandomVerseFromApi({
    String language = 'en',
    bool words = true,
    String? translations,
  });

  /// Get chapter info from API
  ResultFuture<ChapterInfoModel> getChapterInfo(
    int chapterId, {
    String language = 'en',
  });

  /// Get all juz from API
  ResultFuture<List<JuzApiModel>> getAllJuzFromApi();

  /// Search Quran using API
  ResultFuture<SearchResultApiModel> searchFromApi(
    String query, {
    int size = 20,
    int page = 0,
    String language = 'en',
  });

  // ==================== AUDIO ====================

  /// Get available reciters from API
  ResultFuture<List<ReciterApiModel>> getReciters({String language = 'en'});

  /// Get chapter audio from API
  ResultFuture<ChapterAudioApiModel> getChapterAudio(
    int reciterId,
    int chapterNumber, {
    bool segments = false,
  });

  // ==================== TRANSLATIONS & TAFSIRS ====================

  /// Get available translations from API
  ResultFuture<List<TranslationResourceApiModel>> getTranslations({
    String language = 'en',
  });

  /// Get available tafsirs from API
  ResultFuture<List<TafsirResourceApiModel>> getTafsirs({
    String language = 'en',
  });

  /// Get tafsir for a verse from API
  ResultFuture<TafsirContentApiModel> getVerseTafsir(
    int tafsirId,
    String verseKey, {
    String languageCode = 'en',
  });

  // ==================== SYNC ====================

  /// Sync data from API to local database
  ResultFuture<void> syncDataFromApi();

  /// Initialize data from API (first time setup)
  ResultFuture<void> initializeDataFromApi();
}
