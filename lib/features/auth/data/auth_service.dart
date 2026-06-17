import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../../core/network/auth_api_config.dart';
import 'auth_storage.dart';

class AuthService {
  AuthService({AuthStorage? storage, void Function()? onUnauthorized})
    : _storage = storage ?? AuthStorage(),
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
    _dio.interceptors.add(_UnauthorizedInterceptor(_storage, _onUnauthorized));
  }

  final AuthStorage _storage;
  final void Function()? _onUnauthorized;
  late final Dio _dio;

  void setOnUnauthorized(void Function() callback) {
    // Replace the existing interceptor with updated callback
    _dio.interceptors.removeWhere((e) => e is _UnauthorizedInterceptor);
    _dio.interceptors.add(_UnauthorizedInterceptor(_storage, callback));
  }

  String get baseUrl => AuthApiConfig.baseUrl;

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

  Future<Map<String, dynamic>> login({
    String? email,
    String? phone,
    required String password,
  }) async {
    final res = await _dio.post(
      '/api/auth/login',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'password': password,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  /// POST /api/auth/sadaqa-recipient-login — admin-issued beneficiary portal (not a full app User).
  Future<Map<String, dynamic>> loginSadaqaRecipient({
    required String email,
    required String password,
  }) async {
    final res = await _dio.post(
      '/api/auth/sadaqa-recipient-login',
      data: {'email': email.trim(), 'password': password},
    );
    return res.data as Map<String, dynamic>;
  }

  /// GET /api/sadaqa/recipient-portal/summary — donations attributed to this beneficiary.
  Future<Map<String, dynamic>> fetchSadaqaRecipientPortalSummary() async {
    final res = await _dio.get('/api/sadaqa/recipient-portal/summary');
    return res.data as Map<String, dynamic>;
  }

  /// PATCH /api/sadaqa/recipient-portal/profile — beneficiary updates own contact fields.
  Future<Map<String, dynamic>> patchSadaqaRecipientProfile(
    Map<String, dynamic> body,
  ) async {
    await ensureAuthTokenOnDio();
    final res = await _dio.patch(
      '/api/sadaqa/recipient-portal/profile',
      data: body,
    );
    return res.data as Map<String, dynamic>;
  }

  /// POST /api/sadaqa/recipient-portal/avatar — multipart field [file].
  Future<Map<String, dynamic>> uploadSadaqaRecipientAvatar(
    String filePath,
  ) async {
    await ensureAuthTokenOnDio();
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        filePath,
        filename: p.basename(filePath),
      ),
    });
    // BaseOptions sets Content-Type: application/json. Dio 5 rejects `content-type: null` merged
    // with the resolved contentType — override with multipart so _transformData can set boundary.
    final res = await _dio.post(
      '/api/sadaqa/recipient-portal/avatar',
      data: formData,
      options: Options(contentType: Headers.multipartFormDataContentType),
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> forgotPassword({
    String? email,
    String? phone,
  }) async {
    final res = await _dio.post(
      '/api/auth/forgot-password',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> verifyForgotOtp({
    String? email,
    String? phone,
    required String otp,
  }) async {
    final res = await _dio.post(
      '/api/auth/verify-forgot-otp',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'otp': otp.trim(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<void> resetPassword({
    required String resetToken,
    required String password,
  }) async {
    await _dio.post(
      '/api/auth/reset-password',
      data: {'resetToken': resetToken, 'password': password},
    );
  }

  Future<String?> getStoredToken() => _storage.getToken();

  /// Ensures [Dio] sends Authorization for routes that may run before [authUserProvider] finishes.
  Future<void> ensureAuthTokenOnDio() async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      setAuthToken(token);
    }
  }

  Future<void> saveToken(String token) => _storage.saveToken(token);

  /// Clears stored JWT and removes the Authorization interceptor so no further API calls use the old session.
  Future<void> logout() async {
    await _storage.deleteToken();
    setAuthToken(null);
  }

  void setAuthToken(String? token) {
    _dio.interceptors.removeWhere((e) => e is _AuthInterceptor);
    if (token != null && token.isNotEmpty) {
      _dio.interceptors.add(_AuthInterceptor(token));
    }
  }

  Future<Map<String, dynamic>> getMe() async {
    final res = await _dio.get('/api/user/me');
    return res.data as Map<String, dynamic>;
  }

  /// GET /api/user/coin-packages — LMS wallet packs + whether simulated top-up is allowed.
  Future<Map<String, dynamic>> fetchCoinPackages() async {
    try {
      await ensureAuthTokenOnDio();
      final res = await _dio.get('/api/user/coin-packages');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map && d['error'] is String) {
        throw Exception(d['error'] as String);
      }
      rethrow;
    }
  }

  /// POST /api/user/coins/purchase — adds coins when server has ALLOW_SIMULATED_COIN_PURCHASE.
  Future<Map<String, dynamic>> purchaseCoinPackage(String packageId) async {
    try {
      await ensureAuthTokenOnDio();
      final res = await _dio.post(
        '/api/user/coins/purchase',
        data: {'packageId': packageId.trim()},
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map && d['error'] is String) {
        throw Exception(d['error'] as String);
      }
      if (e.response?.statusCode == 503) {
        throw Exception(
          'Coin purchases are not enabled on this server. Contact support to add coins.',
        );
      }
      rethrow;
    }
  }

  /// POST /api/user/coins/checkout — records payment like donations + credits coins.
  Future<Map<String, dynamic>> submitCoinPackageCheckout({
    required String packageId,
    String paymentMethod = 'app',
    Map<String, String>? paymentMethodFields,
    bool isAnonymous = false,
  }) async {
    try {
      await ensureAuthTokenOnDio();
      final res = await _dio.post(
        '/api/user/coins/checkout',
        data: {
          'packageId': packageId.trim(),
          'paymentMethod': paymentMethod,
          if (paymentMethodFields != null && paymentMethodFields.isNotEmpty)
            'paymentMethodFields': paymentMethodFields,
          'isAnonymous': isAnonymous,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is Map && d['error'] is String) {
        throw Exception(d['error'] as String);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    final res = await _dio.put('/api/user/profile', data: data);
    return res.data as Map<String, dynamic>;
  }

  Dio get dio => _dio;
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this.token);
  final String token;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
}

/// Global 401 interceptor — clears token and fires onUnauthorized callback
class _UnauthorizedInterceptor extends Interceptor {
  _UnauthorizedInterceptor(this._storage, this._onUnauthorized);
  final AuthStorage _storage;
  final void Function()? _onUnauthorized;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      // Clear stored token
      await _storage.deleteToken();
      // Notify app layer (e.g., to navigate to login)
      _onUnauthorized?.call();
    }
    handler.next(err);
  }
}
