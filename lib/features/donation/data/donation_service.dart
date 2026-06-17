import 'package:dio/dio.dart';

import '../../auth/data/auth_service.dart';

/// Payload from GET /api/sadaqa/recipients/public (recipients + aggregate stats).
class SadaqaRecipientsPublicData {
  const SadaqaRecipientsPublicData({
    required this.recipients,
    required this.verifiedRecipientCount,
    required this.totalSadaqaDonated,
  });

  final List<Map<String, dynamic>> recipients;
  final int verifiedRecipientCount;
  final double totalSadaqaDonated;
}

class DonationService {
  DonationService(this._authService);

  final AuthService _authService;

  Dio get _dio {
    final dio = _authService.dio;
    return dio;
  }

  Future<void> _ensureAuth() async {
    final token = await _authService.getStoredToken();
    if (token != null && token.isNotEmpty) _authService.setAuthToken(token);
  }

  /// Fetch organizations that can receive donations (active & approved).
  /// [category] optional – filter by category name (e.g. "Welfare", "Mosque").
  /// [featured] optional – if true, only return organizations marked as featured in the portal.
  Future<List<Map<String, dynamic>>> getOrganizations({
    String? category,
    bool featured = false,
  }) async {
    await _ensureAuth();
    final params = <String, String>{'status': 'active'};
    if (category != null && category.isNotEmpty) params['category'] = category;
    if (featured) params['featured'] = 'true';
    final res = await _dio.get(
      '/api/donations/organizations',
      queryParameters: params,
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['organizations'] as List<dynamic>? ?? [];
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final images =
          (map['images'] as List?)?.map((x) => x.toString()).toList() ??
          const <String>[];
      final logo =
          map['logo'] as String? ??
          map['imageUrl'] as String? ??
          (images.isNotEmpty ? images.first : '');
      if (logo.isNotEmpty) {
        map['logo'] = _resolveImageUrl(logo);
        map['imageUrl'] = map['logo'];
      }
      if (map['totalRaised'] != null) {
        map['amountRaised'] = map['totalRaised'];
      }
      if (map['goalAmount'] == null && map['amount'] != null) {
        map['goalAmount'] = map['amount'];
      }
      return map;
    }).toList();
  }

  /// Fetch featured organizations (shown in Favorite categories on the donation screen).
  Future<List<Map<String, dynamic>>> getFeaturedOrganizations() async {
    return getOrganizations(featured: true);
  }

  /// Fetch donation campaigns for an organization (created in portal).
  /// Returns list of campaigns with id, name, description, goalAmount, imageUrl, totalRaised, etc.
  Future<List<Map<String, dynamic>>> getDonationCampaigns(
    String organizationId,
  ) async {
    if (organizationId.isEmpty) return [];
    await _ensureAuth();
    final res = await _dio.get(
      '/api/donations/campaigns',
      queryParameters: {'organizationId': organizationId},
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['campaigns'] as List<dynamic>? ?? [];
    return _parseCampaignList(list);
  }

  /// Fetch all donation campaigns (from portal Create Donation Campaign). No filter.
  Future<List<Map<String, dynamic>>> getAllDonationCampaigns() async {
    await _ensureAuth();
    final res = await _dio.get('/api/donations/campaigns');
    final data = res.data as Map<String, dynamic>;
    final list = data['campaigns'] as List<dynamic>? ?? [];
    return _parseCampaignList(list);
  }

  /// Fetch donation campaigns marked as featured (starred in portal). Shown in app donation screen carousel.
  Future<List<Map<String, dynamic>>> getFeaturedDonationCampaigns() async {
    await _ensureAuth();
    final res = await _dio.get(
      '/api/donations/campaigns',
      queryParameters: {'featured': 'true'},
    );
    final data = res.data as Map<String, dynamic>;
    final list = data['campaigns'] as List<dynamic>? ?? [];
    return _parseCampaignList(list);
  }

  List<Map<String, dynamic>> _parseCampaignList(List<dynamic> list) {
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final imageUrl = map['imageUrl'] as String? ?? '';
      if (imageUrl.isNotEmpty) {
        map['imageUrl'] = _resolveImageUrl(imageUrl);
      }
      return map;
    }).toList();
  }

  /// Fetch a single organization/campaign by id (for campaign-style donation page).
  /// Returns null if endpoint is missing or returns error.
  Future<Map<String, dynamic>?> getOrganization(String id) async {
    if (id.isEmpty) return null;
    try {
      await _ensureAuth();
      final res = await _dio.get('/api/donations/organizations/$id');
      final data = res.data;
      if (data is! Map<String, dynamic>) return null;
      final raw = data['organization'] as Map<String, dynamic>? ?? data;
      final map = Map<String, dynamic>.from(raw);
      final images =
          (map['images'] as List?)?.map((x) => x.toString()).toList() ??
          const <String>[];
      final logo =
          map['logo'] as String? ??
          map['imageUrl'] as String? ??
          map['mainImage'] as String? ??
          (images.isNotEmpty ? images.first : '');
      if (logo.isNotEmpty) {
        map['logo'] = _resolveImageUrl(logo);
        map['imageUrl'] = map['logo'];
      }
      if (map['totalRaised'] != null) {
        map['amountRaised'] = map['totalRaised'];
      }
      if (map['goalAmount'] == null && map['amount'] != null) {
        map['goalAmount'] = map['amount'];
      }
      return map;
    } on DioException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetch payment methods (and thus payment types) from the backend.
  /// Data is the same as configured in the portal (Payment Method page); each method has type, name, fields.
  /// No auth required; endpoint is public so the app can show options before login.
  Future<List<Map<String, dynamic>>> getPaymentMethods() async {
    try {
      final res = await _dio.get('/api/donations/payment-methods');
      final data = res.data;
      if (data is! Map<String, dynamic>) return [];
      final list = data['paymentMethods'];
      if (list is! List) return [];
      return list.map((e) {
        final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
        final logoUrl = map['logoUrl'] as String? ?? '';
        if (logoUrl.isNotEmpty) {
          map['logoUrl'] = _resolveImageUrl(logoUrl);
        }
        return map;
      }).toList();
    } on DioException catch (e) {
      // Network error, timeout, or 4xx/5xx – ensure app still loads (shows empty methods)
      assert(() {
        // ignore: avoid_print
        print(
          '[DonationService] getPaymentMethods failed: ${e.type} ${e.response?.statusCode} ${e.message}',
        );
        return true;
      }());
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch donation categories (imageUrl resolved for app display).
  Future<List<Map<String, dynamic>>> getCategories() async {
    await _ensureAuth();
    final res = await _dio.get('/api/donations/categories');
    final data = res.data as Map<String, dynamic>;
    final list = data['categories'] as List<dynamic>? ?? [];
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final imageUrl = map['imageUrl'] as String? ?? '';
      if (imageUrl.isNotEmpty) map['imageUrl'] = _resolveImageUrl(imageUrl);
      return map;
    }).toList();
  }

  void _normalizeSadaqaPublicRecipient(Map<String, dynamic> m) {
    final docs = m['documents'];
    if (docs is List) {
      m['documents'] = docs.map((d) {
        if (d is Map) {
          final dm = Map<String, dynamic>.from(d);
          final u = dm['url']?.toString() ?? '';
          if (u.isNotEmpty) dm['url'] = _resolveImageUrl(u);
          return dm;
        }
        return d;
      }).toList();
    }
  }

  /// Resolve image URL so it works from the app (emulator/device).
  /// Backend may return localhost or relative paths; we need the same host as the API.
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
    return url;
  }

  /// Fetch active donation carousels
  Future<List<Map<String, dynamic>>> getCarousels() async {
    final res = await _dio.get('/api/donations/carousel');
    final data = res.data as Map<String, dynamic>;
    final list = data['carousels'] as List<dynamic>? ?? [];
    return list.map((e) {
      final map = Map<String, dynamic>.from(e as Map<String, dynamic>);
      final imageUrl = map['imageUrl'] as String? ?? '';
      map['imageUrl'] = _resolveImageUrl(imageUrl);
      return map;
    }).toList();
  }

  /// Active Sadaqa recipients from the admin portal (public read; no contact details).
  Future<SadaqaRecipientsPublicData> getSadaqaRecipientsPublic() async {
    await _ensureAuth();
    try {
      final res = await _dio.get('/api/sadaqa/recipients/public');
      final data = res.data;
      if (data is! Map<String, dynamic>) {
        return const SadaqaRecipientsPublicData(
          recipients: [],
          verifiedRecipientCount: 0,
          totalSadaqaDonated: 0,
        );
      }
      final list = data['recipients'];
      final recipients = list is! List
          ? <Map<String, dynamic>>[]
          : list.whereType<Map>().map((e) {
              final m = Map<String, dynamic>.from(e);
              _normalizeSadaqaPublicRecipient(m);
              return m;
            }).toList();
      final stats = data['stats'];
      var verified = recipients.length;
      var total = 0.0;
      if (stats is Map<String, dynamic>) {
        verified =
            (stats['verifiedRecipientCount'] as num?)?.toInt() ?? verified;
        total = (stats['totalSadaqaDonated'] as num?)?.toDouble() ?? 0.0;
      }
      return SadaqaRecipientsPublicData(
        recipients: recipients,
        verifiedRecipientCount: verified,
        totalSadaqaDonated: total,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return const SadaqaRecipientsPublicData(
          recipients: [],
          verifiedRecipientCount: 0,
          totalSadaqaDonated: 0,
        );
      }
      rethrow;
    }
  }

  /// Fetch donation records (latest first).
  /// Optional [search] allows narrowing by donor/campaign/id.
  /// [sadaqaOnly] when true requests rows whose metadata marks source as sadaqa (backend filter).
  Future<List<Map<String, dynamic>>> getDonations({
    String? search,
    bool sadaqaOnly = false,
  }) async {
    await _ensureAuth();
    final res = await _dio.get(
      '/api/donations',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (sadaqaOnly) 'sadaqaOnly': 'true',
      },
    );
    final data = res.data;
    if (data is! Map<String, dynamic>) return [];
    final list = data['donations'];
    if (list is! List) return [];
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Submit a direct donation to an organization (and optional campaign) or to a main Campaign.
  /// [organizationCampaignId] optional – when set, donation is linked to that donation-org campaign.
  /// [campaignId] optional – when set (Campaign tab), donation goes to main Campaign; organizationId can be empty.
  /// [organizationId] omit or leave empty for standalone Sadaqa ([metadata] must include `source` + `standalone`).
  /// [paymentMethodFields] optional map of field label/id -> value for the selected payment method.
  Future<Map<String, dynamic>> submitDonation({
    String? organizationId,
    required double amount,
    String currency = 'ETB',
    bool isAnonymous = false,
    String? donorName,
    String? donorPhone,
    String paymentMethod = 'app',
    Map<String, String>? paymentMethodFields,
    String? organizationCampaignId,
    String? campaignId,

    /// Campaign category (from portal /campaigns/categories) for fund allocation.
    String? campaignCategoryId,

    /// Sadaqa flow: `type` recurring + `recurringCycle`, plus structured `metadata` (source: sadaqa).
    String? type,
    String? recurringCycle,
    Map<String, dynamic>? metadata,
  }) async {
    await _ensureAuth();
    final body = <String, dynamic>{
      'amount': amount,
      'currency': currency,
      'isAnonymous': isAnonymous,
      if (donorName != null && donorName.isNotEmpty) 'donorName': donorName,
      if (donorPhone != null && donorPhone.isNotEmpty) 'donorPhone': donorPhone,
      'paymentMethod': paymentMethod,
      if (paymentMethodFields != null && paymentMethodFields.isNotEmpty)
        'paymentMethodFields': paymentMethodFields,
      if (type != null && type.isNotEmpty) 'type': type,
      if (recurringCycle != null && recurringCycle.isNotEmpty)
        'recurringCycle': recurringCycle,
      if (metadata != null && metadata.isNotEmpty) 'metadata': metadata,
    };
    if (campaignId != null && campaignId.isNotEmpty) {
      body['campaignId'] = campaignId;
      if (campaignCategoryId != null && campaignCategoryId.isNotEmpty) {
        body['campaignCategoryId'] = campaignCategoryId;
      }
    } else {
      if (organizationId != null && organizationId.isNotEmpty) {
        body['organizationId'] = organizationId;
      }
      if (organizationCampaignId != null && organizationCampaignId.isNotEmpty) {
        body['organizationCampaignId'] = organizationCampaignId;
      }
    }
    final res = await _dio.post('/api/donations', data: body);
    return res.data as Map<String, dynamic>;
  }
}
