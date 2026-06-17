/// Issues API service — wraps all /api/issues and /api/issue-categories endpoints.
/// Follows the same Dio + AuthApiConfig + LazyTokenInterceptor pattern as EventsService.
import 'dart:typed_data';

import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../../core/network/dio_error_message.dart';
import '../../auth/data/auth_storage.dart';

class IssueService {
  IssueService({AuthStorage? storage}) : _storage = storage ?? AuthStorage() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        connectTimeout: const Duration(
          milliseconds: AuthApiConfig.connectTimeout,
        ),
        receiveTimeout: const Duration(
          milliseconds: AuthApiConfig.receiveTimeout,
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(_LazyTokenInterceptor(_storage));
  }

  final AuthStorage _storage;
  late final Dio _dio;

  // ─── Issue Categories ──────────────────────────────────────────────────────

  /// GET /api/issue-categories — fetch active categories (for dropdown in form)
  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final res = await _dio.get('/api/issue-categories');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['categories'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load categories: ${dioErrorMessage(e)}');
    }
  }

  // ─── Issues ────────────────────────────────────────────────────────────────

  /// POST /api/issues — submit a new issue
  Future<Map<String, dynamic>> submitIssue({
    required String title,
    required String categoryId,
    String? description,
    List<String>? images,
    String? location,
  }) async {
    final payload = <String, dynamic>{
      'title': title.trim(),
      'categoryId': categoryId,
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (images != null && images.isNotEmpty) 'images': images,
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
    };
    try {
      final res = await _dio.post('/api/issues', data: payload);
      final data = res.data as Map<String, dynamic>;
      return data['issue'] as Map<String, dynamic>;
    } catch (e) {
      if (e is DioException) rethrow;
      throw Exception('Unexpected error submitting issue: $e');
    }
  }

  /// GET /api/issues/my — list issues reported by current user
  Future<List<Map<String, dynamic>>> getMyIssues() async {
    final res = await _dio.get('/api/issues/my');
    final data = res.data as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['issues'] as List);
  }

  /// GET /api/issues/:id — get a single issue detail
  Future<Map<String, dynamic>> getIssueDetail(String id) async {
    final res = await _dio.get('/api/issues/$id');
    final data = res.data as Map<String, dynamic>;
    return data['issue'] as Map<String, dynamic>;
  }

  /// Upload a single image and return its server URL.
  /// Uses the existing /api/uploads endpoint.
  Future<String> uploadImage(String filePath) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    // Use a fresh Dio with the same auth header for multipart
    final token = await _storage.getToken();
    final uploadDio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        headers: {
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
    final res = await uploadDio.post('/api/uploads', data: formData);
    final data = res.data as Map<String, dynamic>;
    return data['url'] as String;
  }

  /// POST /api/uploads/enrollment — up to 5 documents (PDF, images, Word) for course enrollment.
  Future<List<String>> uploadEnrollmentDocuments({
    List<String> filePaths = const [],
    List<({String name, Uint8List bytes})>? byteFiles,
  }) async {
    final formData = FormData();
    for (final p in filePaths) {
      formData.files.add(
        MapEntry(
          'files',
          await MultipartFile.fromFile(
            p,
            filename: p.split(RegExp(r'[/\\]')).last,
          ),
        ),
      );
    }
    if (byteFiles != null) {
      for (final b in byteFiles) {
        formData.files.add(
          MapEntry('files', MultipartFile.fromBytes(b.bytes, filename: b.name)),
        );
      }
    }
    if (formData.files.isEmpty) {
      throw Exception('No files to upload');
    }
    final token = await _storage.getToken();
    final uploadDio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        headers: {
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
    try {
      final res = await uploadDio.post(
        '/api/uploads/enrollment',
        data: formData,
      );
      final data = res.data as Map<String, dynamic>;
      return List<String>.from(data['urls'] as List);
    } on DioException catch (e) {
      throw Exception(dioErrorMessage(e));
    }
  }
}

// ─── Lazy token interceptor — reads token from secure storage on each request ─
class _LazyTokenInterceptor extends Interceptor {
  _LazyTokenInterceptor(this._storage);
  final AuthStorage _storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
