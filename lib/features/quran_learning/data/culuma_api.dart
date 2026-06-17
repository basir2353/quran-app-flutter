import 'package:dio/dio.dart';

import 'package:quran_app/core/network/auth_api_config.dart';
import 'quran_learning_courses_api.dart';

/// One lesson row inside a Culuma (from GET /api/culuma/:id `courseItems`).
class CulumaCourseItemModel {
  CulumaCourseItemModel({
    required this.id,
    required this.title,
    required this.description,
    required this.contentType,
    required this.sortOrder,
    required this.priceAmount,
    required this.currency,
    required this.hasAccess,
    required this.isPurchased,
    this.contentUrl,
    this.textContent,
  });

  final String id;
  final String title;
  final String description;
  final String contentType;
  final int sortOrder;
  final double priceAmount;
  final String currency;

  /// True when this lesson’s media/text is unlocked (bundle access, free lesson, or bought).
  final bool hasAccess;

  /// True when the student bought this lesson individually.
  final bool isPurchased;
  final String? contentUrl;
  final String? textContent;

  /// Display label for the lesson price (shown in the student app).
  String get priceLabel {
    if (priceAmount == 0) return 'Free';
    final whole = (priceAmount - priceAmount.round()).abs() < 0.001;
    final amt = whole
        ? priceAmount.toStringAsFixed(0)
        : priceAmount.toStringAsFixed(2);
    return '$amt $currency';
  }

  factory CulumaCourseItemModel.fromJson(Map<String, dynamic> j) {
    final contentUrl = j['contentUrl'] as String?;
    final textContent = j['textContent'] as String?;
    final priceAmount = CulumaModel._moneyToDouble(j['priceAmount']);
    final unlockedByPayload =
        (contentUrl != null && contentUrl.trim().isNotEmpty) ||
        (textContent != null && textContent.trim().isNotEmpty);
    // Trust API `hasAccess`; only infer from payload for free lessons (older APIs).
    final hasAccess =
        j['hasAccess'] == true || (priceAmount == 0 && unlockedByPayload);
    return CulumaCourseItemModel(
      id: j['id'] as String,
      title: j['title'] as String? ?? '',
      description: j['description'] as String? ?? '',
      contentType: j['contentType'] as String? ?? 'text',
      sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
      priceAmount: priceAmount,
      currency: (j['currency'] as String?)?.trim().isNotEmpty == true
          ? (j['currency'] as String).trim()
          : 'ETB',
      hasAccess: hasAccess,
      isPurchased: j['isPurchased'] == true,
      contentUrl: contentUrl,
      textContent: textContent,
    );
  }
}

/// Backend stores `/uploads/...` paths; resolve against API base so images load on device/emulator.
String resolveCulumaMediaUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  final u = url.trim();
  if (u.startsWith('http://') || u.startsWith('https://')) return u;
  final base = AuthApiConfig.baseUrl;
  return u.startsWith('/') ? '$base$u' : '$base/$u';
}

/// A single Culuma row returned by the API.
class CulumaModel {
  CulumaModel({
    required this.id,
    required this.title,
    required this.description,
    required this.contentType,
    required this.priceAmount,
    required this.currency,
    required this.category,
    required this.durationSecs,
    required this.isFeatured,
    required this.allowDownload,
    this.thumbnailUrl,
    this.contentUrl,
    this.previewUrl,
    this.textContent,
    this.purchaseCount = 0,
    this.isPurchased = false,
    this.isFree = false,
    this.progress,
    this.courseItems,
    this.isLinkedFromQuranCourse = false,
  });

  final String id;
  final String title;
  final String description;
  final String contentType; // video | audio | pdf | text
  final double priceAmount;
  final String currency;
  final String? category;
  final int durationSecs;
  final bool isFeatured;
  final bool allowDownload;
  final String? thumbnailUrl;
  final String? contentUrl;
  final String? previewUrl;
  final String? textContent;
  final int purchaseCount;
  final bool isPurchased;
  final bool isFree;
  final CulumaProgress? progress;
  final List<CulumaCourseItemModel>? courseItems;

  /// Shown in “My Culuma” when this item is the Culuma linked to the student’s enrolled Quran course (admin).
  final bool isLinkedFromQuranCourse;

