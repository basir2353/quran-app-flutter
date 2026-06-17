import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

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
  throw StateError('quran_learning_tasks_api: no path matched');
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
  throw StateError('quran_learning_tasks_api: no path matched');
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
  throw StateError('quran_learning_tasks_api: no path matched');
}

/// Teacher dashboard: stats, announcements, course ids for task creation.
Future<Map<String, dynamic>> fetchQuranTeacherDashboard(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/dashboard',
      '/api/v1/quran-learning/teacher/dashboard',
    ],
    parse: (data) => Map<String, dynamic>.from(data ?? {}),
  );
}

/// Paginated ledger of teacher commission from paid Quran Learning enrollments.
Future<Map<String, dynamic>> fetchQuranTeacherEarnings(
  Dio dio, {
  int page = 1,
  int limit = 25,
}) async {
  final p = page < 1 ? 1 : page;
  final l = limit.clamp(1, 50);
  final q = 'page=$p&limit=$l';
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/earnings?$q',
      '/api/v1/quran-learning/teacher/earnings?$q',
    ],
    parse: (data) => Map<String, dynamic>.from(data ?? {}),
  );
}

Future<List<Map<String, dynamic>>> fetchQuranTeacherTasks(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/tasks',
      '/api/v1/quran-learning/teacher/tasks',
    ],
    parse: (data) {
      final raw = data?['tasks'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// One teacher task with [completions] (per-student status, notes, scores).
Future<Map<String, dynamic>> fetchQuranTeacherTaskDetail(
  Dio dio,
  String taskId,
) async {
  final id = taskId.trim();
  if (id.isEmpty) throw ArgumentError('taskId must not be empty');
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/tasks/$id',
      '/api/v1/quran-learning/teacher/tasks/$id',
    ],
    parse: (data) {
      final raw = data?['task'];
      if (raw is! Map) {
        throw StateError(
          'quran_learning_tasks_api: missing task in detail response',
        );
      }
      return Map<String, dynamic>.from(raw);
    },
  );
}

/// Enrolled learners for a course (checkbox list in create-task UI).
typedef QuranTeacherCourseStudentsResult = ({
  List<Map<String, dynamic>> students,
  List<int> courseSurahNumbers,
  List<int> curriculumSurahNumbers,
});

Future<QuranTeacherCourseStudentsResult> fetchQuranTeacherCourseStudents(
  Dio dio,
  String courseId,
) async {
  final id = courseId.trim();
  if (id.isEmpty) {
    return (
      students: <Map<String, dynamic>>[],
      courseSurahNumbers: <int>[],
      curriculumSurahNumbers: <int>[],
    );
  }
  return _qlGetWithV1Fallback<QuranTeacherCourseStudentsResult>(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/courses/$id/students',
      '/api/v1/quran-learning/teacher/courses/$id/students',
    ],
    parse: (data) {
      final rawStudents = data?['students'];
      final students = rawStudents is List
          ? rawStudents.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      final rawNums = data?['courseSurahNumbers'];
      final courseSurahNumbers = rawNums is List
          ? rawNums
                .map((n) => n is int ? n : int.tryParse(n.toString()) ?? 0)
                .where((n) => n >= 1 && n <= 114)
                .toList()
          : <int>[];
      final rawCur = data?['curriculumSurahNumbers'];
      final curriculumSurahNumbers = rawCur is List
          ? rawCur
                .map((n) => n is int ? n : int.tryParse(n.toString()) ?? 0)
                .where((n) => n >= 1 && n <= 114)
                .toList()
          : <int>[];
      return (
        students: students,
        courseSurahNumbers: courseSurahNumbers,
        curriculumSurahNumbers: curriculumSurahNumbers,
      );
    },
  );
}

