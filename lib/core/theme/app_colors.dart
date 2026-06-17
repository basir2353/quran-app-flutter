import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Modern light Islamic color system ───────────────────────────────────

  // Backgrounds
  static const Color bgBase = Color(0xFFF8FAF7);
  static const Color bgSurface = Color(0xFFFFFFFF);
  static const Color bgSubtle = Color(0xFFE6F4EA);

  // Primary green + soft gold accent. Legacy "gold*" names are retained so
  // existing screens inherit the new app palette without a broad refactor.
  static const Color goldPrimary = Color(0xFF2E7D32);
  static const Color goldDeep = Color(0xFF1B5E20);
  static const Color goldDark = Color(0xFF1F2937);
  static const Color goldMuted = Color(0xFF6B7280);
  static const Color goldFaint = Color(0x0D000000);
  static const Color softGold = Color(0xFFD4A24C);
  static const Color softGoldFaint = Color(0xFFFFF6E5);

  // Accent
  static const Color accentOrange = softGold;

  // Text
  static const Color textPrimary = Color(0xFF1F2937);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF9CA3AF);

  // Utility
  static const Color white = Color(0xFFFFFFFF);

  // ── Semantic ────────────────────────────────────────────────────────────
  static const Color success = goldPrimary;
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF3B82F6);

  // ── Legacy aliases (keeps existing code compiling) ──────────────────────
  static const Color primary = goldPrimary;
  static const Color primaryGlow = goldDeep;
  static const Color primaryLight = bgSubtle;
  static const Color primaryDark = goldDark;

  static const Color backgroundLight = bgBase;
  static const Color surfaceLight = bgSurface;
  static const Color glassLight = Color(0xCCFFFFFF);

  static const Color backgroundDark = Color(0xFF0F172A);
  static const Color backgroundDark2 = Color(0xFF182235);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color glassDark = Color(0x0DFFFFFF);

  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFFC9D2E3);
  static const Color textMutedDark = Color(0xFF7F8EA3);
  static const Color textPrimaryLight = textPrimary;
  static const Color textSecondaryLight = textSecondary;
  static const Color textMutedLight = textHint;

  static const Color dividerLight = goldFaint;
  static const Color dividerDark = Color(0x1FFFFFFF);

  static const Color arabicTextLight = textPrimary;
  static const Color arabicTextDark = Color(0xFFF8FAFC);
  static const Color translationTextLight = textSecondary;
  static const Color translationTextDark = Color(0xFFC9D2E3);

  static const Color bookmarkColor = goldPrimary;
  static const Color favoriteColor = Color(0xFFB91C1C);
  static const Color highlightColor = bgSubtle;
  static const Color playingHighlight = bgSubtle;

  static const Color primaryForLight = primary;
  static const Color primaryForDark = Color(0xFF86EFAC);
  static const Color secondary = Color(0xFF475569);
  static const Color secondaryLight = Color(0xFFCBD5E1);
  static const Color secondaryDark = Color(0xFF64748B);
}

// ── Theme-aware context extension ─────────────────────────────────────────
extension ThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get backgroundColor =>
      isDark ? AppColors.backgroundDark : AppColors.bgBase;
  Color get surfaceColor =>
      isDark ? AppColors.surfaceDark : AppColors.bgSurface;
  Color get textPrimary =>
      isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
  Color get textSecondary =>
      isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
  Color get textMuted => isDark ? AppColors.textMutedDark : AppColors.textHint;
  Color get dividerColor =>
      isDark ? AppColors.dividerDark : AppColors.goldFaint;
  Color get arabicText =>
      isDark ? AppColors.arabicTextDark : AppColors.textPrimary;
  Color get translationText =>
      isDark ? AppColors.translationTextDark : AppColors.textSecondary;
  Color get primaryColor => AppColors.goldPrimary;
  Color get primaryLightColor => AppColors.bgSubtle;

  Color get primaryCardBackground =>
      isDark ? AppColors.surfaceDark : AppColors.goldPrimary;
  Color get primaryCardText => isDark ? AppColors.goldDeep : AppColors.white;

  LinearGradient get backgroundGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.backgroundDark, AppColors.backgroundDark2],
        )
      : const LinearGradient(colors: [AppColors.bgBase, AppColors.bgBase]);

  LinearGradient get primaryGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.goldPrimary, AppColors.goldDeep],
  );

  LinearGradient get cardGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.surfaceDark, AppColors.backgroundDark2],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.bgSurface, AppColors.bgBase],
        );
}
