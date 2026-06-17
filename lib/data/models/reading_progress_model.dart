import 'package:quran_app/domain/entities/reading_progress.dart';

class ReadingProgressModel extends ReadingProgress {
  const ReadingProgressModel({
    super.id,
    required super.surahId,
    required super.ayahId,
    required super.page,
    required super.juz,
    required super.updatedAt,
  });

  factory ReadingProgressModel.fromJson(Map<String, dynamic> json) {
    return ReadingProgressModel(
      id: json['id'] as int?,
      surahId: json['surah_id'] as int,
      ayahId: json['ayah_id'] as int,
      page: json['page'] as int,
      juz: json['juz'] as int,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'surah_id': surahId,
      'ayah_id': ayahId,
      'page': page,
      'juz': juz,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ReadingProgressModel.fromEntity(ReadingProgress entity) {
    return ReadingProgressModel(
      id: entity.id,
      surahId: entity.surahId,
      ayahId: entity.ayahId,
      page: entity.page,
      juz: entity.juz,
      updatedAt: entity.updatedAt,
    );
  }
}
