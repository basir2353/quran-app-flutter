class AppConstants {
  AppConstants._();

  static const String appName = 'Quran App';
  static const String appVersion = '1.0.0';

  static const String databaseName = 'quran_app.db';
  static const int databaseVersion = 3;

  static const int totalSurahs = 114;
  static const int totalJuz = 30;
  static const int totalPages = 604;
  static const int totalAyahs = 6236;

  static const int defaultPageSize = 20;
  static const int ayahPageSize = 50;

  static const Duration cacheDuration = Duration(days: 7);

  static const Duration shortAnimationDuration = Duration(milliseconds: 200);
  static const Duration mediumAnimationDuration = Duration(milliseconds: 350);
  static const Duration longAnimationDuration = Duration(milliseconds: 500);

  static const String lastReadSurahKey = 'last_read_surah';
  static const String lastReadAyahKey = 'last_read_ayah';
  static const String lastReadPageKey = 'last_read_page';
  static const String themeKey = 'theme_mode';
  static const String fontSizeKey = 'font_size';
  static const String arabicFontKey = 'arabic_font';
  static const String defaultArabicFont = 'kfgqpc';
  static const String translationEnabledKey = 'translation_enabled';
  static const String translationLanguageKey = 'translation_language';
  static const int defaultTranslationId = 20; // Saheeh International English
  static const int defaultTafsirId =
      169; // Ibn Kathir (English) - fallback when no tafsir for language
  static const Map<int, String> translationIdToLanguageCode = {
    20: 'en', // English
    87: 'am', // Amharic
    46: 'so', // Somali
    111: 'om', // Oromo
  };
  static const String selectedReciterKey = 'selected_reciter';
  static const String playbackSpeedKey = 'playback_speed';
  static const String onboardingCompletedKey = 'onboarding_completed';
  static const String adhanNotificationsEnabledKey =
      'adhan_notifications_enabled';
}
