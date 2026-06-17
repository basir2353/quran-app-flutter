import 'package:quran_app/core/network/aladhan_api_service.dart';
import 'package:quran_app/data/models/prayer_timings_model.dart';

/// Fetches prayer times from Aladhan API by coordinates.
abstract class PrayerTimesRemoteDataSource {
  Future<PrayerTimingsModel> getTimings({
    required double latitude,
    required double longitude,
    String? date,
  });
}

class PrayerTimesRemoteDataSourceImpl implements PrayerTimesRemoteDataSource {
  PrayerTimesRemoteDataSourceImpl({required AladhanApiService apiService})
    : _api = apiService;

  final AladhanApiService _api;

  @override
  Future<PrayerTimingsModel> getTimings({
    required double latitude,
    required double longitude,
    String? date,
  }) async {
    final raw = await _api.getTimings(
      latitude: latitude,
      longitude: longitude,
      date: date,
    );

    final data = raw['data'] as Map<String, dynamic>?;
    if (data == null) throw Exception('Invalid Aladhan response: no data');

    final timings = data['timings'] as Map<String, dynamic>?;
    if (timings == null)
      throw Exception('Invalid Aladhan response: no timings');

    final dateObj = data['date'] as Map<String, dynamic>?;
    final gregorian = dateObj?['gregorian'] as Map<String, dynamic>?;
    final dateStr = gregorian != null
        ? '${gregorian['year']}-${_pad(gregorian['month'])}-${_pad(gregorian['day'])}'
        : DateTime.now().toIso8601String().split('T').first;

    final meta = raw['meta'] as Map<String, dynamic>?;
    final timezone = meta?['timezone'] as String?;

    return PrayerTimingsModel(
      date: dateStr,
      fajr: _time(timings['Fajr']),
      dhuhr: _time(timings['Dhuhr']),
      asr: _time(timings['Asr']),
      maghrib: _time(timings['Maghrib']),
      isha: _time(timings['Isha']),
      sunrise: _timeNullable(timings['Sunrise']),
      sunset: _timeNullable(timings['Sunset']),
      timezone: timezone,
    );
  }

  /// Strips trailing timezone abbreviation if present (e.g. "14:30 (EAT)" → "14:30").
  static String _time(dynamic v) {
    if (v == null) return '00:00';
    final s = v.toString().trim();
    if (s.isEmpty) return '00:00';
    return s.split(' ').first;
  }

  static String? _timeNullable(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return s.split(' ').first;
  }

  static String _pad(dynamic v) {
    final s = v?.toString() ?? '0';
    return s.length >= 2 ? s : '0$s';
  }
}
