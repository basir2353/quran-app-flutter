import 'package:equatable/equatable.dart';

class Juz extends Equatable {
  final int id;
  final String nameArabic;
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;
  final int totalAyahs;

  const Juz({
    required this.id,
    required this.nameArabic,
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
    required this.totalAyahs,
  });

  String get nameEnglish => 'Juz $id';

  @override
  List<Object?> get props => [
    id,
    nameArabic,
    startSurah,
    startAyah,
    endSurah,
    endAyah,
    totalAyahs,
  ];
}
