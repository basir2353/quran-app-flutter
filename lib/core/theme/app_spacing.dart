import 'package:flutter/material.dart';
import 'package:quran_app/core/utils/responsive.dart';

/// Centralised spacing scale used throughout the app.
///
/// Usage:  SizedBox(height: AppSpacing.md)
///         EdgeInsets.all(AppSpacing.lg)
///         AppSpacing.screenHorizontal(context)
class AppSpacing {
  AppSpacing._();

  static const double xxs = 4.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double smd = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 48.0;

  /// Standard horizontal screen padding (phone baseline).
  static const double screenH = 16.0;

  /// Standard vertical section gap
  static const double sectionGap = 24.0;

  /// Edge-to-edge horizontal padding that scales on tablets.
  static double screenHorizontal(BuildContext context) =>
      context.responsive.horizontalPadding;

  /// [EdgeInsets] with symmetric horizontal padding from [screenHorizontal].
  static EdgeInsets screenHorizontalInsets(BuildContext context) =>
      EdgeInsets.symmetric(horizontal: screenHorizontal(context));

  /// Section gap scaled slightly on larger breakpoints.
  static double sectionGapFor(BuildContext context) {
    final r = context.responsive;
    if (r.isExpanded) return 32;
    if (r.isMedium) return 28;
    return sectionGap;
  }
}
