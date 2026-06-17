/// Announcements API service — wraps all /api/announcements endpoints.
/// Follows the same Dio + AuthApiConfig + LazyTokenInterceptor pattern as EventsService.
import 'dart:convert';

import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../auth/data/auth_storage.dart';
import '../../events/utils/image_url_resolver.dart';

class AnnouncementsService {
  AnnouncementsService({AuthStorage? storage})
    : _storage = storage ?? AuthStorage() {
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

  /// GET /api/announcements/mobile
  /// Returns published, non-expired announcements ordered by pinned first, then latest.
  /// Supports optional [search] and [category] filters.
  Future<List<Map<String, dynamic>>> getAnnouncements({
    String? search,
    String? category,
  }) async {
    final queryParams = <String, dynamic>{
      // Bust any intermediary caches so new portal announcements show up immediately.
      '_': DateTime.now().millisecondsSinceEpoch,
    };
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (category != null && category != 'all')
      queryParams['category'] = category;

    final res = await _dio.get(
      '/api/announcements/mobile',
      queryParameters: queryParams,
      options: Options(
        headers: const {'Cache-Control': 'no-cache', 'Pragma': 'no-cache'},
      ),
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['announcements'];
    if (list is! List) return [];
    return list
        .map(
          (e) => _normalizeAnnouncement(
            Map<String, dynamic>.from(e as Map<String, dynamic>),
          ),
        )
        .toList();
  }

  /// GET /api/announcements/:id
  /// Returns full announcement detail including images, description, viewCount.
  Future<Map<String, dynamic>> getAnnouncementDetail(
    String announcementId,
  ) async {
    final res = await _dio.get('/api/announcements/$announcementId');
    final data = res.data as Map<String, dynamic>;
    return _normalizeAnnouncement(
      Map<String, dynamic>.from(data['announcement'] as Map<String, dynamic>),
    );
  }

  /// PATCH /api/announcements/read/:id
  /// Marks the announcement as read for the current user.
  Future<void> markAsRead(String announcementId) async {
    await _dio.patch('/api/announcements/read/$announcementId');
  }

  Map<String, dynamic> _normalizeAnnouncement(Map<String, dynamic> item) {
    item['images'] = _normalizeImageList(item['images']);
    return item;
  }

  List<String> _normalizeImageList(dynamic raw) {
    if (raw == null) return [];
    List<dynamic>? list;
    if (raw is List) {
      list = raw;
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) list = decoded;
      } catch (_) {
        list = [raw];
      }
    }
    if (list == null) return [];
    return list
        .map((e) => resolveImageUrl(e?.toString()) ?? e?.toString() ?? '')
        .where((u) => u.isNotEmpty)
        .toList();
  }
}

/// Lazy token interceptor — reads the JWT from secure storage on every request.
class _LazyTokenInterceptor extends QueuedInterceptor {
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
