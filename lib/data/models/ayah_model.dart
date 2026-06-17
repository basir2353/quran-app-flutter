import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/ayah.dart';

class AyahModel extends Ayah {
  const AyahModel({
    required super.id,
    required super.surahId,
    required super.ayahNumber,
    required super.ayahNumberInSurah,
    required super.textArabic,
    super.textUthmani,
    super.textSimple,
    required super.page,
    required super.juz,
    super.hizb,
    super.hasSajda,
  });

  factory AyahModel.fromJson(DataMap json) {
    return AyahModel(
      id: json['id'] as int? ?? json['number'] as int,
      surahId:
          json['surah_id'] as int? ??
          (json['surah'] as DataMap?)?['number'] as int? ??
          0,
      ayahNumber: json['ayah_number'] as int? ?? json['number'] as int? ?? 0,
      ayahNumberInSurah:
          json['ayah_number_in_surah'] as int? ??
          json['numberInSurah'] as int? ??
          0,
      textArabic:
          json['text_arabic'] as String? ?? json['text'] as String? ?? '',
      textUthmani: json['text_uthmani'] as String?,
      textSimple: json['text_simple'] as String?,
      page: json['page'] as int? ?? 0,
      juz: json['juz'] as int? ?? 0,
      hizb: json['hizb'] as int?,
      hasSajda: (json['sajda'] as int? ?? 0) == 1 || json['sajda'] == true,
    );
  }

  factory AyahModel.fromEntity(Ayah ayah) {
    return AyahModel(
      id: ayah.id,
      surahId: ayah.surahId,
      ayahNumber: ayah.ayahNumber,
      ayahNumberInSurah: ayah.ayahNumberInSurah,
      textArabic: ayah.textArabic,
      textUthmani: ayah.textUthmani,
      textSimple: ayah.textSimple,
      page: ayah.page,
      juz: ayah.juz,
      hizb: ayah.hizb,
      hasSajda: ayah.hasSajda,
    );
  }

  DataMap toJson() {
    return {
      'id': id,
      'surah_id': surahId,
      'ayah_number': ayahNumber,
      'ayah_number_in_surah': ayahNumberInSurah,
      'text_arabic': textArabic,
      'text_uthmani': textUthmani,
      'text_simple': textSimple,
      'page': page,
      'juz': juz,
      'hizb': hizb,
      'sajda': hasSajda ? 1 : 0,
    };
  }

  AyahModel copyWith({
    int? id,
    int? surahId,
    int? ayahNumber,
    int? ayahNumberInSurah,
    String? textArabic,
    String? textUthmani,
    String? textSimple,
    int? page,
    int? juz,
    int? hizb,
    bool? hasSajda,
  }) {
    return AyahModel(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      ayahNumberInSurah: ayahNumberInSurah ?? this.ayahNumberInSurah,
      textArabic: textArabic ?? this.textArabic,
      textUthmani: textUthmani ?? this.textUthmani,
      textSimple: textSimple ?? this.textSimple,
      page: page ?? this.page,
      juz: juz ?? this.juz,
      hizb: hizb ?? this.hizb,
      hasSajda: hasSajda ?? this.hasSajda,
    );
  }
}
