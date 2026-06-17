import 'package:dio/dio.dart';
import 'package:quran_app/core/network/api_config.dart';
import 'package:quran_app/core/network/prayer_api_config.dart';

/// Dio-based client for Aladhan Prayer Times API (separate base URL from Quran API).
class AladhanApiService {
  late final Dio _dio;

  AladhanApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: PrayerApiConfig.aladhanBaseUrl,
        connectTimeout: const Duration(milliseconds: ApiConfig.connectTimeout),
        receiveTimeout: const Duration(milliseconds: ApiConfig.receiveTimeout),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
  }

  /// GET /v1/timings with optional date (dd-MM-yyyy). Defaults to today.
  Future<Map<String, dynamic>> getTimings({
    required double latitude,
    required double longitude,
    String? date,
  }) async {
    final query = <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
    };
    if (date != null && date.isNotEmpty) query['date'] = date;

    final response = await _dio.get(
      PrayerApiConfig.timings,
      queryParameters: query,
    );
    return response.data as Map<String, dynamic>;
  }
}
