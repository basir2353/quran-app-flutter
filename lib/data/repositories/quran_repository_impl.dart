import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:quran_app/core/errors/exceptions.dart';
import 'package:quran_app/core/errors/failures.dart';
import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/datasources/local/quran_local_datasource.dart';
import 'package:quran_app/data/datasources/remote/quran_remote_datasource.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/chapter_api_model.dart';
import 'package:quran_app/data/models/api/juz_api_model.dart';
import 'package:quran_app/data/models/api/search_api_model.dart';
import 'package:quran_app/data/models/api/translation_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/data/models/ayah_model.dart';
import 'package:quran_app/data/models/surah_model.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/juz.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/domain/repositories/quran_repository.dart';

/// Arabic names for each Juz (first word/phrase of the Juz)
const Map<int, String> _juzArabicNames = {
  1: 'آلم',
  2: 'سَيَقُولُ',
  3: 'تِلْكَ الرُّسُلُ',
  4: 'لَنْ تَنَالُوا',
  5: 'وَالْمُحْصَنَاتُ',
  6: 'لَا يُحِبُّ اللَّهُ',
  7: 'وَإِذَا سَمِعُوا',
  8: 'وَلَوْ أَنَّنَا',
  9: 'قَالَ الْمَلَأُ',
  10: 'وَاعْلَمُوا',
  11: 'يَعْتَذِرُونَ',
  12: 'وَمَا مِنْ دَابَّةٍ',
  13: 'وَمَا أُبَرِّئُ',
  14: 'رُبَمَا',
  15: 'سُبْحَانَ الَّذِي',
  16: 'قَالَ أَلَمْ',
  17: 'اقْتَرَبَ',
  18: 'قَدْ أَفْلَحَ',
  19: 'وَقَالَ الَّذِينَ',
  20: 'أَمَّنْ خَلَقَ',
  21: 'اتْلُ مَا أُوحِيَ',
  22: 'وَمَنْ يَقْنُتْ',
  23: 'وَمَا لِيَ',
  24: 'فَمَنْ أَظْلَمُ',
  25: 'إِلَيْهِ يُرَدُّ',
  26: 'حم',
  27: 'قَالَ فَمَا خَطْبُكُمْ',
  28: 'قَدْ سَمِعَ اللَّهُ',
  29: 'تَبَارَكَ',
  30: 'عَمَّ',
};

class QuranRepositoryImpl implements QuranRepository {
  final QuranLocalDataSource _localDataSource;
  final QuranRemoteDataSource? _remoteDataSource;

  QuranRepositoryImpl({
    required QuranLocalDataSource localDataSource,
    QuranRemoteDataSource? remoteDataSource,
  }) : _localDataSource = localDataSource,
       _remoteDataSource = remoteDataSource;

  // ==================== LOCAL DATA (Offline) ====================

