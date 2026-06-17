import 'package:dio/dio.dart';

Future<T> _qlGetWithV1Fallback<T>({
  required Dio dio,
  required List<String> paths,
  required T Function(Map<String, dynamic>? data) parse,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      final res = await dio.get<Map<String, dynamic>>(path);
      return parse(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('teacher_schedule_api: no path matched');
}

Future<T> _qlPutWithV1Fallback<T>({
  required Dio dio,
  required List<String> paths,
  required Map<String, dynamic> data,
  required T Function(Map<String, dynamic>? data) parse,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      final res = await dio.put<Map<String, dynamic>>(path, data: data);
      return parse(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('teacher_schedule_api PUT: no path matched');
}

/// Availability grid + sessions (same roster as [fetchQuranTeacherSessions]).
Future<Map<String, dynamic>> fetchQuranTeacherSchedule(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/schedule',
      '/api/v1/quran-learning/teacher/schedule',
    ],
    parse: (data) => data ?? <String, dynamic>{},
  );
}

/// Saves weekly hour map: keys "1".."7" (Mon..Sun), values list of hours 6..22.
Future<Map<String, List<int>>> putQuranTeacherScheduleAvailability(
  Dio dio, {
  required Map<String, List<int>> availableByWeekday,
}) async {
  final payload = <String, dynamic>{
    'availableByWeekday': {
      for (final e in availableByWeekday.entries) e.key: e.value,
    },
  };
  final res = await _qlPutWithV1Fallback<Map<String, dynamic>>(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/schedule',
      '/api/v1/quran-learning/teacher/schedule',
    ],
    data: payload,
    parse: (data) => data ?? <String, dynamic>{},
  );
  final raw = res['availableByWeekday'];
  final out = <String, List<int>>{};
  if (raw is Map) {
    for (final e in raw.entries) {
      final k = e.key.toString();
      final v = e.value;
      if (v is! List) continue;
      final hours = <int>[];
      for (final x in v) {
        if (x is num) {
          final h = x.round();
          if (h >= 6 && h <= 22) hours.add(h);
        }
      }
      hours.sort();
      if (hours.isNotEmpty) out[k] = hours;
    }
  }
  return out;
}
