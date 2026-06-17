import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../../core/network/auth_api_config.dart';
import '../../auth/data/auth_storage.dart';

/// Auth API client for the **Quran Learning** module only.
/// Uses a separate stored JWT from the main app ([AuthService] / [AuthStorage.getToken]).
class QuranLearningAuthService {
  QuranLearningAuthService({
    AuthStorage? storage,
    void Function()? onUnauthorized,
  }) : _storage = storage ?? AuthStorage(),
       _onUnauthorized = onUnauthorized {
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
    _dio.interceptors.add(
      _QuranLearningUnauthorizedInterceptor(_storage, _onUnauthorized),
    );
  }

  final AuthStorage _storage;
  final void Function()? _onUnauthorized;
  late final Dio _dio;

  void setOnUnauthorized(void Function() callback) {
    _dio.interceptors.removeWhere(
      (e) => e is _QuranLearningUnauthorizedInterceptor,
    );
    _dio.interceptors.add(
      _QuranLearningUnauthorizedInterceptor(_storage, callback),
    );
  }

  Future<Map<String, dynamic>> register({
    required String email,
    String? phone,
    required String username,
    required String password,
    Map<String, dynamic>? registrationMetadata,
  }) async {
    final res = await _dio.post(
      '/api/auth/register',
      data: {
        'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'username': username.trim(),
        'password': password,
        if (registrationMetadata != null && registrationMetadata.isNotEmpty)
          'registrationMetadata': registrationMetadata,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  /// Public list for teacher signup (no JWT).
  Future<List<Map<String, dynamic>>> fetchPublicTeacherSpecializations() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/quran-learning/teacher-specializations',
    );
    final data = res.data;
    final raw = data?['specializations'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> verifyOtp({
    String? email,
    String? phone,
    required String otp,
  }) async {
    final res = await _dio.post(
      '/api/auth/verify-otp',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'otp': otp.trim(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  /// [quranLearningRole] — when set, the server checks [QuranLearningProfile.role] matches
  /// (`STUDENT` | `TEACHER` | `PARENT`).
  ///
  /// Optional [linkedStudentUserId] for parents: child's **6-character Student ID** or legacy
  /// **User ID** / **Registration ID** — merges an extra link at sign-in. Omit when the parent
  /// profile already lists linked children (email + password only).
  Future<Map<String, dynamic>> login({
    String? email,
    String? phone,
    required String password,
    String? quranLearningRole,
    String? linkedStudentUserId,
  }) async {
    final res = await _dio.post(
      '/api/auth/login',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'password': password,
        if (quranLearningRole != null && quranLearningRole.isNotEmpty)
          'quranLearningRole': quranLearningRole,
        if (linkedStudentUserId != null &&
            linkedStudentUserId.trim().isNotEmpty)
          'linkedStudentUserId': linkedStudentUserId.trim(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<String?> getStoredToken() => _storage.getAnyQuranLearningToken();

  Future<void> ensureAuthTokenOnDio() async {
    final token = await _storage.getAnyQuranLearningToken();
    if (token != null && token.isNotEmpty) {
      setAuthToken(token);
    }
  }

  /// Persists the Quran Learning JWT according to [stayLoggedIn] (persistent vs session-only).
  Future<void> persistQuranLearningLogin(
    String token, {
    required bool stayLoggedIn,
  }) async {
    await _storage.saveQuranLearningStayLoggedIn(stayLoggedIn);
    if (stayLoggedIn) {
      await _storage.deleteQuranLearningEphemeralToken();
      await _storage.saveQuranLearningToken(token);
    } else {
      await _storage.deleteQuranLearningToken();
      await _storage.saveQuranLearningEphemeralToken(token);
    }
  }

  /// Saves a persistent Quran Learning token and enables stay-logged-in (e.g. after OTP signup).
  Future<void> saveQuranLearningToken(String token) async {
    await persistQuranLearningLogin(token, stayLoggedIn: true);
  }

  Future<void> logout() async {
    await _storage.clearAllQuranLearningTokens();
    setAuthToken(null);
  }

  void setAuthToken(String? token) {
    _dio.interceptors.removeWhere((e) => e is _QuranLearningAuthInterceptor);
    if (token != null && token.isNotEmpty) {
      _dio.interceptors.add(_QuranLearningAuthInterceptor(token));
    }
  }

  Future<Map<String, dynamic>> getMe() async {
    final res = await _dio.get('/api/user/me');
    return res.data as Map<String, dynamic>;
  }

  /// POST `/api/user/profile-photo` — multipart field [file]; returns stored relative URL on user.
  Future<String> uploadProfilePhoto(String filePath) async {
    await ensureAuthTokenOnDio();
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: p.basename(filePath),
      ),
    });
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/user/profile-photo',
      data: formData,
      options: Options(contentType: Headers.multipartFormDataContentType),
    );
    final data = res.data;
    final url = data?['profilePhoto']?.toString().trim();
    if (url == null || url.isEmpty) {
      throw StateError(
        'quran_learning_auth_service: missing profilePhoto in upload response',
      );
    }
    return url;
  }

  /// Parent only: link another child by 6-character Student ID (or legacy User / profile id).
  /// Returns `true` if the student was already linked (no-op).
  Future<bool> linkParentStudent(String studentId) async {
    final res = await _dio.post(
      '/api/quran-learning/parent/link-student',
      data: {'studentId': studentId.trim()},
    );
    final data = res.data;
    return data is Map && data['alreadyLinked'] == true;
  }

  /// Parent only: linked child's task list + `studentCoinBalance` + `certificateCount`.
  Future<Map<String, dynamic>> fetchParentStudentQlSummary({
    required String studentUserId,
  }) async {
    final res = await _dio.get(
      '/api/quran-learning/parent/students/$studentUserId/tasks',
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Parent only: admin-sent Quran Learning alerts (`quran_learning_*` notification types).
  Future<Map<String, dynamic>> fetchParentQlNotifications() async {
    final res = await _dio.get('/api/quran-learning/parent/notifications');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> markParentQlNotificationRead(String notificationId) async {
    await _dio.patch(
      '/api/quran-learning/parent/notifications/$notificationId/read',
    );
  }

  Future<void> markAllParentQlNotificationsRead() async {
    await _dio.patch('/api/quran-learning/parent/notifications/read-all');
  }

  Dio get dio => _dio;
}

class _QuranLearningAuthInterceptor extends Interceptor {
  _QuranLearningAuthInterceptor(this.token);
  final String token;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
}

class _QuranLearningUnauthorizedInterceptor extends Interceptor {
  _QuranLearningUnauthorizedInterceptor(this._storage, this._onUnauthorized);
  final AuthStorage _storage;
  final void Function()? _onUnauthorized;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      await _storage.clearAllQuranLearningTokens();
      _onUnauthorized?.call();
    }
    handler.next(err);
  }
}
