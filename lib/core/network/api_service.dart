import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:quran_app/core/network/api_config.dart';
import 'package:quran_app/core/network/api_response.dart' show Pagination;
import 'package:quran_app/core/network/dio_client.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/chapter_api_model.dart';
import 'package:quran_app/data/models/api/juz_api_model.dart';
import 'package:quran_app/data/models/api/search_api_model.dart';
import 'package:quran_app/data/models/api/translation_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';

/// API service for making requests to the backend proxy
class ApiService {
  final Dio _dio;

  ApiService() : _dio = DioClient().dio;

  // ==================== CHAPTERS API ====================

  /// Get all chapters (surahs) - Quran.com API v4 returns {chapters: [...]}
  Future<List<ChapterApiModel>> getChapters({String language = 'en'}) async {
    debugPrint(
      '[ApiService] Getting chapters from ${_dio.options.baseUrl}${ApiConfig.chapters}',
    );

    final response = await _dio.get(
      ApiConfig.chapters,
      queryParameters: {'language': language},
    );

    debugPrint('[ApiService] Response received: ${response.statusCode}');

    final data = response.data as Map<String, dynamic>;
    final chaptersList = data['chapters'] as List<dynamic>? ?? [];
    return chaptersList
        .map((json) => ChapterApiModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Get a specific chapter by ID - Quran.com returns {chapter: {...}}
  Future<ChapterApiModel> getChapter(
    int chapterId, {
    String language = 'en',
  }) async {
    final response = await _dio.get(
      '${ApiConfig.chapters}/$chapterId',
      queryParameters: {'language': language},
    );

    final data = response.data as Map<String, dynamic>;
    final chapterJson = data['chapter'] as Map<String, dynamic>? ?? data;
    return ChapterApiModel.fromJson(chapterJson);
  }

  /// Get chapter info (detailed description) - Quran.com returns {chapter_info: {...}}
  Future<ChapterInfoModel> getChapterInfo(
    int chapterId, {
    String language = 'en',
  }) async {
    final response = await _dio.get(
      '${ApiConfig.chapters}/$chapterId/info',
      queryParameters: {'language': language},
    );

    final data = response.data as Map<String, dynamic>;
    final info = data['chapter_info'] as Map<String, dynamic>? ?? data;
    return ChapterInfoModel.fromJson({...info, 'chapter_id': chapterId});
  }

  // ==================== VERSES API ====================

  /// Get verses by chapter - Quran.com v4 uses by_chapter, returns {verses, pagination}
  Future<VersesResponse> getVersesByChapter(
    int chapterNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
    int? audio,
    String? tafsirs,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.verses}/by_chapter/$chapterNumber',
      queryParameters: {
        'language': language,
        'words': words.toString(),
        'page': page,
        'per_page': perPage,
        'fields': 'text_uthmani',
        if (translations != null) 'translations': translations,
        if (audio != null) 'audio': audio,
        if (tafsirs != null) 'tafsirs': tafsirs,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final versesJson = data['verses'] as List<dynamic>? ?? [];
    final paginationJson = data['pagination'] as Map<String, dynamic>?;

    return VersesResponse(
      verses: versesJson
          .map((json) => VerseApiModel.fromJson(json as Map<String, dynamic>))
          .toList(),
      pagination: paginationJson != null
          ? Pagination.fromJson(paginationJson)
          : null,
    );
  }

  /// Get verses by page number - Quran.com v4 uses by_page
  Future<VersesResponse> getVersesByPage(
    int pageNumber, {
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.verses}/by_page/$pageNumber',
      queryParameters: {
        'language': language,
        'words': words.toString(),
        'fields': 'text_uthmani',
        if (translations != null) 'translations': translations,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final versesJson = data['verses'] as List<dynamic>? ?? [];
    final paginationJson = data['pagination'] as Map<String, dynamic>?;

    return VersesResponse(
      verses: versesJson
          .map((json) => VerseApiModel.fromJson(json as Map<String, dynamic>))
          .toList(),
      pagination: paginationJson != null
          ? Pagination.fromJson(paginationJson)
          : null,
    );
  }

  /// Get verses by juz number - Quran.com v4 uses by_juz
  Future<VersesResponse> getVersesByJuz(
    int juzNumber, {
    String language = 'en',
    bool words = true,
    int page = 1,
    int perPage = 50,
    String? translations,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.verses}/by_juz/$juzNumber',
      queryParameters: {
        'language': language,
        'words': words.toString(),
        'page': page,
        'per_page': perPage,
        'fields': 'text_uthmani',
        if (translations != null) 'translations': translations,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final versesJson = data['verses'] as List<dynamic>? ?? [];
    final paginationJson = data['pagination'] as Map<String, dynamic>?;

    return VersesResponse(
      verses: versesJson
          .map((json) => VerseApiModel.fromJson(json as Map<String, dynamic>))
          .toList(),
      pagination: paginationJson != null
          ? Pagination.fromJson(paginationJson)
          : null,
    );
  }

  /// Get a specific verse by key - Quran.com v4 uses by_key
  Future<VerseApiModel> getVerseByKey(
    String verseKey, {
    String language = 'en',
    bool words = true,
    String? translations,
    int? audio,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.verses}/by_key/$verseKey',
      queryParameters: {
        'language': language,
        'words': words.toString(),
        'fields': 'text_uthmani',
        if (translations != null) 'translations': translations,
        if (audio != null) 'audio': audio,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final verseData = data['verse'] as Map<String, dynamic>? ?? data;
    return VerseApiModel.fromJson(verseData);
  }

  /// Get a random verse - Quran.com v4
  Future<VerseApiModel> getRandomVerse({
    String language = 'en',
    bool words = true,
    String? translations,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.verses}/random',
      queryParameters: {
        'language': language,
        'words': words.toString(),
        'fields': 'text_uthmani,text_uthmani_simple',
        if (translations != null) 'translations': translations,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final verseData = data['verse'] as Map<String, dynamic>? ?? data;
    return VerseApiModel.fromJson(verseData);
  }

  // ==================== AUDIO API ====================

  /// Get list of reciters — proxied through backend
  Future<List<ReciterApiModel>> getReciters({String language = 'en'}) async {
    final response = await _dio.get(
      ApiConfig.audio,
      queryParameters: {'language': language},
    );

    final data = response.data as Map<String, dynamic>;
    final recitations = data['recitations'] as List<dynamic>? ?? [];
    return recitations
        .map((json) => ReciterApiModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Get audio for a chapter — proxied through backend
  Future<ChapterAudioApiModel> getChapterAudio(
    int reciterId,
    int chapterNumber, {
    bool segments = false,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.audio}/$reciterId/by_chapter/$chapterNumber',
      queryParameters: {if (segments) 'segments': true},
    );

    final data = response.data as Map<String, dynamic>;
    final audioFile = data['audio_file'] as Map<String, dynamic>? ?? data;
    return ChapterAudioApiModel.fromJson(audioFile);
  }

  // ==================== TRANSLATIONS API ====================

  /// Get available translations - Quran.com returns {translations: [...]}
  Future<List<TranslationResourceApiModel>> getTranslations({
    String language = 'en',
  }) async {
    final response = await _dio.get(
      ApiConfig.translations,
      queryParameters: {'language': language},
    );

    final data = response.data as Map<String, dynamic>;
    final translations = data['translations'] as List<dynamic>? ?? [];
    return translations
        .map(
          (json) => TranslationResourceApiModel.fromJson(
            json as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  // ==================== TAFSIRS API ====================

  /// Get available tafsirs - Quran.com returns {tafsirs: [...]}
  Future<List<TafsirResourceApiModel>> getTafsirs({
    String language = 'en',
  }) async {
    final response = await _dio.get(
      ApiConfig.tafsirs,
      queryParameters: {'language': language},
    );

    final data = response.data as Map<String, dynamic>;
    final tafsirs = data['tafsirs'] as List<dynamic>? ?? [];
    return tafsirs
        .map(
          (json) =>
              TafsirResourceApiModel.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  /// Get tafsir for a verse.
  /// - For Somali/Amharic/Oromo: uses QuranEnc per-ayah translation API.
  /// - For other languages: falls back to QuranAPI tafsir (Ibn Kathir preferred).
  Future<TafsirContentApiModel> getVerseTafsir(
    int tafsirId,
    String verseKey, {
    String languageCode = 'en',
  }) async {
    final parts = verseKey.split(':');
    if (parts.length < 2) throw Exception('Invalid verse key: $verseKey');
    final surahNo = parts[0];
    final ayahNo = parts[1];

    if (languageCode == 'so' || languageCode == 'am' || languageCode == 'om') {
      final quranEnc = Dio(
        BaseOptions(
          baseUrl: 'https://quranenc.com',
          connectTimeout: const Duration(
            milliseconds: ApiConfig.connectTimeout,
          ),
          receiveTimeout: const Duration(
            milliseconds: ApiConfig.receiveTimeout,
          ),
        ),
      );

      final keys = switch (languageCode) {
        'so' => <String>['somali_yacob'],
        'am' => <String>['amharic_sadiq', 'amharic_zain'],
        'om' => <String>['oromo_ababor'],
        _ => <String>[],
      };

      for (final key in keys) {
        try {
          final response = await quranEnc.get(
            '/api/v1/translation/aya/$key/$surahNo/$ayahNo',
          );
          final data = response.data as Map<String, dynamic>;
          final result = data['result'] as Map<String, dynamic>?;
          if (result == null) continue;

          final translation = (result['translation'] as String? ?? '').trim();
          if (translation.isEmpty) continue;
          final footnotes = (result['footnotes'] as String? ?? '').trim();
          final text = footnotes.isEmpty
              ? translation
              : '$translation\n\n$footnotes';

          final sourceName = switch (key) {
            'somali_yacob' => 'Abdullah Hasan Yaqoub',
            'amharic_sadiq' => 'Muhammad Sadiq',
            'amharic_zain' => 'Africa Academy',
            'oromo_ababor' => 'Gali Ababor',
            _ => 'QuranEnc',
          };

          return TafsirContentApiModel(
            id: tafsirId,
            verseKey: verseKey,
            text: text,
            resourceId: tafsirId,
            resourceName: sourceName,
            languageName: languageCode,
          );
        } catch (_) {
          // Try next QuranEnc translation key for this language.
        }
      }
    }

    final tafsirPath = '${surahNo}_$ayahNo';

    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.tafsirBaseUrl,
        connectTimeout: const Duration(milliseconds: ApiConfig.connectTimeout),
        receiveTimeout: const Duration(milliseconds: ApiConfig.receiveTimeout),
      ),
    );

    final response = await dio.get('/api/tafsir/$tafsirPath.json');
    final data = response.data as Map<String, dynamic>;
    final tafsirsList = data['tafsirs'] as List<dynamic>? ?? [];

    if (tafsirsList.isEmpty) {
      throw Exception('No tafsir available for this verse');
    }

    final ibnKathir = tafsirsList.cast<Map<String, dynamic>>().firstWhere(
      (t) =>
          (t['author'] as String? ?? '').toLowerCase().contains('ibn kathir'),
      orElse: () => tafsirsList.first as Map<String, dynamic>,
    );
    final content = ibnKathir['content'] as String? ?? '';
    final author = ibnKathir['author'] as String? ?? 'Tafsir';

    return TafsirContentApiModel(
      id: tafsirId,
      verseKey: verseKey,
      text: content,
      resourceId: tafsirId,
      resourceName: author,
      languageName: 'english',
    );
  }

  // ==================== SEARCH API ====================

  /// Search the Quran - Quran.com returns {search: {...}}
  Future<SearchResultApiModel> search(
    String query, {
    int size = 20,
    int page = 0,
    String language = 'en',
  }) async {
    final response = await _dio.get(
      ApiConfig.search,
      queryParameters: {
        'q': query,
        'size': size,
        'page': page,
        'language': language,
      },
    );

    final data = response.data as Map<String, dynamic>;
    final searchData = data['search'] as Map<String, dynamic>? ?? data;
    final results = searchData['results'] as List<dynamic>? ?? [];
    final mappedResults = results.map<Map<String, dynamic>>((r) {
      final map = r as Map<String, dynamic>;
      final words = map['words'] as List<dynamic>?;
      final wordTexts =
          words
              ?.map((w) => (w as Map<String, dynamic>)['text'] as String? ?? '')
              .where((s) => s.isNotEmpty)
              .toList() ??
          [];
      return {...map, 'words': wordTexts};
    }).toList();
    return SearchResultApiModel.fromJson({
      ...searchData,
      'results': mappedResults,
    });
  }

  // ==================== JUZ API ====================

  /// Get all juz - returns empty if API unavailable (app uses local juz data)
  Future<List<JuzApiModel>> getAllJuz() async {
    try {
      final response = await _dio.get(ApiConfig.juz);
      final data = response.data;
      if (data is List) {
        return data
            .map((json) => JuzApiModel.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      final map = data as Map<String, dynamic>;
      final juzList =
          map['juzs'] as List<dynamic>? ?? map['juz'] as List<dynamic>? ?? [];
      return juzList
          .map((json) => JuzApiModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}

/// Response wrapper for verses with pagination
class VersesResponse {
  final List<VerseApiModel> verses;
  final Pagination? pagination;

  VersesResponse({required this.verses, this.pagination});

  bool get hasMore => pagination?.hasNextPage ?? false;
}
