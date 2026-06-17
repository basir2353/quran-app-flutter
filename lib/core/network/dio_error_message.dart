import 'package:dio/dio.dart';

import 'auth_api_config.dart';

/// Human-readable message for a failed Dio request (server body or connection/timeout).
String dioErrorMessage(DioException e) {
  final data = e.response?.data;
  if (data is Map) {
    final err = data['error'] ?? data['message'];
    if (err != null && err.toString().trim().isNotEmpty) {
      return err.toString();
    }
  }
  final code = e.response?.statusCode;
  if (code != null) {
    if (code == 404) {
      return 'Server error (404). If this is your own API, confirm the server is running and '
          'use --dart-define=API_BASE_URL=http://<host>:<port> (Android emulator: 10.0.2.2 for localhost).';
    }
    if (code == 401) {
      return 'Server error (401). Try signing in again, or check that the API allows this request.';
    }
    return 'Server error ($code)';
  }
  if (e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.sendTimeout ||
      e.type == DioExceptionType.receiveTimeout) {
    return 'Request timed out. Check your connection and that the API server is running.';
  }
  if (e.type == DioExceptionType.connectionError) {
    final base = AuthApiConfig.baseUrl;
    final m = e.message?.trim();
    final isLocalDev =
        base.contains('10.0.2.2') ||
        base.contains('127.0.0.1') ||
        base.contains('localhost');
    final tail = isLocalDev
        ? 'App is using API base: $base. Start Quaran_Backend_app on port 3000, or use '
              '--dart-define=API_BASE_URL=${AuthApiConfig.productionBaseUrl} for the hosted API.'
        : 'App is using API base: $base. Check your network, or set '
              '--dart-define=API_BASE_URL=... if you use a different API.';
    if (m != null && m.isNotEmpty) {
      return 'Cannot reach server ($m). $tail';
    }
    return 'Cannot reach server. $tail';
  }
  final fallback = e.message?.trim();
  if (fallback != null && fallback.isNotEmpty) return fallback;
  return 'Network error';
}