  CulumaModel copyForCourseLink({
    bool isLinkedFromQuranCourse = true,
    bool? isPurchased,
  }) {
    return CulumaModel(
      id: id,
      title: title,
      description: description,
      contentType: contentType,
      priceAmount: priceAmount,
      currency: currency,
      category: category,
      durationSecs: durationSecs,
      isFeatured: isFeatured,
      allowDownload: allowDownload,
      thumbnailUrl: thumbnailUrl,
      contentUrl: contentUrl,
      previewUrl: previewUrl,
      textContent: textContent,
      purchaseCount: purchaseCount,
      isPurchased: isPurchased ?? this.isPurchased,
      isFree: isFree,
      progress: progress,
      courseItems: courseItems,
      isLinkedFromQuranCourse: isLinkedFromQuranCourse,
    );
  }

  factory CulumaModel.fromJson(Map<String, dynamic> j) {
    return CulumaModel(
      id: j['id'] as String,
      title: j['title'] as String? ?? '',
      description: j['description'] as String? ?? '',
      contentType: j['contentType'] as String? ?? 'video',
      priceAmount: _moneyToDouble(j['priceAmount']),
      currency: j['currency'] as String? ?? 'ETB',
      category: j['category'] as String?,
      durationSecs: (j['durationSecs'] as num?)?.toInt() ?? 0,
      isFeatured: j['isFeatured'] == true,
      allowDownload: j['allowDownload'] == true,
      thumbnailUrl: j['thumbnailUrl'] as String?,
      contentUrl: j['contentUrl'] as String?,
      previewUrl: j['previewUrl'] as String?,
      textContent: j['textContent'] as String?,
      purchaseCount: (j['_count']?['purchases'] as num?)?.toInt() ?? 0,
      isPurchased: j['isPurchased'] == true,
      isFree: j['isFree'] == true || _moneyToDouble(j['priceAmount']) == 0,
      progress: j['progress'] is Map
          ? CulumaProgress.fromJson(
              Map<String, dynamic>.from(j['progress'] as Map),
            )
          : null,
      courseItems: j['courseItems'] is List
          ? (j['courseItems'] as List)
                .map(
                  (e) => CulumaCourseItemModel.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList()
          : null,
      isLinkedFromQuranCourse: j['isLinkedFromQuranCourse'] == true,
    );
  }

  static double _moneyToDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }
}

class CulumaProgress {
  CulumaProgress({required this.positionSecs, required this.isComplete});

  final int positionSecs;
  final bool isComplete;

  factory CulumaProgress.fromJson(Map<String, dynamic> j) {
    return CulumaProgress(
      positionSecs: (j['positionSecs'] as num?)?.toInt() ?? 0,
      isComplete: j['isComplete'] == true,
    );
  }
}

/// GET /api/culuma  — published list with isPurchased flag.
Future<List<CulumaModel>> fetchCulumas(
  Dio dio, {
  String? search,
  String? category,
  String? contentType,
  String sort = 'newest',
  int page = 1,
  int limit = 20,
}) async {
  final res = await dio.get<Map<String, dynamic>>(
    '/api/culuma',
    queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (category != null && category.isNotEmpty) 'category': category,
      if (contentType != null && contentType.isNotEmpty)
        'contentType': contentType,
      'sort': sort,
      'page': page,
      'limit': limit,
    },
  );
  final data = res.data;
  if (data == null) return [];
  final raw = data['items'];
  if (raw is! List) return [];
  return raw
      .map((e) => CulumaModel.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}

/// GET /api/culuma/:id — single culuma detail (content URL unlocked if purchased).
Future<CulumaModel?> fetchCulumaDetail(Dio dio, String id) async {
  try {
    final res = await dio.get<Map<String, dynamic>>('/api/culuma/$id');
    if (res.data == null) return null;
    return CulumaModel.fromJson(res.data!);
  } on DioException catch (e) {
    if (e.response?.statusCode == 404) return null;
    rethrow;
  }
}

/// GET /api/culuma/me/purchases — culumas the student has bought.
Future<List<CulumaModel>> fetchMyCulumas(Dio dio) async {
  final res = await dio.get<List<dynamic>>('/api/culuma/me/purchases');
  final data = res.data;
  if (data == null) return [];
  return data
      .map((e) {
        final row = Map<String, dynamic>.from(e as Map);
        // purchases endpoint wraps culuma inside `culuma` key
        final c = row['culuma'] as Map?;
        if (c == null) return null;
        final merged = <String, dynamic>{
          ...Map<String, dynamic>.from(c),
          'isPurchased': true,
          'isFree': false,
          if (row['progress'] != null) 'progress': row['progress'],
        };
        return CulumaModel.fromJson(merged);
      })
      .whereType<CulumaModel>()
      .toList();
}