Future<List<Map<String, dynamic>>> fetchQuranTeacherReviews(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/reviews',
      '/api/v1/quran-learning/teacher/reviews',
    ],
    parse: (data) {
      final raw = data?['reviews'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// Returns an optional [warning] from the server (e.g. no linked learners yet).
Future<String?> createQuranTeacherTask(
  Dio dio, {
  required String lmsCourseId,
  required String title,
  String description = '',
  String? dueAtIso,
  String taskType = 'custom',
  int? surahNumber,
  int? startAyah,
  int? endAyah,
  String priority = 'normal',
  List<String>? studentIds,
}) async {
  return _qlPostWithV1Fallback<String?>(
    dio: dio,
    paths: const [
      '/api/quran-learning/teacher/tasks',
      '/api/v1/quran-learning/teacher/tasks',
    ],
    data: {
      'lmsCourseId': lmsCourseId,
      'title': title,
      'description': description,
      'taskType': taskType,
      if (dueAtIso != null && dueAtIso.isNotEmpty) 'dueAt': dueAtIso,
      if (surahNumber != null) 'surahNumber': surahNumber,
      if (startAyah != null) 'startAyah': startAyah,
      if (endAyah != null) 'endAyah': endAyah,
      'priority': priority,
      if (studentIds != null && studentIds.isNotEmpty) 'studentIds': studentIds,
    },
    parse: (data) {
      if (data == null) return null;
      final w = data['warning'];
      if (w is String && w.isNotEmpty) return w;
      return null;
    },
  );
}

Future<void> reviewQuranTaskCompletion(
  Dio dio,
  String completionId, {
  String teacherNote = '',
  String? teacherEvaluation,
  int? teacherScore,
}) async {
  final id = completionId.trim();
  if (id.isEmpty) return;
  final data = <String, dynamic>{
    'teacherNote': teacherNote,
    if (teacherEvaluation != null && teacherEvaluation.isNotEmpty)
      'teacherEvaluation': teacherEvaluation,
    if (teacherScore != null) 'teacherScore': teacherScore,
  };
  await _qlPatchWithV1Fallback<Object?>(
    dio: dio,
    paths: [
      '/api/quran-learning/teacher/reviews/$id',
      '/api/v1/quran-learning/teacher/reviews/$id',
    ],
    data: data,
    parse: (_) => null,
  );
}

Future<List<Map<String, dynamic>>> fetchQuranStudentTasks(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const [
      '/api/quran-learning/student/tasks',
      '/api/v1/quran-learning/student/tasks',
    ],
    parse: (data) {
      final raw = data?['tasks'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// Uploads a local audio file; server returns a public https URL to store in [studentNote].
Future<String> uploadQuranStudentTaskRecording(
  Dio dio,
  String taskId,
  String filePath,
) async {
  final id = taskId.trim();
  if (id.isEmpty) throw StateError('Invalid task id');
  final filename = p.basename(filePath);
  final formData = FormData.fromMap({
    'file': await MultipartFile.fromFile(filePath, filename: filename),
  });
  DioException? last404;
  for (final path in [
    '/api/quran-learning/student/tasks/$id/recording',
    '/api/v1/quran-learning/student/tasks/$id/recording',
  ]) {
    try {
      final res = await dio.post<Map<String, dynamic>>(path, data: formData);
      final url = res.data?['url']?.toString().trim();
      if (url != null && url.isNotEmpty) return url;
      throw StateError('Server did not return a recording URL.');
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('quran_learning_tasks_api: recording upload path not found');
}

Future<void> completeQuranStudentTask(
  Dio dio,
  String taskId, {
  String studentNote = '',
}) async {
  final id = taskId.trim();
  if (id.isEmpty) return;
  await _qlPostWithV1Fallback<Object?>(
    dio: dio,
    paths: [
      '/api/quran-learning/student/tasks/$id/complete',
      '/api/v1/quran-learning/student/tasks/$id/complete',
    ],
    data: studentNote.isNotEmpty
        ? <String, dynamic>{'studentNote': studentNote}
        : <String, dynamic>{},
    parse: (_) => null,
  );
}
