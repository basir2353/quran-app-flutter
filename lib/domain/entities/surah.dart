import 'package:equatable/equatable.dart';

class Surah extends Equatable {
  final int id;
  final String nameArabic;
  final String nameEnglish;
  final String? nameEnglishTranslation;
  final String revelationType;
  final int ayahCount;
  final int? juzStart;
  final int? pageStart;

  const Surah({
    required this.id,
    required this.nameArabic,
    required this.nameEnglish,
    this.nameEnglishTranslation,
    required this.revelationType,
    required this.ayahCount,
    this.juzStart,
    this.pageStart,
  });

  bool get isMakki =>
      revelationType.toLowerCase() == 'meccan' ||
      revelationType.toLowerCase() == 'makki' ||
      revelationType.toLowerCase() == 'makkah';
  bool get isMadani =>
      revelationType.toLowerCase() == 'medinan' ||
      revelationType.toLowerCase() == 'madani' ||
      revelationType.toLowerCase() == 'madinah';

  @override
  List<Object?> get props => [
    id,
    nameArabic,
    nameEnglish,
    nameEnglishTranslation,
    revelationType,
    ayahCount,
    juzStart,
    pageStart,
  ];
}
