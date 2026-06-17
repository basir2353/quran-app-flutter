import 'package:equatable/equatable.dart';

class Bookmark extends Equatable {
  final int? id;
  final int surahId;
  final int ayahId;
  final DateTime createdAt;
  final String? note;

  const Bookmark({
    this.id,
    required this.surahId,
    required this.ayahId,
    required this.createdAt,
    this.note,
  });

  Bookmark copyWith({
    int? id,
    int? surahId,
    int? ayahId,
    DateTime? createdAt,
    String? note,
  }) {
    return Bookmark(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahId: ayahId ?? this.ayahId,
      createdAt: createdAt ?? this.createdAt,
      note: note ?? this.note,
    );
  }

  @override
  List<Object?> get props => [id, surahId, ayahId, createdAt, note];
}
