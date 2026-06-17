import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  // ── Arabic Font Families ──────────────────────────────────────────────
  static const String arabicFontFamilyKFGQPC = 'KFGQPC';
  static const String arabicFontFamily = 'Amiri';
  static const String arabicFontFamilyAlt = 'ScheherazadeNew';

  /// Resolves stored font key → font family name. Default: KFGQPC Uthmanic.
  static String resolveArabicFontFamily(String key) {
    switch (key) {
      case 'kfgqpc':
        return arabicFontFamilyKFGQPC;
      case 'amiri':
        return arabicFontFamily;
      default:
        return arabicFontFamilyKFGQPC;
    }
  }

  // ── Arabic / Quran Text ───────────────────────────────────────────────
  static TextStyle arabicAyah({
    double fontSize = 28,
    Color? color,
    double height = 2.0,
  }) {
    return TextStyle(
      fontFamily: arabicFontFamily,
      fontSize: fontSize,
      color: color ?? AppColors.textPrimary,
      height: height,
      letterSpacing: 0,
      wordSpacing: 4,
    );
  }

  static TextStyle surahName({double fontSize = 24, Color? color}) {
    return TextStyle(
      fontFamily: arabicFontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.bold,
      color: color ?? AppColors.goldMuted,
    );
  }

  static TextStyle bismillah({double fontSize = 32, Color? color}) {
    return TextStyle(
      fontFamily: arabicFontFamily,
      fontSize: fontSize,
      color: color ?? AppColors.textPrimary,
    );
  }

  static TextStyle translation({
    double fontSize = 16,
    Color? color,
    double height = 1.6,
  }) {
    return TextStyle(
      fontSize: fontSize,
      color: color ?? AppColors.textSecondary,
      height: height,
    );
  }

  static TextStyle ayahNumber({double fontSize = 14, Color? color}) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.bold,
      color: color ?? AppColors.goldDark,
    );
  }

  static TextStyle surahEnglishName({double fontSize = 18, Color? color}) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      color: color ?? AppColors.textPrimary,
    );
  }

  static TextStyle surahInfo({double fontSize = 12, Color? color}) {
    return TextStyle(
      fontSize: fontSize,
      color: color ?? AppColors.textSecondary,
    );
  }

  // ── UI Typography Hierarchy ───────────────────────────────────────────

  /// Screen / section title — premium bold, dark text.
  static TextStyle title({Color? color}) => TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w900,
    color: color ?? AppColors.textPrimary,
    letterSpacing: -0.6,
  );

  /// Section header — 18 SemiBold
  static TextStyle heading({Color? color}) => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w900,
    color: color ?? AppColors.textPrimary,
    letterSpacing: -0.35,
  );

  /// Card / list subtitle — 15 Medium, gold-muted
  static TextStyle subtitle({Color? color}) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: color ?? AppColors.textSecondary,
  );

  /// Body text — 14 Regular, text-primary
  static TextStyle body({Color? color}) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: color ?? AppColors.textPrimary,
    height: 1.5,
  );

  /// Small caption / meta — 12 Regular, text-secondary
  static TextStyle caption({Color? color}) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: color ?? AppColors.textSecondary,
    height: 1.4,
  );

  /// Overline / label — 11 SemiBold, letter-spaced
  static TextStyle overline({Color? color}) => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    color: color ?? AppColors.textHint,
    letterSpacing: 1.2,
  );

  /// Button label — 15 SemiBold
  static TextStyle button({Color? color}) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    color: color ?? AppColors.white,
    letterSpacing: 0.3,
  );
}
