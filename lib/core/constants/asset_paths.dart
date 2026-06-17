class AssetPaths {
  AssetPaths._();

  static const String _jsonBase = 'assets/json';
  static const String _imagesBase = 'assets/images';
  static const String _fontsBase = 'assets/fonts';
  static const String _audioBase = 'assets/audio';

  // JSON files
  static const String surahsJson = '$_jsonBase/surahs.json';
  static const String ayahsJson = '$_jsonBase/ayahs.json';
  static const String juzJson = '$_jsonBase/juz.json';
  static const String translationsJson = '$_jsonBase/translations.json';

  // PNG images
  static const String logo = '$_imagesBase/logo.png';
  static const String splashBg = '$_imagesBase/splash_bg.png';

  /// Full splash artwork (icon, calligraphy, Quran illustration).
  static const String splashScreen = '$_imagesBase/splash_screen.png';
  static const String bismillah = '$_imagesBase/bismillah.png';
  static const String surahFrame = '$_imagesBase/surah_frame.png';
  static const String placeholder = '$_imagesBase/placeholder.png';
  static const String onboardingBg = '$_imagesBase/bg.png';
  static const String onboardingClearBg = '$_imagesBase/bg-clear.png';
  static const String quranImage = '$_imagesBase/quran.png';
  static const String homeBanner = '$_imagesBase/home_banner.png';
  static const String kaaba = '$_imagesBase/kaaba.png';

  // SVG icons for categories
  static const String quranSvg = '$_imagesBase/quran.svg';
  static const String quranArabicSvg = '$_imagesBase/quran_arabic.svg';
  static const String headphonesSvg = '$_imagesBase/headphones.svg';
  static const String duaSvg = '$_imagesBase/dua.svg';
  static const String bookmarkSvg = '$_imagesBase/bookmark.svg';
  static const String juzSvg = '$_imagesBase/juz.svg';
  static const String continueSvg = '$_imagesBase/continue.svg';
  static const String salahSvg = '$_imagesBase/salah.svg';
  static const String tasbeehSvg = '$_imagesBase/tasbeeh.svg';
  static const String allahSvg = '$_imagesBase/allah.svg';

  // Fonts
  static const String amiriRegular = '$_fontsBase/Amiri-Regular.ttf';
  static const String amiriBold = '$_fontsBase/Amiri-Bold.ttf';
  static const String scheherazade = '$_fontsBase/ScheherazadeNew-Regular.ttf';

  static String getAudioPath(String reciter, int surahNumber) {
    return '$_audioBase/$reciter/${surahNumber.toString().padLeft(3, '0')}.mp3';
  }
}
