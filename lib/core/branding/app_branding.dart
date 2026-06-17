import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/core/network/auth_api_config.dart';

/// Public branding from `GET /api/branding` (no auth).
class AppBranding {
  final String? portalLogoUrl;
  final String? mobileAppLogoUrl;

  const AppBranding({this.portalLogoUrl, this.mobileAppLogoUrl});

  factory AppBranding.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AppBranding();
    return AppBranding(
      portalLogoUrl: _asTrimmedString(json['portalLogoUrl']),
      mobileAppLogoUrl: _asTrimmedString(json['mobileAppLogoUrl']),
    );
  }

  static String? _asTrimmedString(Object? value) {
    if (value == null) return null;
    if (value is! String) return value.toString().trim().isEmpty ? null : value.toString().trim();
    final s = value.trim();
    return s.isEmpty ? null : s;
  }

  /// Absolute URL for the mobile app logo image, or null to use bundled assets.
  String? get resolvedMobileLogoUrl {
    final raw = mobileAppLogoUrl?.trim();
    if (raw == null || raw.isEmpty) return null;

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      final parsed = Uri.tryParse(raw);
      if (parsed == null) return raw;
      final host = parsed.host.toLowerCase();
      // Portal often stores full URLs with localhost; the Android emulator cannot load those.
      if (host == 'localhost' || host == '127.0.0.1') {
        final api = Uri.parse(AuthApiConfig.baseUrl.replaceAll(RegExp(r'/$'), ''));
        return api
            .replace(
              path: parsed.path,
              query: parsed.hasQuery ? parsed.query : null,
            )
            .toString();
      }
      return raw;
    }

    final base = AuthApiConfig.baseUrl.replaceAll(RegExp(r'/$'), '');
    return raw.startsWith('/') ? '$base$raw' : '$base/$raw';
  }
}

Map<String, dynamic>? _decodeBrandingBody(dynamic data) {
  if (data == null) return null;
  if (data is! Map) return null;
  return Map<String, dynamic>.from(data);
}

final appBrandingProvider = FutureProvider<AppBranding>((ref) async {
  final base = AuthApiConfig.baseUrl.replaceAll(RegExp(r'/$'), '');
  final dio = Dio(
    BaseOptions(
      baseUrl: base,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: const {'Accept': 'application/json'},
      responseType: ResponseType.json,
    ),
  );
  try {
    final res = await dio.get<dynamic>('/api/branding');
    final map = _decodeBrandingBody(res.data);
    final branding = AppBranding.fromJson(map);
    if (kDebugMode) {
      debugPrint(
        '[AppBranding] OK base=$base mobile=${branding.mobileAppLogoUrl ?? "(none)"} '
        'resolved=${branding.resolvedMobileLogoUrl ?? "(none)"}',
      );
    }
    return branding;
  } catch (e, st) {
    debugPrint('[AppBranding] GET /api/branding failed (using defaults): $e');
    if (kDebugMode) {
      debugPrint('$st');
    }
    return const AppBranding();
  }
});
