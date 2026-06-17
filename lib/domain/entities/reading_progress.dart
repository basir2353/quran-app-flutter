import 'package:equatable/equatable.dart';

class ReadingProgress extends Equatable {
  final int? id;
  final int surahId;
  final int ayahId;
  final int page;
  final int juz;
  final DateTime updatedAt;

  const ReadingProgress({
    this.id,
    required this.surahId,
    required this.ayahId,
    required this.page,
    required this.juz,
    required this.updatedAt,
  });

  ReadingProgress copyWith({
    int? id,
    int? surahId,
    int? ayahId,
    int? page,
    int? juz,
    DateTime? updatedAt,
  }) {
    return ReadingProgress(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahId: ayahId ?? this.ayahId,
      page: page ?? this.page,
      juz: juz ?? this.juz,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [id, surahId, ayahId, page, juz, updatedAt];
}
