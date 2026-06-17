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
  throw StateError('quran_learning_sessions_api: no path matched');
}

/// Student books a live assessment (app) — persists [QuranLearningLiveSession].
Future<Map<String, dynamic>> createQuranStudentLiveSessionBooking(
  Dio dio, {
  required String teacherProfileId,
  required String startsAtIso,
  required String endsAtIso,
  String? timeSlotLabel,
  String? title,
}) async {
  return _qlPostWithV1Fallback<Map<String, dynamic>>(
    dio: dio,
    paths: const [
      '/api/quran-learning/student/sessions',
      '/api/v1/quran-learning/student/sessions',
    ],
    data: {
      'teacherProfileId': teacherProfileId.trim(),
      'startsAt': startsAtIso,
      'endsAt': endsAtIso,
      if (timeSlotLabel != null && timeSlotLabel.trim().isNotEmpty)
        'timeSlotLabel': timeSlotLabel.trim(),
      if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
    },
    parse: (data) => Map<String, dynamic>.from(data ?? {}),
  );
}

/// Teacher assigned from the placement exam level rule (single row for booking UI).
Future<Map<String, dynamic>?> fetchQuranStudentAssignedTeacher(Dio dio) async {
  return _qlGetWithV1Fallback<Map<String, dynamic>?>(
    dio: dio,
    paths: const [
      '/api/quran-learning/student/assigned-teacher',
      '/api/v1/quran-learning/student/assigned-teacher',
    ],
    parse: (data) {
      final t = data?['teacher'];
      if (t is! Map) return null;
      return Map<String, dynamic>.from(t);
    },
  );
}

/// Student: scheduled live classes & assessments (portal-managed).
Future<List<Map<String, dynamic>>> fetchQuranStudentSessions(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/student/sessions',
      '/api/v1/quran-learning/student/sessions',
    ],
    parse: (data) {
      if (data == null) return [];
      final raw = data['sessions'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// Teacher: live sessions for students on this teacher’s course roster.
Future<List<Map<String, dynamic>>> fetchQuranTeacherSessions(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/sessions',
      '/api/v1/quran-learning/teacher/sessions',
    ],
    parse: (data) {
      if (data == null) return [];
      final raw = data['sessions'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

Future<void> patchQuranTeacherSessionBooking(
  Dio dio,
  String sessionId, {
  required String action,
}) async {
  final id = sessionId.trim();
  if (id.isEmpty) return;
  final a = action.trim().toLowerCase();
  if (a != 'confirm' && a != 'decline') {
    throw ArgumentError('action must be confirm or decline');
  }
  await _qlPatchWithV1Fallback<Object?>(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/sessions/$id',
      '/api/v1/quran-learning/teacher/sessions/$id',
    ],
    data: {'action': a},
    parse: (_) => null,
  );
}

Future<T> _qlPatchWithV1Fallback<T>({
  required Dio dio,
  required List<String> paths,
  required Map<String, dynamic> data,
  required T Function(Map<String, dynamic>? data) parse,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      final res = await dio.patch<Map<String, dynamic>>(path, data: data);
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
  throw StateError('quran_learning_sessions_api PATCH: no path matched');
}

Future<T> _qlPostWithV1Fallback<T>({
  required Dio dio,
  required List<String> paths,
  required Map<String, dynamic> data,
  required T Function(Map<String, dynamic>? data) parse,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      final res = await dio.post<Map<String, dynamic>>(path, data: data);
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
  throw StateError('quran_learning_sessions_api POST: no path matched');
}

/// Records that the teacher entered the live call (Zego), unlocking the student UI tabs.
Future<void> markQuranTeacherJoinedLiveSession(
  Dio dio,
  String sessionId,
) async {
  final id = sessionId.trim();
  if (id.isEmpty) return;
  await _qlPostWithV1Fallback<Object?>(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/sessions/$id/mark-teacher-joined',
      '/api/v1/quran-learning/teacher/sessions/$id/mark-teacher-joined',
    ],
    data: const {},
    parse: (_) => null,
  );
}

/// Teacher schedules a live class or assessment for a roster student.
Future<void> createQuranTeacherSession(
  Dio dio, {
  required String studentUserId,
  required String title,
  String kind = 'class',
  required String startsAtIso,
  required String endsAtIso,
  String? joinUrl,
  String? description,
  String? bookingStatus,
}) async {
  await _qlPostWithV1Fallback<Object?>(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/sessions',
      '/api/v1/quran-learning/teacher/sessions',
    ],
    data: {
      'studentUserId': studentUserId,
      'title': title,
      'kind': kind,
      'startsAt': startsAtIso,
      'endsAt': endsAtIso,
      if (joinUrl != null && joinUrl.trim().isNotEmpty)
        'joinUrl': joinUrl.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (bookingStatus != null && bookingStatus.trim().isNotEmpty)
        'bookingStatus': bookingStatus.trim(),
    },
    parse: (_) => null,
  );
}
