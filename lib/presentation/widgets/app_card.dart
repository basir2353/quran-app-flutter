import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';

enum _CardVariant { gradient, glass, outlined }

/// Reusable premium card widget with three variants:
///   • [AppCard.gradient] – surface gradient + soft shadow
///   • [AppCard.glass]    – glassmorphism backdrop blur
///   • [AppCard.outlined] – border only, transparent bg
class AppCard extends StatelessWidget {
  const AppCard._internal({
    required _CardVariant cardVariant,
    this.gradient,
    this.padding,
    this.margin,
    this.borderRadius,
    this.onTap,
    this.height,
    this.width,
    required this.child,
  }) : _variantType = cardVariant;

  factory AppCard.gradient({
    required Widget child,
    LinearGradient? gradient,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    double? borderRadius,
    VoidCallback? onTap,
    double? height,
    double? width,
  }) => AppCard._internal(
    cardVariant: _CardVariant.gradient,
    gradient: gradient,
    padding: padding,
    margin: margin,
    borderRadius: borderRadius,
    onTap: onTap,
    height: height,
    width: width,
    child: child,
  );

  factory AppCard.glass({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    double? borderRadius,
    VoidCallback? onTap,
    double? height,
    double? width,
  }) => AppCard._internal(
    cardVariant: _CardVariant.glass,
    padding: padding,
    margin: margin,
    borderRadius: borderRadius,
    onTap: onTap,
    height: height,
    width: width,
    child: child,
  );

  factory AppCard.outlined({
    required Widget child,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    double? borderRadius,
    VoidCallback? onTap,
    double? height,
    double? width,
  }) => AppCard._internal(
    cardVariant: _CardVariant.outlined,
    padding: padding,
    margin: margin,
    borderRadius: borderRadius,
    onTap: onTap,
    height: height,
    width: width,
    child: child,
  );

  final Widget child;
  final _CardVariant _variantType;
  final LinearGradient? gradient;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final VoidCallback? onTap;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? AppRadius.large;
    final br = BorderRadius.circular(radius);
    final innerPadding = padding ?? const EdgeInsets.all(AppSpacing.md);

    Widget content;
    switch (_variantType) {
      case _CardVariant.glass:
        content = _GlassCard(
          isDark: isDark,
          borderRadius: br,
          child: Padding(padding: innerPadding, child: child),
        );
      case _CardVariant.outlined:
        content = _OutlinedCardContainer(
          isDark: isDark,
          borderRadius: br,
          child: Padding(padding: innerPadding, child: child),
        );
      case _CardVariant.gradient:
        content = _GradientCardContainer(
          isDark: isDark,
          borderRadius: br,
          gradient: gradient,
          child: Padding(padding: innerPadding, child: child),
        );
    }

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: br,
          splashColor: AppColors.goldPrimary.withValues(alpha: 0.07),
          highlightColor: AppColors.goldPrimary.withValues(alpha: 0.035),
          child: content,
        ),
      );
    }

    return Container(
      height: height,
      width: width,
      margin: margin,
      child: content,
    );
  }
}

class _GradientCardContainer extends StatelessWidget {
  const _GradientCardContainer({
    required this.child,
    required this.isDark,
    required this.borderRadius,
    this.gradient,
  });

  final Widget child;
  final bool isDark;
  final BorderRadius borderRadius;
  final LinearGradient? gradient;

  @override
  Widget build(BuildContext context) {
    final grad =
        gradient ??
        (isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.surfaceDark, AppColors.backgroundDark2],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.bgSurface, AppColors.bgSurface],
              ));

    return Container(
      decoration: BoxDecoration(
        gradient: grad,
        borderRadius: borderRadius,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppColors.goldFaint,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.25)
                : AppColors.goldDark.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 10),
            spreadRadius: -10,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.child,
    required this.isDark,
    required this.borderRadius,
  });

  final Widget child;
  final bool isDark;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : AppColors.bgSurface.withValues(alpha: 0.92),
            borderRadius: borderRadius,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.goldFaint,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.20)
                    : AppColors.goldDark.withValues(alpha: 0.04),
                blurRadius: 24,
                offset: const Offset(0, 10),
                spreadRadius: -10,
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _OutlinedCardContainer extends StatelessWidget {
  const _OutlinedCardContainer({
    required this.child,
    required this.isDark,
    required this.borderRadius,
  });

  final Widget child;
  final bool isDark;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.surfaceDark.withValues(alpha: 0.5)
            : AppColors.bgSurface,
        borderRadius: borderRadius,
        border: Border.all(
          color: isDark
              ? AppColors.goldPrimary.withValues(alpha: 0.30)
              : AppColors.goldFaint,
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

/// Convenience: gold gradient accent card for hero sections.
class AppAccentCard extends StatelessWidget {
  const AppAccentCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.onTap,
    this.height,
    this.width,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final VoidCallback? onTap;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return AppCard.gradient(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.goldPrimary, AppColors.goldDeep],
      ),
      padding: padding,
      margin: margin,
      borderRadius: borderRadius ?? AppRadius.large,
      onTap: onTap,
      height: height,
      width: width,
      child: child,
    );
  }
}
