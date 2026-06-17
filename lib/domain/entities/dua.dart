import 'package:equatable/equatable.dart';

/// Dua type: 0 = General (both morning & evening), 1 = Morning only, 2 = Evening only
enum DuaType {
  general(0),
  morning(1),
  evening(2);

  final int value;
  const DuaType(this.value);

  static DuaType fromValue(int value) {
    return DuaType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DuaType.general,
    );
  }
}

class DuaCategory extends Equatable {
  final int id;
  final String nameArabic;
  final String nameEnglish;
  final String icon;
  final int duaCount;

  const DuaCategory({
    required this.id,
    required this.nameArabic,
    required this.nameEnglish,
    required this.icon,
    required this.duaCount,
  });

  @override
  List<Object?> get props => [id, nameArabic, nameEnglish, icon, duaCount];
}

class Dua extends Equatable {
  final int id;
  final int categoryId;
  final int orderIndex;
  final String arabicText;
  final String? translation;
  final String? transliteration;
  final String? reference;
  final int repeatCount;
  final String? fadl; // Virtue/benefit of reciting
  final String? audioUrl;
  final DuaType type;
  final bool isFavorite;

  const Dua({
    required this.id,
    required this.categoryId,
    required this.orderIndex,
    required this.arabicText,
    this.translation,
    this.transliteration,
    this.reference,
    this.repeatCount = 1,
    this.fadl,
    this.audioUrl,
    this.type = DuaType.general,
    this.isFavorite = false,
  });

  Dua copyWith({
    int? id,
    int? categoryId,
    int? orderIndex,
    String? arabicText,
    String? translation,
    String? transliteration,
    String? reference,
    int? repeatCount,
    String? fadl,
    String? audioUrl,
    DuaType? type,
    bool? isFavorite,
  }) {
    return Dua(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      orderIndex: orderIndex ?? this.orderIndex,
      arabicText: arabicText ?? this.arabicText,
      translation: translation ?? this.translation,
      transliteration: transliteration ?? this.transliteration,
      reference: reference ?? this.reference,
      repeatCount: repeatCount ?? this.repeatCount,
      fadl: fadl ?? this.fadl,
      audioUrl: audioUrl ?? this.audioUrl,
      type: type ?? this.type,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  @override
  List<Object?> get props => [
    id,
    categoryId,
    orderIndex,
    arabicText,
    translation,
    transliteration,
    reference,
    repeatCount,
    fadl,
    audioUrl,
    type,
    isFavorite,
  ];
}
