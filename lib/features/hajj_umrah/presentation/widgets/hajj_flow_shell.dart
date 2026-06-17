import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Shared visuals for Hajj & Umrah sub-screens (matches landing / app palette).
abstract final class HajjFlowUi {
  HajjFlowUi._();

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static BoxDecoration pageBackground(BuildContext context) {
    if (_isDark(context)) {
      return const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.backgroundDark, AppColors.backgroundDark2],
        ),
      );
    }
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.bgBase, AppColors.bgSurface],
      ),
    );
  }

  /// App bar aligned with the top of [pageBackground] (no orange / system tint).
  static PreferredSizeWidget appBar(
    BuildContext context, {
    required String title,
    List<Widget>? actions,
    bool centerTitle = true,
  }) {
    final isDark = _isDark(context);
    final fg = AppColors.goldDark;
    return AppBar(
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          fontSize: 17,
          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
        ),
      ),
      centerTitle: centerTitle,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.bgBase,
      surfaceTintColor: Colors.transparent,
      foregroundColor: fg,
      iconTheme: IconThemeData(color: fg),
      actionsIconTheme: IconThemeData(color: fg),
      actions: actions,
    );
  }
}