/// POST /api/culuma/:id/purchase — record a purchase.
Future<bool> purchaseCuluma(
  Dio dio,
  String culumaId, {
  String? reference,
}) async {
  try {
    await dio.post<Map<String, dynamic>>(
      '/api/culuma/$culumaId/purchase',
      data: {if (reference != null) 'reference': reference},
    );
    return true;
  } on DioException catch (e) {
    if (e.response?.statusCode == 409) return true; // already purchased
    rethrow;
  }
}

/// POST /api/culuma/:id/course-items/:itemId/purchase — buy one lesson.
Future<bool> purchaseCulumaCourseItem(
  Dio dio,
  String culumaId,
  String courseItemId, {
  String? reference,
}) async {
  try {
    await dio.post<Map<String, dynamic>>(
      '/api/culuma/$culumaId/course-items/$courseItemId/purchase',
      data: {
        if (reference != null && reference.isNotEmpty) 'reference': reference,
      },
    );
    return true;
  } on DioException catch (e) {
    if (e.response?.statusCode == 409) {
      final body = e.response?.data;
      final err = body is Map ? body['error']?.toString() ?? '' : '';
      if (err.contains('Lesson already') || err.contains('already purchased')) {
        return true;
      }
    }
    rethrow;
  }
}

/// POST /api/culuma/:id/progress — update playback position.
Future<void> updateCulumaProgress(
  Dio dio,
  String culumaId, {
  required int positionSecs,
}) async {
  await dio.post<Map<String, dynamic>>(
    '/api/culuma/$culumaId/progress',
    data: {'positionSecs': positionSecs},
  );
}

/// Culumas linked in the admin to the student’s active [GET /api/lms/enrollments/me] Quran Learning course(s).
/// Merges with the published catalog for full display; [alreadyHaveIds] skips items already in “My Culuma” (e.g. purchased).
Future<List<CulumaModel>> fetchCulumaModelsLinkedFromQuranCourses(
  Dio dio, {
  required Set<String> alreadyHaveIds,
}) async {
  final enrollments = await fetchQuranLearningMyEnrollments(dio);
  final summaries = <String, Map<String, dynamic>>{};
  for (final e in enrollments) {
    if (e['status']?.toString() == 'dropped') continue;
    final course = e['course'];
    if (course is! Map) continue;
    if (course['catalogSection']?.toString() != 'quran_learning') continue;
    final cul = course['culuma'];
    if (cul is! Map) continue;
    final id = cul['id']?.toString().trim();
    if (id == null || id.isEmpty) continue;
    if (summaries.containsKey(id)) continue;
    summaries[id] = Map<String, dynamic>.from(cul);
  }
  if (summaries.isEmpty) return [];

  final allPublished = await fetchCulumas(dio, page: 1, limit: 200);
  final byId = {for (final c in allPublished) c.id: c};

  final out = <CulumaModel>[];
  for (final e in summaries.entries) {
    final id = e.key;
    if (alreadyHaveIds.contains(id)) continue;
    final fromCatalog = byId[id];
    if (fromCatalog != null) {
      out.add(fromCatalog.copyForCourseLink(isLinkedFromQuranCourse: true));
    } else {
      out.add(_culumaModelFromLmsCulumaSummary(e.value));
    }
  }
  return out;
}

CulumaModel _culumaModelFromLmsCulumaSummary(Map<String, dynamic> cul) {
  return CulumaModel(
    id: cul['id'] as String,
    title: (cul['title'] as String?)?.trim().isNotEmpty == true
        ? (cul['title'] as String).trim()
        : 'Culuma',
    description: (cul['description'] as String?)?.trim() ?? '',
    contentType: (cul['contentType'] as String?)?.trim().isNotEmpty == true
        ? (cul['contentType'] as String).trim()
        : 'video',
    priceAmount: 0,
    currency: 'ETB',
    category: null,
    durationSecs: 0,
    isFeatured: false,
    allowDownload: false,
    thumbnailUrl: cul['thumbnailUrl'] as String?,
    isPurchased: false,
    isFree: true,
    isLinkedFromQuranCourse: true,
  );
}
