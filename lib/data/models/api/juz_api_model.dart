import 'package:quran_app/core/utils/typedefs.dart';

/// Juz model from API
class JuzApiModel {
  final int id;
  final int juzNumber;
  final Map<String, VerseMapping> verseMapping;
  final String? firstVerseKey;
  final String? lastVerseKey;
  final int versesCount;

  JuzApiModel({
    required this.id,
    required this.juzNumber,
    required this.verseMapping,
    this.firstVerseKey,
    this.lastVerseKey,
    required this.versesCount,
  });

  factory JuzApiModel.fromJson(DataMap json) {
    final mapping = <String, VerseMapping>{};
    final rawMapping = json['verse_mapping'] as DataMap?;
    if (rawMapping != null) {
      rawMapping.forEach((key, value) {
        mapping[key] = VerseMapping.fromString(value as String);
      });
    }

    return JuzApiModel(
      id: json['id'] as int? ?? 0,
      juzNumber: json['juz_number'] as int? ?? 0,
      verseMapping: mapping,
      firstVerseKey: json['first_verse_key'] as String?,
      lastVerseKey: json['last_verse_key'] as String?,
      versesCount: json['verses_count'] as int? ?? 0,
    );
  }

  /// Get the first chapter in this juz
  int? get firstChapter {
    if (verseMapping.isEmpty) return null;
    final firstKey = verseMapping.keys.first;
    return int.tryParse(firstKey);
  }

  /// Get the last chapter in this juz
  int? get lastChapter {
    if (verseMapping.isEmpty) return null;
    final lastKey = verseMapping.keys.last;
    return int.tryParse(lastKey);
  }
}

/// Verse mapping for a chapter within a juz
class VerseMapping {
  final int firstVerse;
  final int lastVerse;

  VerseMapping({required this.firstVerse, required this.lastVerse});

  factory VerseMapping.fromString(String value) {
    final parts = value.split('-');
    return VerseMapping(
      firstVerse: int.tryParse(parts[0]) ?? 1,
      lastVerse: int.tryParse(parts.length > 1 ? parts[1] : parts[0]) ?? 1,
    );
  }

  int get versesCount => lastVerse - firstVerse + 1;
}
