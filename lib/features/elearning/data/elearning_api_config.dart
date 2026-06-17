import 'package:flutter/foundation.dart';

import '../../../core/network/auth_api_config.dart';

/// Base URL for E-Learning (LMS) API calls in the mobile app.
///
/// When [ELEARNING_API_BASE_URL] is set at build time, LMS requests use the
/// dedicated E-Learning backend (`elearning_backend`). Otherwise they use the
/// main API ([AuthApiConfig.baseUrl]) for backward compatibility.
class ElearningApiConfig {
  ElearningApiConfig._();

  static const String _envElearningBaseUrl = String.fromEnvironment(
    'ELEARNING_API_BASE_URL',
    defaultValue: '',
  );

  static String get baseUrl {
    final override = _envElearningBaseUrl.trim();
    if (override.isNotEmpty) {
      return _normalizeBaseUrl(override);
    }
    return AuthApiConfig.baseUrl;
  }

  static String _normalizeBaseUrl(String url) {
    var normalized = url;
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Whether LMS calls are routed to a separate E-Learning backend.
  static bool get usesDedicatedBackend =>
      _envElearningBaseUrl.trim().isNotEmpty;

  /// Typical local E-Learning backend port (elearning_backend default).
  static String get defaultDevBaseUrl {
    if (kIsWeb) return 'http://localhost:3001';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3001';
      default:
        return 'http://localhost:3001';
    }
  }
}
