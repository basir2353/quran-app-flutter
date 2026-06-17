import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/data/models/surah_model.dart';

/// API model for Chapter (Surah) from Quran Foundation API
class ChapterApiModel {
  final int id;
  final String revelationPlace;
  final int revelationOrder;
  final bool bismillahPre;
  final String nameSimple;
  final String nameComplex;
  final String nameArabic;
  final int versesCount;
  final List<int> pages;
  final TranslatedName? translatedName;

  ChapterApiModel({
    required this.id,
    required this.revelationPlace,
    required this.revelationOrder,
    required this.bismillahPre,
    required this.nameSimple,
    required this.nameComplex,
    required this.nameArabic,
    required this.versesCount,
    required this.pages,
    this.translatedName,
  });

  factory ChapterApiModel.fromJson(DataMap json) {
    return ChapterApiModel(
      id: json['id'] as int,
      revelationPlace: json['revelation_place'] as String? ?? '',
      revelationOrder: json['revelation_order'] as int? ?? 0,
      bismillahPre: json['bismillah_pre'] as bool? ?? true,
      nameSimple: json['name_simple'] as String? ?? '',
      nameComplex: json['name_complex'] as String? ?? '',
      nameArabic: json['name_arabic'] as String? ?? '',
      versesCount: json['verses_count'] as int? ?? 0,
      pages: (json['pages'] as List<dynamic>?)?.cast<int>() ?? [],
      translatedName: json['translated_name'] != null
          ? TranslatedName.fromJson(json['translated_name'] as DataMap)
          : null,
    );
  }

  /// Convert to local SurahModel for database storage
  SurahModel toSurahModel() {
    return SurahModel(
      id: id,
      nameArabic: nameArabic,
      nameEnglish: nameSimple,
      nameEnglishTranslation: translatedName?.name,
      revelationType: revelationPlace,
      ayahCount: versesCount,
      juzStart: null, // Not provided by API
      pageStart: pages.isNotEmpty ? pages.first : null,
    );
  }
}

/// Translated name model
class TranslatedName {
  final String languageName;
  final String name;

  TranslatedName({required this.languageName, required this.name});

  factory TranslatedName.fromJson(DataMap json) {
    return TranslatedName(
      languageName: json['language_name'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }
}

/// Chapter info model (detailed description)
class ChapterInfoModel {
  final int chapterId;
  final String text;
  final String? shortText;
  final String languageName;
  final String source;

  ChapterInfoModel({
    required this.chapterId,
    required this.text,
    this.shortText,
    required this.languageName,
    required this.source,
  });

  factory ChapterInfoModel.fromJson(DataMap json) {
    return ChapterInfoModel(
      chapterId: json['chapter_id'] as int? ?? 0,
      text: json['text'] as String? ?? '',
      shortText: json['short_text'] as String?,
      languageName: json['language_name'] as String? ?? '',
      source: json['source'] as String? ?? '',
    );
  }
}
