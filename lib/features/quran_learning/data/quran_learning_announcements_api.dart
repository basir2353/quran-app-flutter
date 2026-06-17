import 'package:dio/dio.dart';

Future<T> _qlGetWithV1Fallback<T>({
  required Dio dio,
  required List<String> paths,
  required T Function(Map<String, dynamic>? data) parse,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      final res = await dio.get<Map<String, dynamic>>(path);
      return parse(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('quran_learning_announcements_api: no path matched');
}

/// Published (and expired) announcements for the signed-in app user.
Future<List<Map<String, dynamic>>> fetchAnnouncementsMobile(Dio dio) async {
  return _qlGetWithV1Fallback(
    dio: dio,
    paths: const ['/api/announcements/mobile', '/api/v1/announcements/mobile'],
    parse: (data) {
      if (data == null) return [];
      final raw = data['announcements'];
      if (raw is! List) return [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    },
  );
}

/// Published announcements only, pinned first then newest first.
/// Rows with no `status` field are kept (e.g. teacher-dashboard summaries).
List<Map<String, dynamic>> prepareQlPublishedAnnouncements(
  List<Map<String, dynamic>> rows,
) {
  final published = <Map<String, dynamic>>[];
  for (final e in rows) {
    final st = e['status']?.toString().toLowerCase() ?? '';
    if (st.isNotEmpty && st != 'published') continue;
    published.add(e);
  }
  published.sort((a, b) {
    final pa = a['isPinned'] == true;
    final pb = b['isPinned'] == true;
    if (pa != pb) return pa ? -1 : 1;
    DateTime? da = DateTime.tryParse(a['publishedAt']?.toString() ?? '');
    da ??= DateTime.tryParse(a['createdAt']?.toString() ?? '');
    DateTime? db = DateTime.tryParse(b['publishedAt']?.toString() ?? '');
    db ??= DateTime.tryParse(b['createdAt']?.toString() ?? '');
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return db.compareTo(da);
  });
  return published;
}