  @override
  ResultFuture<List<Surah>> getAllSurahs() async {
    try {
      final surahs = await _localDataSource.getAllSurahs();
      return Right(surahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<Surah> getSurahById(int id) async {
    try {
      final surah = await _localDataSource.getSurahById(id);
      return Right(surah);
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(message: e.message));
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Ayah>> getAyahsBySurah(int surahId) async {
    try {
      final ayahs = await _localDataSource.getAyahsBySurah(surahId);
      return Right(ayahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Ayah>> getAyahsByPage(int page) async {
    try {
      final ayahs = await _localDataSource.getAyahsByPage(page);
      return Right(ayahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Ayah>> getAyahsByJuz(int juz) async {
    try {
      final ayahs = await _localDataSource.getAyahsByJuz(juz);
      return Right(ayahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Juz>> getAllJuz() async {
    try {
      final juzMetadata = await _localDataSource.getAllJuzMetadata();
      final juzList = juzMetadata.map((data) {
        final id = data['id'] as int;
        return Juz(
          id: id,
          nameArabic: _juzArabicNames[id] ?? 'جزء $id',
          startSurah: data['start_surah'] as int,
          startAyah: data['start_ayah'] as int,
          endSurah: data['end_surah'] as int,
          endAyah: data['end_ayah'] as int,
          totalAyahs: data['total_ayahs'] as int,
        );
      }).toList();
      return Right(juzList);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<Ayah> getAyahById(int id) async {
    try {
      final ayah = await _localDataSource.getAyahById(id);
      return Right(ayah);
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(message: e.message));
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Ayah>> searchAyahs(String query) async {
    try {
      final ayahs = await _localDataSource.searchAyahs(query);
      return Right(ayahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Surah>> searchSurahs(String query) async {
    try {
      final surahs = await _localDataSource.searchSurahs(query);
      return Right(surahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<Ayah>> getRandomAyahs(int count) async {
    try {
      final ayahs = await _localDataSource.getRandomAyahs(count);
      return Right(ayahs);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<bool> hasData() async {
    try {
      final hasData = await _localDataSource.hasData();
      return Right(hasData);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<void> initializeData() async {
    try {
      // Check if complete data already exists (114 surahs and 6236 ayahs)
      final hasCompleteData = await _localDataSource.hasCompleteData();
      if (hasCompleteData) {
        return const Right(null);
      }

      // Clear any existing incomplete data
      final hasData = await _localDataSource.hasData();
      if (hasData) {
        await _localDataSource.clearQuranData();
      }

      // Load and parse JSON data from assets (uses background isolate via compute)
      await _loadSurahsFromAssets();
      await _loadAyahsFromAssets();

      return const Right(null);
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } on ParsingException catch (e) {
      return Left(ParsingFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: 'Failed to initialize data: $e'));
    }
  }

  Future<void> _loadSurahsFromAssets() async {
    try {
      final String jsonString = await rootBundle.loadString(
        'assets/json/surahs.json',
      );
      // Parse JSON on a background isolate to keep the UI responsive
      final List<SurahModel> surahs = await compute(
        _parseSurahsJson,
        jsonString,
      );
      await _localDataSource.insertSurahs(surahs);
    } catch (e) {
      throw ParsingException(message: 'Failed to parse surahs JSON: $e');
    }
  }

  Future<void> _loadAyahsFromAssets() async {
    try {
      final String jsonString = await rootBundle.loadString(
        'assets/json/ayahs.json',
      );
      // Parse 2.5MB JSON on a background isolate to keep the UI thread responsive
      final List<AyahModel> ayahs = await compute(_parseAyahsJson, jsonString);

      // Insert in batches for better performance
      const batchSize = 500;
      for (var i = 0; i < ayahs.length; i += batchSize) {
        final end = (i + batchSize < ayahs.length)
            ? i + batchSize
            : ayahs.length;
        await _localDataSource.insertAyahs(ayahs.sublist(i, end));
      }
    } catch (e) {
      throw ParsingException(message: 'Failed to parse ayahs JSON: $e');
    }
  }

  // ==================== REMOTE DATA (API) ====================

  @override
  ResultFuture<List<Surah>> fetchChaptersFromApi({
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final chapters = await _remoteDataSource!.getChapters(language: language);
      return Right(chapters);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<VerseApiModel>> fetchVersesByChapterFromApi(
    int chapterNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
    int? audio,
  }) async {
    try {
      _ensureRemoteDataSource();
      final response = await _remoteDataSource!.getVersesByChapter(
        chapterNumber,
        language: language,
        words: words,
        page: page,
        perPage: perPage,
        translations: translations,
        audio: audio,
      );
      return Right(response.verses);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<VerseApiModel>> fetchVersesByPageFromApi(
    int pageNumber, {
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    try {
      _ensureRemoteDataSource();
      final response = await _remoteDataSource!.getVersesByPage(
        pageNumber,
        language: language,
        words: words,
        translations: translations,
      );
      return Right(response.verses);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<VerseApiModel>> fetchVersesByJuzFromApi(
    int juzNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
  }) async {
    try {
      _ensureRemoteDataSource();
      final response = await _remoteDataSource!.getVersesByJuz(
        juzNumber,
        language: language,
        words: words,
        page: page,
        perPage: perPage,
        translations: translations,
      );
      return Right(response.verses);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<VerseApiModel> fetchVerseByKeyFromApi(
    String verseKey, {
    String language = 'en',
    bool words = true,
    String? translations,
    int? audio,
  }) async {
    try {
      _ensureRemoteDataSource();
      final verse = await _remoteDataSource!.getVerseByKey(
        verseKey,
        language: language,
        words: words,
        translations: translations,
        audio: audio,
      );
      return Right(verse);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<VerseApiModel> fetchRandomVerseFromApi({
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    try {
      _ensureRemoteDataSource();
      final verse = await _remoteDataSource!.getRandomVerse(
        language: language,
        words: words,
        translations: translations,
      );
      return Right(verse);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<ChapterInfoModel> getChapterInfo(
    int chapterId, {
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final info = await _remoteDataSource!.getChapterInfo(
        chapterId,
        language: language,
      );
      return Right(info);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<JuzApiModel>> getAllJuzFromApi() async {
    try {
      _ensureRemoteDataSource();
      final juz = await _remoteDataSource!.getAllJuz();
      return Right(juz);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<SearchResultApiModel> searchFromApi(
    String query, {
    int size = 20,
    int page = 0,
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final result = await _remoteDataSource!.search(
        query,
        size: size,
        page: page,
        language: language,
      );
      return Right(result);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  // ==================== AUDIO ====================

  @override
  ResultFuture<List<ReciterApiModel>> getReciters({
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final reciters = await _remoteDataSource!.getReciters(language: language);
      return Right(reciters);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<ChapterAudioApiModel> getChapterAudio(
    int reciterId,
    int chapterNumber, {
    bool segments = false,
  }) async {
    try {
      _ensureRemoteDataSource();
      final audio = await _remoteDataSource!.getChapterAudio(
        reciterId,
        chapterNumber,
        segments: segments,
      );
      return Right(audio);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  // ==================== TRANSLATIONS & TAFSIRS ====================

  @override
  ResultFuture<List<TranslationResourceApiModel>> getTranslations({
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final translations = await _remoteDataSource!.getTranslations(
        language: language,
      );
      return Right(translations);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<List<TafsirResourceApiModel>> getTafsirs({
    String language = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final tafsirs = await _remoteDataSource!.getTafsirs(language: language);
      return Right(tafsirs);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  @override
  ResultFuture<TafsirContentApiModel> getVerseTafsir(
    int tafsirId,
    String verseKey, {
    String languageCode = 'en',
  }) async {
    try {
      _ensureRemoteDataSource();
      final tafsir = await _remoteDataSource!.getVerseTafsir(
        tafsirId,
        verseKey,
        languageCode: languageCode,
      );
      return Right(tafsir);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: e.toString()));
    }
  }

  // ==================== SYNC ====================

  @override
  ResultFuture<void> syncDataFromApi() async {
    try {
      _ensureRemoteDataSource();
      final remoteSource = _remoteDataSource!;

      // Fetch chapters from API
      final chapters = await remoteSource.getChapters();

      // Update local database
      await _localDataSource.insertSurahs(chapters);

      // Fetch and update verses for each chapter
      for (final chapter in chapters) {
        final verses = await remoteSource.getAllVersesByChapter(chapter.id);
        await _localDataSource.insertAyahs(verses);
      }

      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on DatabaseException catch (e) {
      return Left(DatabaseFailure(message: e.message));
    } catch (e) {
      return Left(UnexpectedFailure(message: 'Failed to sync data: $e'));
    }
  }

  @override
  ResultFuture<void> initializeDataFromApi() async {
    try {
      // Check if data already exists locally
      final hasData = await _localDataSource.hasData();
      if (hasData) {
        return const Right(null);
      }

      // Try to fetch from API
      if (_remoteDataSource != null) {
        return syncDataFromApi();
      }

      // Fallback to local assets
      return initializeData();
    } catch (e) {
      // Fallback to local assets on any error
      return initializeData();
    }
  }

  void _ensureRemoteDataSource() {
    if (_remoteDataSource == null) {
      throw NetworkException(message: 'Remote data source not available');
    }
  }
}

// ==================== Top-level helpers for compute() ====================
// These must be top-level (outside any class) for Flutter's compute() to work.

List<SurahModel> _parseSurahsJson(String jsonString) {
  final List<dynamic> jsonList = json.decode(jsonString) as List<dynamic>;
  return jsonList
      .map((e) => SurahModel.fromJson(e as Map<String, dynamic>))
      .toList();
}

List<AyahModel> _parseAyahsJson(String jsonString) {
  final List<dynamic> jsonList = json.decode(jsonString) as List<dynamic>;
  return jsonList
      .map((e) => AyahModel.fromJson(e as Map<String, dynamic>))
      .toList();
}
