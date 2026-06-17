import 'package:quran_app/core/utils/typedefs.dart';

/// Search result model
class SearchResultApiModel {
  final String query;
  final int totalResults;
  final int currentPage;
  final int totalPages;
  final List<SearchVerseApiModel> results;

  SearchResultApiModel({
    required this.query,
    required this.totalResults,
    required this.currentPage,
    required this.totalPages,
    required this.results,
  });

  factory SearchResultApiModel.fromJson(DataMap json) {
    return SearchResultApiModel(
      query: json['query'] as String? ?? '',
      totalResults: json['total_results'] as int? ?? 0,
      currentPage: json['current_page'] as int? ?? 0,
      totalPages: json['total_pages'] as int? ?? 0,
      results:
          (json['results'] as List<dynamic>?)
              ?.map((r) => SearchVerseApiModel.fromJson(r as DataMap))
              .toList() ??
          [],
    );
  }

  bool get hasMore => currentPage < totalPages - 1;
}

/// Individual search result verse
class SearchVerseApiModel {
  final String verseKey;
  final int verseId;
  final String text;
  final String? highlightedText;
  final List<String>? words;

  SearchVerseApiModel({
    required this.verseKey,
    required this.verseId,
    required this.text,
    this.highlightedText,
    this.words,
  });

  factory SearchVerseApiModel.fromJson(DataMap json) {
    return SearchVerseApiModel(
      verseKey: json['verse_key'] as String? ?? '',
      verseId: json['verse_id'] as int? ?? 0,
      text: json['text'] as String? ?? '',
      highlightedText: json['highlighted'] as String?,
      words: (json['words'] as List<dynamic>?)?.cast<String>(),
    );
  }

  /// Extract chapter number from verse key
  int get chapterNumber {
    final parts = verseKey.split(':');
    return parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  }

  /// Extract verse number from verse key
  int get verseNumber {
    final parts = verseKey.split(':');
    return parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  }
}
