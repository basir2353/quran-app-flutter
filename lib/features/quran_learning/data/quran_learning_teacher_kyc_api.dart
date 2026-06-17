import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

/// Public field definitions (no JWT required; same paths as signup settings router).
Future<List<Map<String, dynamic>>> fetchPublicTeacherKycFields(Dio dio) async {
  DioException? last404;
  for (final path in const [
    '/api/quran-learning/teacher-kyc-fields',
    '/api/v1/quran-learning/teacher-kyc-fields',
  ]) {
    try {
      final res = await dio.get<Map<String, dynamic>>(path);
      final raw = res.data?['fields'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('teacher-kyc-fields: no path matched');
}

/// Authenticated: field definitions + current submission.
Future<Map<String, dynamic>> fetchTeacherKycBundle(Dio dio) async {
  DioException? last404;
  for (final path in const [
    '/api/quran-learning/teacher/kyc',
    '/api/v1/quran-learning/teacher/kyc',
  ]) {
    try {
      final res = await dio.get<Map<String, dynamic>>(path);
      return Map<String, dynamic>.from(res.data ?? {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('teacher/kyc GET: no path matched');
}

/// Multipart: [textResponses] JSON + one file part per [filePaths] key (fieldKey).
Future<Map<String, dynamic>> submitTeacherKyc(
  Dio dio, {
  required Map<String, String> textResponses,
  required Map<String, String> filePaths,
}) async {
  final map = <String, dynamic>{'textResponses': jsonEncode(textResponses)};
  for (final e in filePaths.entries) {
    final fp = e.value.trim();
    if (fp.isEmpty) continue;
    map[e.key] = await MultipartFile.fromFile(fp, filename: p.basename(fp));
  }
  final formData = FormData.fromMap(map);
  DioException? last404;
  for (final path in const [
    '/api/quran-learning/teacher/kyc',
    '/api/v1/quran-learning/teacher/kyc',
  ]) {
    try {
      final res = await dio.post<Map<String, dynamic>>(path, data: formData);
      return Map<String, dynamic>.from(res.data ?? {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('teacher/kyc POST: no path matched');
}
