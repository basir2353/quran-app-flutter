import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/surah.dart';

class SurahModel extends Surah {
  const SurahModel({
    required super.id,
    required super.nameArabic,
    required super.nameEnglish,
    super.nameEnglishTranslation,
    required super.revelationType,
    required super.ayahCount,
    super.juzStart,
    super.pageStart,
  });

  factory SurahModel.fromJson(DataMap json) {
    return SurahModel(
      id: json['id'] as int? ?? json['number'] as int,
      nameArabic:
          json['name_arabic'] as String? ?? json['name'] as String? ?? '',
      nameEnglish:
          json['name_english'] as String? ??
          json['englishName'] as String? ??
          '',
      nameEnglishTranslation:
          json['name_english_translation'] as String? ??
          json['englishNameTranslation'] as String?,
      revelationType:
          json['revelation_type'] as String? ??
          json['revelationType'] as String? ??
          '',
      ayahCount:
          json['ayah_count'] as int? ?? json['numberOfAyahs'] as int? ?? 0,
      juzStart: json['juz_start'] as int?,
      pageStart: json['page_start'] as int?,
    );
  }

  factory SurahModel.fromEntity(Surah surah) {
    return SurahModel(
      id: surah.id,
      nameArabic: surah.nameArabic,
      nameEnglish: surah.nameEnglish,
      nameEnglishTranslation: surah.nameEnglishTranslation,
      revelationType: surah.revelationType,
      ayahCount: surah.ayahCount,
      juzStart: surah.juzStart,
      pageStart: surah.pageStart,
    );
  }

  DataMap toJson() {
    return {
      'id': id,
      'name_arabic': nameArabic,
      'name_english': nameEnglish,
      'name_english_translation': nameEnglishTranslation,
      'revelation_type': revelationType,
      'ayah_count': ayahCount,
      'juz_start': juzStart,
      'page_start': pageStart,
    };
  }

  SurahModel copyWith({
    int? id,
    String? nameArabic,
    String? nameEnglish,
    String? nameEnglishTranslation,
    String? revelationType,
    int? ayahCount,
    int? juzStart,
    int? pageStart,
  }) {
    return SurahModel(
      id: id ?? this.id,
      nameArabic: nameArabic ?? this.nameArabic,
      nameEnglish: nameEnglish ?? this.nameEnglish,
      nameEnglishTranslation:
          nameEnglishTranslation ?? this.nameEnglishTranslation,
      revelationType: revelationType ?? this.revelationType,
      ayahCount: ayahCount ?? this.ayahCount,
      juzStart: juzStart ?? this.juzStart,
      pageStart: pageStart ?? this.pageStart,
    );
  }
}
