import 'package:dio/dio.dart';

/// Published courses for "Choose your course" (Bearer: Quran Learning session).
Future<List<Map<String, dynamic>>> fetchQuranLearningPublishedCourses(
  Dio dio,
) async {
  final res = await dio.get<Map<String, dynamic>>(
    '/api/quran-learning/courses',
  );
  final data = res.data;
  if (data == null) return [];
  final raw = data['courses'];
  if (raw is! List) return [];
  return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

Future<T> _getWithV1Fallback<T>({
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
  throw StateError('quran_learning_courses_api: no path matched');
}

/// Current user's LMS enrollments (same payload as E‑Learning).
Future<List<Map<String, dynamic>>> fetchQuranLearningMyEnrollments(
  Dio dio,
) async {
  return _getWithV1Fallback(
    dio: dio,
    paths: const ['/api/lms/enrollments/me', '/api/v1/lms/enrollments/me'],
    parse: (data) {
      if (data == null) return [];
      final raw = data['enrollments'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// Full course + lessons for one enrollment (portal content: modules, lessons, progress).
Future<Map<String, dynamic>?> fetchQuranLearningEnrollmentDetail(
  Dio dio,
  String enrollmentId,
) async {
  final id = enrollmentId.trim();
  if (id.isEmpty) return null;
  return _getWithV1Fallback(
    dio: dio,
    paths: ['/api/lms/enrollments/$id', '/api/v1/lms/enrollments/$id'],
    parse: (data) {
      if (data == null) return null;
      final e = data['enrollment'];
      if (e is Map) return Map<String, dynamic>.from(e);
      return null;
    },
  );
}

/// Certificates for the current user (Member LMS route).
Future<List<Map<String, dynamic>>> fetchQuranLearningMyCertificates(
  Dio dio,
) async {
  return _getWithV1Fallback(
    dio: dio,
    paths: const ['/api/lms/certificates/me', '/api/v1/lms/certificates/me'],
    parse: (data) {
      if (data == null) return [];
      final raw = data['certificates'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}
