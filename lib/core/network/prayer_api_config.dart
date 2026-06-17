/// Configuration for Aladhan Prayer Times API.
/// Base URL and endpoints; no API key required for timings by coordinates.
class PrayerApiConfig {
  PrayerApiConfig._();

  /// Aladhan API base URL
  static const String aladhanBaseUrl = 'https://api.aladhan.com';

  /// Timings for a given date by latitude/longitude.
  /// GET /v1/timings?latitude={lat}&longitude={lng}&date={dd-MM-yyyy}
  static const String timings = '/v1/timings';
}
