import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import '../../../core/network/dio_error_message.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/auth_api_config.dart';
import '../../auth/data/auth_storage.dart';
import '../../events/utils/image_url_resolver.dart';
import 'models/lms_course_list_dto.dart';

class LmsService {
  LmsService({AuthStorage? storage}) : _storage = storage ?? AuthStorage() {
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

  /// GET under `/api/lms/...` with a second-chance path.
  ///
  /// Tries **`/api/v1/lms/...` first**, then **`/api/lms/...`** for each 404 until one succeeds.
  Future<Response<dynamic>> _dioGetLmsWithV1Fallback({
    required String path,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (!path.startsWith('/api/lms/') || path.startsWith('/api/v1/lms/')) {
      return _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    }
    final v1Path = path.replaceFirst('/api/lms/', '/api/v1/lms/');
    DioException? last404;
    for (final tryPath in <String>[v1Path, path]) {
      try {
        return await _dio.get<dynamic>(
          tryPath,
          queryParameters: queryParameters,
          options: options,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          last404 = e;
          continue;
        }
        rethrow;
      }
    }
    throw last404 ??
        DioException(
          requestOptions: RequestOptions(path: path),
          message: 'LMS GET 404 for versioned and legacy paths',
        );
  }

  Future<Response<dynamic>> _dioPostLmsWithV1Fallback({
    required String path,
    dynamic data,
  }) async {
    if (!path.startsWith('/api/lms/') || path.startsWith('/api/v1/lms/')) {
      return _dio.post<dynamic>(path, data: data);
    }
    final v1Path = path.replaceFirst('/api/lms/', '/api/v1/lms/');
    DioException? last404;
    for (final tryPath in <String>[v1Path, path]) {
      try {
        return await _dio.post<dynamic>(tryPath, data: data);
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          last404 = e;
          continue;
        }
        rethrow;
      }
    }
    throw last404 ??
        DioException(
          requestOptions: RequestOptions(path: path),
          message: 'LMS POST 404 for versioned and legacy paths',
        );
  }

  /// GET public LMS catalog — tries `/api/lms/catalog`, then `/api/v1/lms/catalog` on 404.
  Future<Response<dynamic>> _getLmsCatalog({
    required Map<String, dynamic> queryParameters,
    Options? options,
  }) async {
    return _dioGetLmsWithV1Fallback(
      path: '/api/lms/catalog',
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Ensures [questions] and each question's [options] are structured for the app UI.
  static Map<String, dynamic> _normalizeQuizPayload(Map<String, dynamic> raw) {
    final copy = Map<String, dynamic>.from(raw);
    final rq = copy['questions'];
    if (rq is! List) {
      copy['questions'] = <dynamic>[];
      return copy;
    }
    copy['questions'] = rq.map((item) {
      if (item is! Map) return <String, dynamic>{};
      final m = Map<String, dynamic>.from(item);
      final o = m['options'];
      if (o is String && o.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(o);
          if (decoded is List) m['options'] = decoded;
        } catch (_) {
          m['options'] = <dynamic>[];
        }
      } else if (o is List) {
        m['options'] = o
            .map(
              (e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{},
            )
            .toList();
      } else {
        m['options'] = <dynamic>[];
      }
      return m;
    }).toList();
    return copy;
  }

  /// Backend often returns `/uploads/...` — images and promo video URLs need an absolute API base.
  static Map<String, dynamic> _withResolvedCourseThumbnail(
    Map<String, dynamic> course,
  ) {
    final t = course['thumbnail']?.toString();
    final pv = course['previewVideoUrl']?.toString();
    if ((t == null || t.isEmpty) && (pv == null || pv.isEmpty)) {
      return course;
    }
    return {
      ...course,
      if (t != null && t.isNotEmpty) 'thumbnail': resolveImageUrl(t) ?? t,
      if (pv != null && pv.isNotEmpty)
        'previewVideoUrl': resolveImageUrl(pv) ?? pv,
    };
  }

  static Map<String, dynamic> _normalizeEnrollmentWithCourse(
    Map<String, dynamic> enrollment,
  ) {
    final c = enrollment['course'];
    if (c is Map) {
      return {
        ...enrollment,
        'course': _withResolvedCourseThumbnail(Map<String, dynamic>.from(c)),
      };
    }
    return enrollment;
  }

  static Map<String, dynamic> _normalizeCatalogRow(Map<String, dynamic> m) {
    final instructorName =
        (m['instructorName'] ?? m['instructor'])?.toString() ?? '';
    return _withResolvedCourseThumbnail({
      ...m,
      'instructorName': instructorName,
      'instructor': instructorName,
      'instructorId': m['instructorId']?.toString() ?? '',
      if (m['instructorEmail'] != null &&
          m['instructorEmail'].toString().isNotEmpty)
        'instructorEmail': m['instructorEmail'].toString(),
      'status': m['status'] ?? 'published',
      'category': m['category']?.toString() ?? '',
    });
  }

  /// One page of catalog (scalable). [sort] `newest` matches portal published order.
  Future<({List<Map<String, dynamic>> courses, int total, int page, int limit})>
  fetchCatalogPage({
    int page = 1,
    int limit = 20,
    String? search,
    String? category,
    String? courseType,
    String sort = 'newest',
  }) async {
    final res = await _getLmsCatalog(
      queryParameters: {
        'page': page,
        'limit': limit,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (category != null && category.isNotEmpty && category != 'all')
          'category': category,
        if (courseType != null && courseType.isNotEmpty && courseType != 'all')
          'courseType': courseType,
        if (sort == 'popular') 'sort': 'popular',
      },
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['courses'] as List? ?? [];
    final total = (data['total'] as num?)?.toInt() ?? list.length;
    final p = (data['page'] as num?)?.toInt() ?? page;
    final lim = (data['limit'] as num?)?.toInt() ?? limit;
    final courses = list
        .map((e) => _normalizeCatalogRow(Map<String, dynamic>.from(e as Map)))
        .toList();
    return (courses: courses, total: total, page: p, limit: lim);
  }

  /// Cursor-based catalog: [GET /api/lms/catalog]. First call [cursor] null; then [nextCursor].
  ///
  /// [bypassServerCache] sends `nocache=1` so the backend in-memory catalog cache is skipped
  /// (use on first page + pull-to-refresh so portal changes show immediately).
  Future<({List<Map<String, dynamic>> courses, String? nextCursor, int? total})>
  fetchCatalogCursor({
    String? cursor,
    int limit = 12,
    String? search,
    String? category,
    String? courseType,
    String sort = 'newest',
    bool bypassServerCache = false,
  }) async {
    final isFirstPage = cursor == null || cursor.isEmpty;
    final nocache = bypassServerCache || isFirstPage;
    if (kDebugMode) {
      debugPrint(
        '[LMS] GET /api/lms/catalog limit=$limit '
        'cursor=${cursor ?? "(first page)"} nocache=$nocache',
      );
    }
    final res = await _getLmsCatalog(
      queryParameters: {
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
        if (isFirstPage) 'page': 1,
        'limit': limit,
        if (nocache) 'nocache': '1',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (category != null && category.isNotEmpty && category != 'all')
          'category': category,
        if (courseType != null && courseType.isNotEmpty && courseType != 'all')
          'courseType': courseType,
        if (sort == 'popular') 'sort': 'popular',
      },
      options: Options(headers: {'Cache-Control': 'no-cache'}),
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['courses'] as List? ?? [];
    final next = data['nextCursor']?.toString();
    final total = data['total'] != null ? (data['total'] as num).toInt() : null;
    final courses = list
        .map((e) => _normalizeCatalogRow(Map<String, dynamic>.from(e as Map)))
        .toList();
    final nextCursor = (next != null && next.isNotEmpty) ? next : null;
    if (kDebugMode) {
      debugPrint(
        '[LMS] catalog → ${courses.length} courses, nextCursor=${nextCursor ?? "null"}, '
        'total=$total',
      );
    }
    return (courses: courses, nextCursor: nextCursor, total: total);
  }

  // ─── Catalog ───────────────────────────────────────────────────────────────

  /// Live published courses from [GET /api/lms/catalog] (no auth).
  /// Always reflects portal: new/updated/archived courses exclude soft-deleted & drafts.
  /// Optional [search], [category], [courseType] are applied server-side per page.
  Future<List<Map<String, dynamic>>> getCatalog({
    int limit = 100,
    int maxPages = 50,
    String? search,
    String? category,
    String? courseType,
  }) async {
    final all = <Map<String, dynamic>>[];
    try {
      var page = 1;
      while (page <= maxPages) {
        final res = await _getLmsCatalog(
          queryParameters: {
            'page': page,
            'limit': limit,
            if (search != null && search.trim().isNotEmpty)
              'search': search.trim(),
            if (category != null && category.isNotEmpty && category != 'all')
              'category': category,
            if (courseType != null &&
                courseType.isNotEmpty &&
                courseType != 'all')
              'courseType': courseType,
          },
        );
        final data = res.data as Map<String, dynamic>;
        final list = data['courses'] as List? ?? [];
        final total = data['total'] != null
            ? (data['total'] as num).toInt()
            : list.length;
        for (final e in list) {
          all.add(_normalizeCatalogRow(Map<String, dynamic>.from(e as Map)));
        }
        if (list.isEmpty || all.length >= total) break;
        page++;
      }
      return all;
    } on DioException catch (e) {
      throw _toException(e, 'load courses');
    }
  }

  /// Active LMS catalog categories for the mobile app (GET `/api/lms-categories`).
  Future<List<Map<String, dynamic>>> getLmsCategories() async {
    try {
      Response<dynamic> res;
      try {
        res = await _dio.get<dynamic>('/api/lms-categories');
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          res = await _dio.get<dynamic>('/api/v1/lms-categories');
        } else {
          rethrow;
        }
      }
      final data = res.data as Map<String, dynamic>?;
      final list = data?['categories'] as List? ?? [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      throw _toException(e, 'load categories');
    }
  }

  /// GET /api/lms/courses — admin list (paginated). Use for admin tools; default loads first [limit] rows.
  Future<List<Map<String, dynamic>>> getCoursesList({
    int page = 1,
    int limit = 100,
  }) async {
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/courses',
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = res.data as Map<String, dynamic>;
      final list = data['courses'] as List? ?? [];
      return list
          .map(
            (e) => LmsCourseListDto.fromJson(
              Map<String, dynamic>.from(e as Map),
            ).toCatalogMap(),
          )
          .toList();
    } on DioException catch (e) {
      throw _toException(e, 'load courses');
    }
  }

  /// GET /api/lms/courses — paginated (requires auth). Matches portal **Courses** tab.
  ///
  /// - [statusFilter] `all` — omit `status` query param → same as portal default (all active courses).
  /// - `published` / `draft` — same as portal filters.
  /// Backend forces `published` only for **Member** role regardless of this param.
  Future<({List<Map<String, dynamic>> courses, int total, int page, int limit})>
  fetchCoursesPage({
    int page = 1,
    int limit = 12,
    String? search,
    String? category,
    String statusFilter = 'all',
  }) async {
    final res = await _dioGetLmsWithV1Fallback(
      path: '/api/lms/courses',
      queryParameters: {
        'page': page,
        'limit': limit,
        if (statusFilter != 'all') 'status': statusFilter,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (category != null && category.isNotEmpty && category != 'all')
          'category': category,
      },
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['courses'] as List? ?? [];
    final total = (data['total'] as num?)?.toInt() ?? list.length;
    final p = (data['page'] as num?)?.toInt() ?? page;
    final lim = (data['limit'] as num?)?.toInt() ?? limit;
    final courses = list
        .map(
          (e) => _normalizeCatalogRow(
            LmsCourseListDto.fromJson(
              Map<String, dynamic>.from(e as Map),
            ).toCatalogMap(),
          ),
        )
        .toList();
    return (courses: courses, total: total, page: p, limit: lim);
  }

  /// All pages of [GET /api/lms/courses] (staff/admin only — backend returns published-only for Members).
  /// Use for mobile Courses tab when [isLmsStaffUser] so the list matches the admin portal.
  Future<List<Map<String, dynamic>>> getStaffCoursesAll({
    int limit = 100,
    int maxPages = 50,
    String? search,
    String? category,
    String statusFilter = 'all',
  }) async {
    final all = <Map<String, dynamic>>[];
    try {
      var page = 1;
      while (page <= maxPages) {
        final r = await fetchCoursesPage(
          page: page,
          limit: limit,
          search: search,
          category: category,
          statusFilter: statusFilter,
        );
        all.addAll(r.courses);
        if (r.courses.isEmpty || all.length >= r.total) break;
        page++;
      }
      return all;
    } on DioException catch (e) {
      throw _toException(e, 'load courses');
    }
  }

  // ─── Publish / Unpublish ──────────────────────────────────────────────────

  /// PATCH /api/lms/courses/:id/publish — one-tap publish: draft → published.
  /// Course appears in mobile catalog immediately after this call.
  Future<Map<String, dynamic>> publishCourse(String courseId) async {
    try {
      final res = await _dio.patch('/api/lms/courses/$courseId/publish');
      final data = res.data as Map<String, dynamic>;
      return data['course'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _toException(e, 'publish course');
    }
  }

  /// PATCH /api/lms/courses/:id/unpublish — revert published → draft.
  /// Course is hidden from mobile catalog immediately after this call.
  Future<Map<String, dynamic>> unpublishCourse(String courseId) async {
    try {
      final res = await _dio.patch('/api/lms/courses/$courseId/unpublish');
      final data = res.data as Map<String, dynamic>;
      return data['course'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _toException(e, 'unpublish course');
    }
  }

  // ─── Courses ───────────────────────────────────────────────────────────────

  /// GET /api/lms/courses/:id — course detail with ordered lessons
  Future<Map<String, dynamic>> getCourseDetail(String courseId) async {
    final id = courseId.trim();
    if (id.isEmpty) {
      throw Exception('Course id is required.');
    }
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/courses/${Uri.encodeComponent(id)}',
      );
      final data = res.data as Map<String, dynamic>;
      final course = Map<String, dynamic>.from(data['course'] as Map);
      return _withResolvedCourseThumbnail(course);
    } on DioException catch (e) {
      throw _toException(e, 'load course');
    }
  }

  /// GET /api/lms/instructors/:id/profile — public-style profile for learners (tabs: info, courses, products).
  Future<Map<String, dynamic>> getInstructorLearnerProfile(
    String instructorId,
  ) async {
    final id = instructorId.trim();
    if (id.isEmpty) {
      throw Exception('Instructor id is required.');
    }
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/instructors/$id/profile',
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw _toException(e, 'load instructor profile');
    }
  }

  /// POST /api/lms/instructor-products/:id/purchase — spend coins, unlock file URL on next profile load.
  Future<({int coinBalance, bool alreadyOwned})> purchaseInstructorProduct(
    String productId,
  ) async {
    final id = productId.trim();
    if (id.isEmpty) throw Exception('Product id is required.');
    try {
      final res = await _dioPostLmsWithV1Fallback(
        path: '/api/lms/instructor-products/$id/purchase',
        data: <String, dynamic>{},
      );
      final data = res.data as Map<String, dynamic>;
      final bal = (data['coinBalance'] as num?)?.toInt() ?? 0;
      final owned = data['alreadyOwned'] == true;
      return (coinBalance: bal, alreadyOwned: owned);
    } on DioException catch (e) {
      if (e.response?.statusCode == 402) {
        final d = e.response?.data;
        final bal = d is Map ? (d['coinBalance'] as num?)?.toInt() : null;
        final price = d is Map ? (d['priceCoins'] as num?)?.toInt() : null;
        throw Exception(
          'Not enough coins. You have ${bal ?? 0}; this item costs ${price ?? 0}.',
        );
      }
      throw _toException(e, 'purchase product');
    }
  }

  /// Download PDF bytes (lesson files under /uploads or any absolute URL).
  /// Uses the same Dio instance so auth headers apply if the backend requires them.
  Future<Uint8List> fetchPdfBytes(String absoluteUrl) async {
    try {
      final res = await _dio.get<List<int>>(
        absoluteUrl,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (s) => s != null && s >= 200 && s < 400,
        ),
      );
      final data = res.data;
      if (data == null || data.isEmpty) {
        throw Exception('Empty PDF response');
      }
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw _toException(e, 'load PDF');
    }
  }

  /// POST /api/lms/courses — create course (admin)
  Future<Map<String, dynamic>> createCourse({
    required String title,
    String description = '',
    String courseType = 'video',
    String instructorName = '',
    String? instructorEmail,
    bool hasCertificate = false,
    String status = 'draft',
    String category = '',
  }) async {
    try {
      final res = await _dio.post(
        '/api/lms/courses',
        data: {
          'title': title.trim(),
          'description': description.trim(),
          'courseType': courseType,
          'instructorName': instructorName.trim(),
          if (instructorEmail != null && instructorEmail.trim().isNotEmpty)
            'instructorEmail': instructorEmail.trim(),
          'hasCertificate': hasCertificate,
          'status': status,
          if (category.isNotEmpty) 'category': category,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return data['course'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _toException(e, 'create course');
    }
  }

  /// POST /api/lms/lessons — add lesson to a course (JSON or multipart with [mediaFile])
  Future<Map<String, dynamic>> createLesson({
    required String courseId,
    required String title,
    String type = 'video',
    int order = 0,
    String? duration,
    String? contentUrl,
    String? thumbnail,
    File? mediaFile,
  }) async {
    try {
      if (mediaFile != null) {
        final formData = FormData.fromMap({
          'courseId': courseId,
          'title': title.trim(),
          'type': type,
          'order': order,
          if (duration != null && duration.isNotEmpty) 'duration': duration,
          'file': await MultipartFile.fromFile(
            mediaFile.path,
            filename: mediaFile.path.split(RegExp(r'[/\\]')).last,
          ),
        });
        final res = await _dio.post<Map<String, dynamic>>(
          '/api/lms/lessons',
          data: formData,
          options: Options(contentType: Headers.multipartFormDataContentType),
        );
        final data = res.data;
        if (data == null) throw Exception('Empty response');
        return data['lesson'] as Map<String, dynamic>;
      }
      final res = await _dio.post(
        '/api/lms/lessons',
        data: {
          'courseId': courseId,
          'title': title.trim(),
          'type': type,
          'order': order,
          if (duration != null && duration.isNotEmpty) 'duration': duration,
          if (contentUrl != null && contentUrl.isNotEmpty)
            'contentUrl': contentUrl,
          if (thumbnail != null && thumbnail.isNotEmpty) 'thumbnail': thumbnail,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return data['lesson'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _toException(e, 'create lesson');
    }
  }

  // ─── Enrollments ───────────────────────────────────────────────────────────

  /// GET /api/lms/enrollments/me — current user's enrollments
  Future<List<Map<String, dynamic>>> getMyEnrollments() async {
    try {
      final res = await _dio.get('/api/lms/enrollments/me');
      final data = res.data as Map<String, dynamic>;
      final raw = data['enrollments'] as List;
      return raw.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final c = m['course'];
        if (c is Map) {
          m['course'] = _withResolvedCourseThumbnail(
            Map<String, dynamic>.from(c),
          );
        }
        final rawIds = m['completedLessonIds'];
        final ids = <String>[];
        if (rawIds is List) {
          for (final x in rawIds) {
            final s = x?.toString().trim() ?? '';
            if (s.isNotEmpty) ids.add(s);
          }
        }
        m['completedLessonIds'] = ids;
        return m;
      }).toList();
    } on DioException catch (e) {
      throw _toException(e, 'load enrollments');
    }
  }

  /// GET /api/lms/enrollments/:id — single enrollment with full lesson list
  Future<Map<String, dynamic>> getEnrollmentDetail(String enrollmentId) async {
    try {
      final res = await _dio.get('/api/lms/enrollments/$enrollmentId');
      final data = res.data as Map<String, dynamic>;
      final enrollment = Map<String, dynamic>.from(data['enrollment'] as Map);
      return _normalizeEnrollmentWithCourse(enrollment);
    } on DioException catch (e) {
      throw _toException(e, 'load enrollment');
    }
  }

  /// POST /api/lms/enrollments — enroll in a course
  Future<Map<String, dynamic>> enroll({
    required String courseId,
    required String studentName,
    required String studentEmail,
    Map<String, dynamic>? enrollmentResponses,
  }) async {
    try {
      final res = await _dioPostLmsWithV1Fallback(
        path: '/api/lms/enrollments',
        data: {
          'courseId': courseId,
          'studentName': studentName,
          'studentEmail': studentEmail,
          if (enrollmentResponses != null && enrollmentResponses.isNotEmpty)
            'enrollmentResponses': enrollmentResponses,
        },
      );
      final data = res.data as Map<String, dynamic>;
      final enrollment = Map<String, dynamic>.from(data['enrollment'] as Map);
      return _normalizeEnrollmentWithCourse(enrollment);
    } on DioException catch (e) {
      throw _toException(e, 'enroll');
    }
  }

  /// POST /api/lms/enrollments/:id/complete-lesson — mark a lesson as done
  Future<Map<String, dynamic>> completeLesson({
    required String enrollmentId,
    required String lessonId,
  }) async {
    try {
      final res = await _dio.post(
        '/api/lms/enrollments/$enrollmentId/complete-lesson',
        data: {'lessonId': lessonId},
      );
      final data = res.data as Map<String, dynamic>;
      final enrollment = Map<String, dynamic>.from(data['enrollment'] as Map);
      return _normalizeEnrollmentWithCourse(enrollment);
    } on DioException catch (e) {
      throw _toException(e, 'complete lesson');
    }
  }

  // ─── Certificates ──────────────────────────────────────────────────────────

  /// GET /api/lms/certificates/me — current user's certificates
  Future<List<Map<String, dynamic>>> getMyCertificates() async {
    try {
      final res = await _dio.get('/api/lms/certificates/me');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['certificates'] as List);
    } on DioException catch (e) {
      throw _toException(e, 'load certificates');
    }
  }

  /// Returns URL to open certificate in browser (GET /certificate/:courseId).
  String getCertificateDownloadUrlByCourse(String courseId) {
    final base = AuthApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');
    return '$base/api/lms/certificate/$courseId';
  }

  /// Returns URL to open certificate by enrollment ID.
  String getCertificateDownloadUrlByEnrollment(String enrollmentId) {
    final base = AuthApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');
    return '$base/api/lms/certificates/enrollment/$enrollmentId/pdf';
  }

  /// Download certificate PDF as bytes (authenticated). Backend: GET /api/lms/certificates/enrollment/:enrollmentId/pdf
  Future<List<int>> downloadCertificatePdf(String enrollmentId) async {
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/certificates/enrollment/$enrollmentId/pdf',
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null) throw Exception('Empty certificate');
      final bytes = data is List<int> ? data : List<int>.from(data as List);
      if (bytes.isEmpty) throw Exception('Empty certificate');
      return bytes;
    } on DioException catch (e) {
      throw _toException(e, 'download certificate');
    }
  }

  // ─── Quiz ──────────────────────────────────────────────────────────────────

  /// GET /api/lms/quiz?lessonId= — returns quiz for a lesson (null if none)
  Future<Map<String, dynamic>?> getQuizForLesson(String lessonId) async {
    final lid = lessonId.trim();
    if (lid.isEmpty) return null;
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/quiz',
        queryParameters: {'lessonId': lid},
      );
      final data = res.data as Map<String, dynamic>;
      final quizzes = data['quizzes'] as List? ?? [];
      if (quizzes.isEmpty) return null;
      final first = Map<String, dynamic>.from(quizzes.first as Map);
      return _normalizeQuizPayload(first);
    } on DioException catch (e) {
      throw _toException(e, 'load quiz');
    }
  }

  /// POST /api/lms/quiz/:quizId/start — begin timed attempt (server records expiry).
  Future<Map<String, dynamic>> startQuizSession({
    required String quizId,
    required String enrollmentId,
  }) async {
    try {
      final res = await _dioPostLmsWithV1Fallback(
        path: '/api/lms/quiz/$quizId/start',
        data: {'enrollmentId': enrollmentId},
      );
      final data = res.data as Map<String, dynamic>;
      return Map<String, dynamic>.from(data);
    } on DioException catch (e) {
      throw _toException(e, 'start quiz');
    }
  }

  static Map<String, dynamic> _parseQuizSubmitAttempt(dynamic resData) {
    if (resData is! Map) {
      throw Exception('Invalid quiz submit response');
    }
    final data = Map<String, dynamic>.from(resData);
    final attempt = data['attempt'];
    if (attempt is Map) {
      return _normalizeQuizAttemptPayload(Map<String, dynamic>.from(attempt));
    }
    throw Exception('Quiz submit response missing attempt');
  }

  /// Ensures [gradedAnswers] is a typed list (Dio may return loosely typed map items).
  static Map<String, dynamic> _normalizeQuizAttemptPayload(
    Map<String, dynamic> attempt,
  ) {
    final ga = attempt['gradedAnswers'];
    if (ga is! List) return attempt;
    return {
      ...attempt,
      'gradedAnswers': ga.map((e) {
        if (e is! Map) return <String, dynamic>{};
        return Map<String, dynamic>.from(e);
      }).toList(),
    };
  }

  /// POST /api/lms/quiz/:quizId/submit — submit quiz answers
  Future<Map<String, dynamic>> submitQuiz({
    required String quizId,
    required String enrollmentId,
    required List<Map<String, String>> answers,
    int? timeTaken,
    String? sessionId,
  }) async {
    try {
      final res = await _dioPostLmsWithV1Fallback(
        path: '/api/lms/quiz/$quizId/submit',
        data: {
          'enrollmentId': enrollmentId,
          'answers': answers,
          if (timeTaken != null) 'timeTaken': timeTaken,
          if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        },
      );
      return _parseQuizSubmitAttempt(res.data);
    } on DioException catch (e) {
      throw _toException(e, 'submit quiz');
    }
  }

  /// GET /api/lms/quiz/:quizId/attempts?enrollmentId= — get past attempts
  Future<List<Map<String, dynamic>>> getQuizAttempts({
    required String quizId,
    required String enrollmentId,
  }) async {
    try {
      final res = await _dioGetLmsWithV1Fallback(
        path: '/api/lms/quiz/$quizId/attempts',
        queryParameters: {'enrollmentId': enrollmentId},
      );
      final data = res.data as Map<String, dynamic>;
      final list = data['attempts'] as List? ?? [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      throw _toException(e, 'load quiz attempts');
    }
  }

  // ─── Course exams (Step 3 — unlock after all lessons) ─────────────────────

  /// GET /api/lms/course-exams/exams/:examId/take?enrollmentId=
  Future<Map<String, dynamic>> getCourseExamForTake({
    required String examId,
    required String enrollmentId,
  }) async {
    try {
      final res = await _dio.get(
        '/api/lms/course-exams/exams/$examId/take',
        queryParameters: {'enrollmentId': enrollmentId},
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw _toException(e, 'load course exam');
    }
  }

  /// POST /api/lms/course-exams/exams/:examId/submit
  Future<Map<String, dynamic>> submitCourseExam({
    required String examId,
    required String enrollmentId,
    required List<Map<String, dynamic>> answers,
  }) async {
    try {
      final res = await _dio.post(
        '/api/lms/course-exams/exams/$examId/submit',
        data: {'enrollmentId': enrollmentId, 'answers': answers},
      );
      final data = res.data as Map<String, dynamic>;
      return Map<String, dynamic>.from(data['attempt'] as Map);
    } on DioException catch (e) {
      throw _toException(e, 'submit course exam');
    }
  }

  // ─── Reviews ──────────────────────────────────────────────────────────────

  /// GET /api/lms/reviews?courseId= — paginated course reviews
  Future<({List<Map<String, dynamic>> reviews, int total, double avgRating})>
  getCourseReviews({
    required String courseId,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get(
        '/api/lms/reviews',
        queryParameters: {'courseId': courseId, 'page': page, 'limit': limit},
      );
      final data = res.data as Map<String, dynamic>;
      final list = data['reviews'] as List? ?? [];
      final reviews = list
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final total = (data['total'] as num?)?.toInt() ?? reviews.length;
      final avgRating = (data['avgRating'] as num?)?.toDouble() ?? 0.0;
      return (reviews: reviews, total: total, avgRating: avgRating);
    } on DioException catch (e) {
      throw _toException(e, 'load reviews');
    }
  }

  /// POST /api/lms/reviews — submit a review
  Future<Map<String, dynamic>> submitReview({
    required String courseId,
    required int rating,
    String? comment,
  }) async {
    try {
      final res = await _dio.post(
        '/api/lms/reviews',
        data: {
          'courseId': courseId,
          'rating': rating,
          if (comment != null && comment.trim().isNotEmpty)
            'comment': comment.trim(),
        },
      );
      final data = res.data as Map<String, dynamic>;
      return Map<String, dynamic>.from(data['review'] as Map);
    } on DioException catch (e) {
      throw _toException(e, 'submit review');
    }
  }

  /// DELETE /api/lms/reviews/:id
  Future<void> deleteReview(String reviewId) async {
    try {
      await _dio.delete('/api/lms/reviews/$reviewId');
    } on DioException catch (e) {
      throw _toException(e, 'delete review');
    }
  }

  // ─── Error helper ──────────────────────────────────────────────────────────
  Exception _toException(DioException e, String action) {
    return Exception('Failed to $action: ${dioErrorMessage(e)}');
  }
}

// ─── Lazy token interceptor ─────────────────────────────────────────────────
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
