import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/models/ayah_model.dart';

/// API model for Verse (Ayah) from Quran Foundation API
class VerseApiModel {
  final int id;
  final String verseKey;
  final int verseNumber;
  final int? hizbNumber;
  final int? rubElHizbNumber;
  final int? rukuNumber;
  final int? manzilNumber;
  final int? sajdahNumber;
  final String? sajdahType;
  final int pageNumber;
  final int juzNumber;
  final String? textUthmani;
  final String? textImlaei;
  final String? textIndopak;
  final String? textUthmaniSimple;
  final List<WordApiModel>? words;
  final List<TranslationApiModel>? translations;
  final AudioApiModel? audio;

  VerseApiModel({
    required this.id,
    required this.verseKey,
    required this.verseNumber,
    this.hizbNumber,
    this.rubElHizbNumber,
    this.rukuNumber,
    this.manzilNumber,
    this.sajdahNumber,
    this.sajdahType,
    required this.pageNumber,
    required this.juzNumber,
    this.textUthmani,
    this.textImlaei,
    this.textIndopak,
    this.textUthmaniSimple,
    this.words,
    this.translations,
    this.audio,
  });

  factory VerseApiModel.fromJson(DataMap json) {
    return VerseApiModel(
      id: json['id'] as int? ?? 0,
      verseKey: json['verse_key'] as String? ?? '',
      verseNumber: json['verse_number'] as int? ?? 0,
      hizbNumber: json['hizb_number'] as int?,
      rubElHizbNumber: json['rub_el_hizb_number'] as int?,
      rukuNumber: json['ruku_number'] as int?,
      manzilNumber: json['manzil_number'] as int?,
      sajdahNumber: json['sajdah_number'] as int?,
      sajdahType: json['sajdah_type'] as String?,
      pageNumber: json['page_number'] as int? ?? 0,
      juzNumber: json['juz_number'] as int? ?? 0,
      textUthmani: json['text_uthmani'] as String?,
      textImlaei: json['text_imlaei'] as String?,
      textIndopak: json['text_indopak'] as String?,
      textUthmaniSimple: json['text_uthmani_simple'] as String?,
      words: (json['words'] as List<dynamic>?)
          ?.map((w) => WordApiModel.fromJson(w as DataMap))
          .toList(),
      translations: (json['translations'] as List<dynamic>?)
          ?.map((t) => TranslationApiModel.fromJson(t as DataMap))
          .toList(),
      audio: json['audio'] != null
          ? AudioApiModel.fromJson(json['audio'] as DataMap)
          : null,
    );
  }

  /// Extract chapter ID from verse key (e.g., "1:1" -> 1)
  int get chapterId {
    final parts = verseKey.split(':');
    return parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  }

  /// Get the best available Arabic text
  String get textArabic {
    return textUthmani ?? textImlaei ?? textIndopak ?? textUthmaniSimple ?? '';
  }

  /// Convert to local AyahModel for database storage
  AyahModel toAyahModel() {
    return AyahModel(
      id: id,
      surahId: chapterId,
      ayahNumber: id,
      ayahNumberInSurah: verseNumber,
      textArabic: textArabic,
      textUthmani: textUthmani,
      textSimple: textUthmaniSimple,
      page: pageNumber,
      juz: juzNumber,
      hizb: hizbNumber,
      hasSajda: sajdahNumber != null && sajdahNumber! > 0,
    );
  }
}

/// Word model for word-by-word data
class WordApiModel {
  final int id;
  final int position;
  final String? audioUrl;
  final String charTypeName;
  final int? pageNumber;
  final int? lineNumber;
  final String? text;
  final String? textUthmani;
  final String? textImlaei;
  final String? textIndopak;
  final WordTranslation? translation;
  final WordTransliteration? transliteration;

  WordApiModel({
    required this.id,
    required this.position,
    this.audioUrl,
    required this.charTypeName,
    this.pageNumber,
    this.lineNumber,
    this.text,
    this.textUthmani,
    this.textImlaei,
    this.textIndopak,
    this.translation,
    this.transliteration,
  });

  factory WordApiModel.fromJson(DataMap json) {
    return WordApiModel(
      id: json['id'] as int? ?? 0,
      position: json['position'] as int? ?? 0,
      audioUrl: json['audio_url'] as String?,
      charTypeName: json['char_type_name'] as String? ?? 'word',
      pageNumber: json['page_number'] as int?,
      lineNumber: json['line_number'] as int?,
      text: json['text'] as String?,
      textUthmani: json['text_uthmani'] as String?,
      textImlaei: json['text_imlaei'] as String?,
      textIndopak: json['text_indopak'] as String?,
      translation: json['translation'] != null
          ? WordTranslation.fromJson(json['translation'] as DataMap)
          : null,
      transliteration: json['transliteration'] != null
          ? WordTransliteration.fromJson(json['transliteration'] as DataMap)
          : null,
    );
  }
}

class WordTranslation {
  final String text;
  final String? languageName;
  final int? languageId;

  WordTranslation({required this.text, this.languageName, this.languageId});

  factory WordTranslation.fromJson(DataMap json) {
    return WordTranslation(
      text: json['text'] as String? ?? '',
      languageName: json['language_name'] as String?,
      languageId: json['language_id'] as int?,
    );
  }
}

class WordTransliteration {
  final String text;
  final String? languageName;
  final int? languageId;

  WordTransliteration({required this.text, this.languageName, this.languageId});

  factory WordTransliteration.fromJson(DataMap json) {
    return WordTransliteration(
      text: json['text'] as String? ?? '',
      languageName: json['language_name'] as String?,
      languageId: json['language_id'] as int?,
    );
  }
}

/// Translation model
class TranslationApiModel {
  final int id;
  final int resourceId;
  final String? resourceName;
  final String text;

  TranslationApiModel({
    required this.id,
    required this.resourceId,
    this.resourceName,
    required this.text,
  });

  factory TranslationApiModel.fromJson(DataMap json) {
    return TranslationApiModel(
      id: json['id'] as int? ?? 0,
      resourceId: json['resource_id'] as int? ?? 0,
      resourceName: json['resource_name'] as String?,
      text: json['text'] as String? ?? '',
    );
  }
}

/// Audio model for verse audio
class AudioApiModel {
  final String? url;
  final List<SegmentApiModel>? segments;

  AudioApiModel({this.url, this.segments});

  factory AudioApiModel.fromJson(DataMap json) {
    return AudioApiModel(
      url: json['url'] as String?,
      segments: (json['segments'] as List<dynamic>?)
          ?.map((s) => SegmentApiModel.fromJson(s as List<dynamic>))
          .toList(),
    );
  }
}

class SegmentApiModel {
  final int wordIndex;
  final int startMs;
  final int endMs;

  SegmentApiModel({
    required this.wordIndex,
    required this.startMs,
    required this.endMs,
  });

  factory SegmentApiModel.fromJson(List<dynamic> json) {
    return SegmentApiModel(
      wordIndex: json[0] as int,
      startMs: json[1] as int,
      endMs: json[2] as int,
    );
  }
}
