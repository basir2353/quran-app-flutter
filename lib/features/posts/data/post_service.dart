/// Posts API service — wraps /api/post-categories and /api/posts endpoints.
/// Follows the same Dio + AuthApiConfig + LazyTokenInterceptor pattern as IssueService.
import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../../core/network/dio_error_message.dart';
import '../../auth/data/auth_storage.dart';

class PostService {
  PostService({AuthStorage? storage}) : _storage = storage ?? AuthStorage() {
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

  // ─── Post Categories ──────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final res = await _dio.get('/api/post-categories');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['categories'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load categories: ${dioErrorMessage(e)}');
    }
  }

  // ─── Posts ────────────────────────────────────────────────────────────────

  /// GET /api/posts — paginated published posts with optional filters
  Future<Map<String, dynamic>> getPosts({
    String? categoryId,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'limit': limit,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (search != null && search.isNotEmpty) 'search': search,
      };
      final res = await _dio.get('/api/posts', queryParameters: params);
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception('Cannot load posts: ${dioErrorMessage(e)}');
    }
  }

  /// GET /api/posts/:id — single post detail (does not change view counts)
  Future<Map<String, dynamic>> getPostDetail(String postId) async {
    try {
      final res = await _dio.get('/api/posts/$postId');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception('Cannot load post: ${dioErrorMessage(e)}');
    }
  }

  /// POST /api/posts/:id/view — record one view per logged-in user (idempotent)
  Future<Map<String, dynamic>> recordPostView(String postId) async {
    try {
      final res = await _dio.post('/api/posts/$postId/view');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(dioErrorMessage(e));
    }
  }

  // ─── Likes ────────────────────────────────────────────────────────────────

  /// POST /api/posts/like/:postId
  Future<Map<String, dynamic>> likePost(String postId) async {
    try {
      final res = await _dio.post('/api/posts/like/$postId');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(dioErrorMessage(e));
    }
  }

  /// DELETE /api/posts/unlike/:postId
  Future<Map<String, dynamic>> unlikePost(String postId) async {
    try {
      final res = await _dio.delete('/api/posts/unlike/$postId');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(dioErrorMessage(e));
    }
  }

  // ─── Comments ─────────────────────────────────────────────────────────────

  /// GET /api/posts/comments/:postId
  Future<List<Map<String, dynamic>>> getComments(
    String postId, {
    int page = 1,
  }) async {
    try {
      final res = await _dio.get(
        '/api/posts/comments/$postId',
        queryParameters: {'page': page, 'limit': 30},
      );
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['comments'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load comments: ${dioErrorMessage(e)}');
    }
  }

  /// POST /api/posts/comment/:postId
  Future<Map<String, dynamic>> addComment(String postId, String comment) async {
    try {
      final res = await _dio.post(
        '/api/posts/comment/$postId',
        data: {'comment': comment.trim()},
      );
      final data = res.data as Map<String, dynamic>;
      return data['comment'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(dioErrorMessage(e));
    }
  }
}

// ─── Lazy token interceptor (same as other services) ─────────────────────────

class _LazyTokenInterceptor extends Interceptor {
  const _LazyTokenInterceptor(this._storage);
  final AuthStorage _storage;

  @override
  void onRequest(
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
