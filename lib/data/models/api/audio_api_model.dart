import 'package:quran_app/core/utils/typedefs.dart';

/// Reciter model from API
class ReciterApiModel {
  final int id;
  final String reciterName;
  final String? style;
  final String? translatedName;

  ReciterApiModel({
    required this.id,
    required this.reciterName,
    this.style,
    this.translatedName,
  });

  factory ReciterApiModel.fromJson(DataMap json) {
    return ReciterApiModel(
      id: json['id'] as int,
      reciterName:
          json['reciter_name'] as String? ?? json['name'] as String? ?? '',
      style: json['style'] as String?,
      translatedName: json['translated_name'] != null
          ? (json['translated_name'] as DataMap)['name'] as String?
          : null,
    );
  }
}

/// Chapter audio file model
class ChapterAudioApiModel {
  final int id;
  final int chapterId;
  final int fileSize;
  final String format;
  final String audioUrl;
  final List<VerseTimingApiModel>? timestamps;

  ChapterAudioApiModel({
    required this.id,
    required this.chapterId,
    required this.fileSize,
    required this.format,
    required this.audioUrl,
    this.timestamps,
  });

  factory ChapterAudioApiModel.fromJson(DataMap json) {
    return ChapterAudioApiModel(
      id: _asInt(json['id']),
      chapterId: _asInt(json['chapter_id']),
      fileSize: _asInt(json['file_size']),
      format: json['format'] as String? ?? 'mp3',
      audioUrl: json['audio_url'] as String? ?? '',
      timestamps: (json['timestamps'] as List<dynamic>?)
          ?.map((t) => VerseTimingApiModel.fromJson(t as DataMap))
          .toList(),
    );
  }
}

/// Verse timing for audio synchronization
class VerseTimingApiModel {
  final String verseKey;
  final int timestampFrom;
  final int timestampTo;
  final List<WordSegmentApiModel>? segments;

  VerseTimingApiModel({
    required this.verseKey,
    required this.timestampFrom,
    required this.timestampTo,
    this.segments,
  });

  factory VerseTimingApiModel.fromJson(DataMap json) {
    final rawSegments = json['segments'] as List<dynamic>?;
    final parsedSegments = rawSegments
        ?.map(_parseSegment)
        .whereType<WordSegmentApiModel>()
        .toList();

    return VerseTimingApiModel(
      verseKey: json['verse_key'] as String? ?? '',
      timestampFrom: _asInt(json['timestamp_from']),
      timestampTo: _asInt(json['timestamp_to']),
      segments: parsedSegments?.isEmpty == true ? null : parsedSegments,
    );
  }

  /// Duration in milliseconds
  int get durationMs => timestampTo - timestampFrom;
}

/// Word-level audio segment
class WordSegmentApiModel {
  final int wordIndex;
  final int startMs;
  final int endMs;

  WordSegmentApiModel({
    required this.wordIndex,
    required this.startMs,
    required this.endMs,
  });

  int get durationMs => endMs - startMs;
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

WordSegmentApiModel? _parseSegment(dynamic raw) {
  if (raw is! List<dynamic> || raw.length < 3) return null;
  final wordIndex = _asInt(raw[0]);
  final startMs = _asInt(raw[1]);
  final endMs = _asInt(raw[2]);
  if (endMs < startMs) return null;
  return WordSegmentApiModel(
    wordIndex: wordIndex,
    startMs: startMs,
    endMs: endMs,
  );
}
