import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/bookmark.dart';

class BookmarkModel extends Bookmark {
  const BookmarkModel({
    super.id,
    required super.surahId,
    required super.ayahId,
    required super.createdAt,
    super.note,
  });

  factory BookmarkModel.fromJson(DataMap json) {
    return BookmarkModel(
      id: json['id'] as int?,
      surahId: json['surah_id'] as int,
      ayahId: json['ayah_id'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      note: json['note'] as String?,
    );
  }

  factory BookmarkModel.fromEntity(Bookmark bookmark) {
    return BookmarkModel(
      id: bookmark.id,
      surahId: bookmark.surahId,
      ayahId: bookmark.ayahId,
      createdAt: bookmark.createdAt,
      note: bookmark.note,
    );
  }

  DataMap toJson() {
    return {
      if (id != null) 'id': id,
      'surah_id': surahId,
      'ayah_id': ayahId,
      'created_at': createdAt.toIso8601String(),
      'note': note,
    };
  }

  @override
  BookmarkModel copyWith({
    int? id,
    int? surahId,
    int? ayahId,
    DateTime? createdAt,
    String? note,
  }) {
    return BookmarkModel(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahId: ayahId ?? this.ayahId,
      createdAt: createdAt ?? this.createdAt,
      note: note ?? this.note,
    );
  }
}
