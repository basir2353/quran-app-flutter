import 'package:flutter/foundation.dart';

/// Backend API base URL for auth, community features, LMS, and Quran API data ([DioClient]).
///
/// **Debug/Profile without `API_BASE_URL` set:** uses [defaultDevBaseUrl] (local backend).
/// **Release without `API_BASE_URL` set:** uses [productionBaseUrl] (`https://api.afonestop.com`).
/// You can always override with `--dart-define=API_BASE_URL=...`.
class AuthApiConfig {
  AuthApiConfig._();

  /// Hosted Quran project API (release default when `API_BASE_URL` is not set).
  static const String productionBaseUrl = 'https://api.afonestop.com';

  /// Typical base URL for a local backend on port 3000 — use with `--dart-define=API_BASE_URL=...`.
  /// Kept as an explicit override option for local development.
  static String get defaultDevBaseUrl {
    if (kIsWeb) return 'http://localhost:3000';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3000';
      default:
        return 'http://localhost:3000';
    }
  }

  /// Set at build time to override the default (dev/prod). When omitted, we pick
  /// [defaultDevBaseUrl] for debug/profile and [productionBaseUrl] for release.
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Suffixes to remove from a pasted API URL (longest first). Avoids
  /// `baseUrl + /api/v1/lms/catalog` becoming `.../api/lms/api/v1/lms/catalog` (404).
  static const List<String> _baseUrlSuffixesToStrip = [
    '/api/v1/lms/catalog',
    '/api/lms/catalog',
    '/api/v1/lms',
    '/api/lms',
    '/api/v1',
    '/api',
  ];

  static String get baseUrl {
    var url = _envBaseUrl.trim();
    if (url.isEmpty) url = kReleaseMode ? productionBaseUrl : defaultDevBaseUrl;
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    url = _fixLikelyMistypedDevPort(url);
    var lower = url.toLowerCase();
    var changed = true;
    while (changed) {
      changed = false;
      for (final suffix in _baseUrlSuffixesToStrip) {
        if (lower.endsWith(suffix)) {
          url = url.substring(0, url.length - suffix.length);
          while (url.endsWith('/')) {
            url = url.substring(0, url.length - 1);
          }
          lower = url.toLowerCase();
          changed = true;
          break;
        }
      }
    }
    return url;
  }

  /// `--dart-define=...:300` (missing trailing 0) → `:3000` for common dev hosts.
  static String _fixLikelyMistypedDevPort(String url) {
    final u = Uri.tryParse(url);
    if (u == null || !u.hasPort || u.port != 300) return url;
    final h = u.host.toLowerCase();
    if (h != '10.0.2.2' && h != '127.0.0.1' && h != 'localhost') {
      return url;
    }
    return u.replace(port: 3000).toString();
  }

  static const int connectTimeout = 30000;
  static const int receiveTimeout = 30000;
}
