/// API Configuration for the Quran App.
///
/// HTTP base URL for app API calls is [AuthApiConfig.baseUrl] (see [DioClient]).
/// Debug/profile without `API_BASE_URL`: local backend ([AuthApiConfig.defaultDevBaseUrl]).
/// Release without `API_BASE_URL`: hosted API. Override with `--dart-define=API_BASE_URL=...`.
/// Uses quranapi.pages.dev for verse tafsir (Ibn Kathir English).
class ApiConfig {
  ApiConfig._();

  /// QuranAPI for tafsir (free, no rate limit)
  static const String tafsirBaseUrl = 'https://quranapi.pages.dev';

  /// Connection timeout in milliseconds
  static const int connectTimeout = 30000;

  /// Receive timeout in milliseconds
  static const int receiveTimeout = 30000;

  /// API Endpoints — proxied through the backend at /api/quran-content.
  /// The backend handles Quran Foundation OAuth2 credentials.
  static const String chapters = '/api/quran-content/chapters';
  static const String verses = '/api/quran-content/verses';
  static const String audio = '/api/quran-content/recitations';
  static const String translations =
      '/api/quran-content/resources/translations';
  static const String tafsirs = '/api/quran-content/resources/tafsirs';
  static const String search = '/api/quran-content/search';
  static const String juz = '/api/quran-content/juzs';
  static const String resources = '/api/quran-content/resources';
}
