import 'package:quran_app/core/utils/typedefs.dart';

/// Available translation resource
class TranslationResourceApiModel {
  final int id;
  final String name;
  final String authorName;
  final String? slug;
  final String languageName;
  final String? translatedName;

  TranslationResourceApiModel({
    required this.id,
    required this.name,
    required this.authorName,
    this.slug,
    required this.languageName,
    this.translatedName,
  });

  factory TranslationResourceApiModel.fromJson(DataMap json) {
    return TranslationResourceApiModel(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      authorName: json['author_name'] as String? ?? '',
      slug: json['slug'] as String?,
      languageName: json['language_name'] as String? ?? '',
      translatedName: json['translated_name'] != null
          ? (json['translated_name'] as DataMap)['name'] as String?
          : null,
    );
  }
}

/// Available tafsir resource
class TafsirResourceApiModel {
  final int id;
  final String name;
  final String authorName;
  final String? slug;
  final String languageName;
  final String? translatedName;

  TafsirResourceApiModel({
    required this.id,
    required this.name,
    required this.authorName,
    this.slug,
    required this.languageName,
    this.translatedName,
  });

  factory TafsirResourceApiModel.fromJson(DataMap json) {
    return TafsirResourceApiModel(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      authorName: json['author_name'] as String? ?? '',
      slug: json['slug'] as String?,
      languageName: json['language_name'] as String? ?? '',
      translatedName: json['translated_name'] != null
          ? (json['translated_name'] as DataMap)['name'] as String?
          : null,
    );
  }
}

/// Tafsir content for a verse
class TafsirContentApiModel {
  final int id;
  final String verseKey;
  final String text;
  final int resourceId;
  final String? resourceName;
  final String? languageName;

  TafsirContentApiModel({
    required this.id,
    required this.verseKey,
    required this.text,
    required this.resourceId,
    this.resourceName,
    this.languageName,
  });

  factory TafsirContentApiModel.fromJson(DataMap json) {
    return TafsirContentApiModel(
      id: json['id'] as int? ?? 0,
      verseKey: json['verse_key'] as String? ?? '',
      text: json['text'] as String? ?? '',
      resourceId: json['resource_id'] as int? ?? 0,
      resourceName: json['resource_name'] as String?,
      languageName: json['language_name'] as String?,
    );
  }
}
