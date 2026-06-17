import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/services/adhan_notification_service.dart';
import 'package:quran_app/presentation/providers/prayer_times_providers.dart';

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.system) {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(AppConstants.themeKey) ?? 0;
    state = ThemeMode.values[themeIndex];
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.themeKey, mode.index);
  }

  Future<void> toggleTheme() async {
    if (state == ThemeMode.light) {
      await setTheme(ThemeMode.dark);
    } else {
      await setTheme(ThemeMode.light);
    }
  }
}

final fontSizeProvider = StateNotifierProvider<FontSizeNotifier, double>((ref) {
  return FontSizeNotifier();
});

class FontSizeNotifier extends StateNotifier<double> {
  FontSizeNotifier() : super(28.0) {
    _loadFontSize();
  }

  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getDouble(AppConstants.fontSizeKey) ?? 28.0;
  }

  Future<void> setFontSize(double size) async {
    state = size;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(AppConstants.fontSizeKey, size);
  }

  Future<void> increaseFontSize() async {
    if (state < 48) {
      await setFontSize(state + 2);
    }
  }

  Future<void> decreaseFontSize() async {
    if (state > 16) {
      await setFontSize(state - 2);
    }
  }
}

final arabicFontProvider = StateNotifierProvider<ArabicFontNotifier, String>((
  ref,
) {
  return ArabicFontNotifier();
});

class ArabicFontNotifier extends StateNotifier<String> {
  ArabicFontNotifier() : super(AppConstants.defaultArabicFont) {
    _loadFont();
  }

  Future<void> _loadFont() async {
    final prefs = await SharedPreferences.getInstance();
    state =
        prefs.getString(AppConstants.arabicFontKey) ??
        AppConstants.defaultArabicFont;
  }

  Future<void> setFont(String key) async {
    state = key;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.arabicFontKey, key);
  }
}

final translationLanguageProvider =
    StateNotifierProvider<TranslationLanguageNotifier, int>((ref) {
      return TranslationLanguageNotifier();
    });

class TranslationLanguageNotifier extends StateNotifier<int> {
  TranslationLanguageNotifier() : super(AppConstants.defaultTranslationId) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state =
        prefs.getInt(AppConstants.translationLanguageKey) ??
        AppConstants.defaultTranslationId;
  }

  Future<void> setTranslationId(int translationId) async {
    state = translationId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.translationLanguageKey, translationId);
  }
}

final translationEnabledProvider =
    StateNotifierProvider<TranslationEnabledNotifier, bool>((ref) {
      return TranslationEnabledNotifier();
    });

class TranslationEnabledNotifier extends StateNotifier<bool> {
  TranslationEnabledNotifier() : super(true) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(AppConstants.translationEnabledKey) ?? true;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.translationEnabledKey, state);
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.translationEnabledKey, enabled);
  }
}

final onboardingCompletedProvider =
    StateNotifierProvider<OnboardingCompletedNotifier, bool?>((ref) {
      return OnboardingCompletedNotifier();
    });

class OnboardingCompletedNotifier extends StateNotifier<bool?> {
  OnboardingCompletedNotifier() : super(null) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(AppConstants.onboardingCompletedKey) ?? false;
  }

  Future<void> completeOnboarding() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.onboardingCompletedKey, true);
  }
}

final adhanNotificationServiceProvider = Provider<AdhanNotificationService>((
  ref,
) {
  return sl<AdhanNotificationService>();
});

final adhanNotificationsEnabledProvider =
    StateNotifierProvider<AdhanNotificationsNotifier, bool>((ref) {
      return AdhanNotificationsNotifier(ref);
    });

final adhanDebugStatusProvider = FutureProvider.autoDispose<String>((
  ref,
) async {
  final service = ref.read(adhanNotificationServiceProvider);
  return service.getDebugStatus();
});

class AdhanNotificationsNotifier extends StateNotifier<bool> {
  AdhanNotificationsNotifier(this._ref) : super(false) {
    _load();
  }

  final Ref _ref;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(AppConstants.adhanNotificationsEnabledKey) ?? false;
  }

  Future<bool> setEnabled(bool enabled) async {
    final service = _ref.read(adhanNotificationServiceProvider);
    if (enabled) {
      final granted = await service.requestPermission();
      if (!granted) {
        state = false;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(AppConstants.adhanNotificationsEnabledKey, false);
        return false;
      }
      state = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.adhanNotificationsEnabledKey, true);
      _ref.read(prayerTimingsRefreshProvider.notifier).state++;
      return true;
    } else {
      await service.cancelAll();
      state = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.adhanNotificationsEnabledKey, false);
      return true;
    }
  }
}

final lastReadProvider =
    StateNotifierProvider<
      LastReadNotifier,
      ({int surahId, int ayahId, int page})?
    >((ref) {
      return LastReadNotifier();
    });

class LastReadNotifier
    extends StateNotifier<({int surahId, int ayahId, int page})?> {
  LastReadNotifier() : super(null) {
    _loadLastRead();
  }

  Future<void> _loadLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    final surahId = prefs.getInt(AppConstants.lastReadSurahKey);
    final ayahId = prefs.getInt(AppConstants.lastReadAyahKey);
    final page = prefs.getInt(AppConstants.lastReadPageKey);

    if (surahId != null && ayahId != null && page != null) {
      state = (surahId: surahId, ayahId: ayahId, page: page);
    }
  }

  Future<void> setLastRead(int surahId, int ayahId, int page) async {
    state = (surahId: surahId, ayahId: ayahId, page: page);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.lastReadSurahKey, surahId);
    await prefs.setInt(AppConstants.lastReadAyahKey, ayahId);
    await prefs.setInt(AppConstants.lastReadPageKey, page);
  }

  Future<void> clearLastRead() async {
    state = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.lastReadSurahKey);
    await prefs.remove(AppConstants.lastReadAyahKey);
    await prefs.remove(AppConstants.lastReadPageKey);
  }
}
