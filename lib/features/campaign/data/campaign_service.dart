import 'package:dio/dio.dart';

import '../../auth/data/auth_service.dart';

class CampaignService {
  CampaignService(this._authService);

  final AuthService _authService;

  Dio get _dio {
    final dio = _authService.dio;
    return dio;
  }

  Future<void> _ensureAuth() async {
    final token = await _authService.getStoredToken();
    if (token != null && token.isNotEmpty) _authService.setAuthToken(token);
  }

  /// Fetch campaign categories (from portal /campaigns/categories). Used for Campaign tab category picker.
  /// Resolves [imageUrl] for each category so images display correctly on device/emulator.
  Future<List<Map<String, dynamic>>> getCategories() async {
    await _ensureAuth();
    final res = await _dio.get('/api/campaigns/categories');
    final data = res.data as Map<String, dynamic>;
    final list = data['categories'] as List<dynamic>? ?? [];
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final imageUrl = (map['imageUrl'] ?? map['image_url']) as String? ?? '';
      if (imageUrl.isNotEmpty) {
        map['imageUrl'] = _resolveImageUrl(imageUrl);
      }
      return map;
    }).toList();
  }

  /// Fetch published, active campaigns for the app (inactive = goal reached or manually turned off).
  /// [categorySlug] optional – filter by category slug (from portal /campaigns/categories).
  Future<List<Map<String, dynamic>>> getCampaigns({
    String? categorySlug,
  }) async {
    await _ensureAuth();
    final params = <String, String>{
      'status': 'published',
      'activeOnly': 'true',
    };
    if (categorySlug != null && categorySlug.isNotEmpty) {
      params['category'] = categorySlug;
    }
    final res = await _dio.get('/api/campaigns', queryParameters: params);
    final data = res.data as Map<String, dynamic>;
    final list = data['campaigns'] as List<dynamic>? ?? [];
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final mainImage = map['mainImage'] as String? ?? '';
      if (mainImage.isNotEmpty) {
        map['mainImage'] = _resolveImageUrl(mainImage);
      }
      return map;
    }).toList();
  }

  /// Resolve image URL for app (emulator/device). Backend may return relative or localhost paths.
  String _resolveImageUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    final base = _authService.baseUrl.replaceFirst(RegExp(r'/$'), '');
    if (url.startsWith('http')) {
      if (url.contains('localhost') || url.contains('127.0.0.1')) {
        try {
          final uri = Uri.parse(url);
          final baseUri = Uri.parse(base);
          return Uri(
            scheme: baseUri.scheme,
            host: baseUri.host,
            port: baseUri.port,
            path: uri.path,
            query: uri.query,
          ).toString();
        } catch (_) {
          return url;
        }
      }
      return url;
    }
    if (url.startsWith('/')) return '$base$url';
    return '$base/$url';
  }

  /// Fetch a single campaign by ID (includes faq, detailedDescription, etc.).
  Future<Map<String, dynamic>> getCampaignById(String id) async {
    await _ensureAuth();
    final res = await _dio.get('/api/campaigns/$id');
    final data = res.data as Map<String, dynamic>;
    // Backend may wrap the result inside a "campaign" key.
    final campaign = (data['campaign'] as Map<String, dynamic>?) ?? data;
    final map = Map<String, dynamic>.from(campaign);
    final mainImage = map['mainImage'] as String? ?? '';
    if (mainImage.isNotEmpty) {
      map['mainImage'] = _resolveImageUrl(mainImage);
    }
    // Resolve all gallery image URLs
    final rawGallery = map['galleryImages'];
    if (rawGallery is List) {
      map['galleryImages'] = rawGallery
          .whereType<String>()
          .where((u) => u.isNotEmpty)
          .map(_resolveImageUrl)
          .toList();
    }
    return map;
  }

  /// Submit a donation to a campaign.
  Future<Map<String, dynamic>> submitCampaignDonation({
    required String campaignId,
    required double amount,
    String currency = 'ETB',
    bool isAnonymous = false,
    String? donorName,
    String? donorPhone,
  }) async {
    await _ensureAuth();
    final res = await _dio.post(
      '/api/donations',
      data: {
        'campaignId': campaignId,
        'amount': amount,
        'currency': currency,
        'isAnonymous': isAnonymous,
        if (donorName != null && donorName.isNotEmpty) 'donorName': donorName,
        if (donorPhone != null && donorPhone.isNotEmpty)
          'donorPhone': donorPhone,
        'paymentMethod': 'app',
      },
    );
    return res.data as Map<String, dynamic>;
  }
}
