import 'package:equatable/equatable.dart';

class Ayah extends Equatable {
  final int id;
  final int surahId;
  final int ayahNumber;
  final int ayahNumberInSurah;
  final String textArabic;
  final String? textUthmani;
  final String? textSimple;
  final int page;
  final int juz;
  final int? hizb;
  final bool hasSajda;

  const Ayah({
    required this.id,
    required this.surahId,
    required this.ayahNumber,
    required this.ayahNumberInSurah,
    required this.textArabic,
    this.textUthmani,
    this.textSimple,
    required this.page,
    required this.juz,
    this.hizb,
    this.hasSajda = false,
  });

  @override
  List<Object?> get props => [
    id,
    surahId,
    ayahNumber,
    ayahNumberInSurah,
    textArabic,
    textUthmani,
    textSimple,
    page,
    juz,
    hizb,
    hasSajda,
  ];
}
