import 'package:quran_app/domain/entities/dua.dart';

class DuaCategoryModel extends DuaCategory {
  const DuaCategoryModel({
    required super.id,
    required super.nameArabic,
    required super.nameEnglish,
    required super.icon,
    required super.duaCount,
  });

  factory DuaCategoryModel.fromJson(Map<String, dynamic> json) {
    return DuaCategoryModel(
      id: json['id'] as int,
      nameArabic: json['name_arabic'] as String,
      nameEnglish: json['name_english'] as String,
      icon: json['icon'] as String? ?? '',
      duaCount: json['dua_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name_arabic': nameArabic,
      'name_english': nameEnglish,
      'icon': icon,
      'dua_count': duaCount,
    };
  }

  factory DuaCategoryModel.fromEntity(DuaCategory entity) {
    return DuaCategoryModel(
      id: entity.id,
      nameArabic: entity.nameArabic,
      nameEnglish: entity.nameEnglish,
      icon: entity.icon,
      duaCount: entity.duaCount,
    );
  }
}

class DuaModel extends Dua {
  const DuaModel({
    required super.id,
    required super.categoryId,
    required super.orderIndex,
    required super.arabicText,
    super.translation,
    super.transliteration,
    super.reference,
    super.repeatCount = 1,
    super.fadl,
    super.audioUrl,
    super.type = DuaType.general,
    super.isFavorite = false,
  });

  factory DuaModel.fromJson(Map<String, dynamic> json) {
    return DuaModel(
      id: json['id'] as int? ?? 0,
      categoryId: json['category_id'] as int? ?? 1,
      orderIndex: json['order_index'] as int? ?? json['order'] as int? ?? 0,
      arabicText:
          json['arabic_text'] as String? ?? json['content'] as String? ?? '',
      translation: json['translation'] as String?,
      transliteration: json['transliteration'] as String?,
      reference: json['reference'] as String? ?? json['source'] as String?,
      repeatCount: json['repeat_count'] as int? ?? json['count'] as int? ?? 1,
      fadl: json['fadl'] as String?,
      audioUrl: json['audio_url'] as String? ?? json['audio'] as String?,
      type: DuaType.fromValue(json['type'] as int? ?? 0),
      isFavorite: json['is_favorite'] == 1,
    );
  }

  /// Create from raw JSON data (from the adhkar.json file)
  factory DuaModel.fromRawJson(Map<String, dynamic> json, int categoryId) {
    return DuaModel(
      id: 0, // Will be assigned by database
      categoryId: categoryId,
      orderIndex: json['order'] as int? ?? 0,
      arabicText: json['content'] as String? ?? '',
      translation: json['translation'] as String?,
      transliteration: json['transliteration'] as String?,
      reference: json['source'] as String?,
      repeatCount: json['count'] as int? ?? 1,
      fadl: json['fadl'] as String?,
      audioUrl: json['audio'] as String?,
      type: DuaType.fromValue(json['type'] as int? ?? 0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != 0) 'id': id,
      'category_id': categoryId,
      'order_index': orderIndex,
      'arabic_text': arabicText,
      'translation': translation,
      'transliteration': transliteration,
      'reference': reference,
      'repeat_count': repeatCount,
      'fadl': fadl,
      'audio_url': audioUrl,
      'type': type.value,
    };
  }

  factory DuaModel.fromEntity(Dua entity) {
    return DuaModel(
      id: entity.id,
      categoryId: entity.categoryId,
      orderIndex: entity.orderIndex,
      arabicText: entity.arabicText,
      translation: entity.translation,
      transliteration: entity.transliteration,
      reference: entity.reference,
      repeatCount: entity.repeatCount,
      fadl: entity.fadl,
      audioUrl: entity.audioUrl,
      type: entity.type,
      isFavorite: entity.isFavorite,
    );
  }
}
