import 'package:flutter/material.dart';

/// Material 3–style width breakpoints for layout (phones vs tablets).
///
/// - **compact**: &lt; 600dp — typical phone
/// - **medium**: 600–839dp — large phone / small tablet
/// - **expanded**: ≥ 840dp — tablet landscape / large tablet
enum AppBreakpoint {
  compact,
  medium,
  expanded,
}

/// Central responsive sizing and breakpoints for phones and tablets.
class Responsive {
  Responsive(this.context) {
    final mq = MediaQuery.of(context);
    screenWidth = mq.size.width;
    screenHeight = mq.size.height;
    padding = mq.padding;
    devicePixelRatio = mq.devicePixelRatio;
  }

  final BuildContext context;
  late final double screenWidth;
  late final double screenHeight;
  late final EdgeInsets padding;
  late final double devicePixelRatio;

  /// Material 3 width breakpoint (logical pixels).
  AppBreakpoint get breakpoint {
    if (screenWidth >= 840) return AppBreakpoint.expanded;
    if (screenWidth >= 600) return AppBreakpoint.medium;
    return AppBreakpoint.compact;
  }

  bool get isCompact => breakpoint == AppBreakpoint.compact;
  bool get isMedium => breakpoint == AppBreakpoint.medium;
  bool get isExpanded => breakpoint == AppBreakpoint.expanded;

  /// True when width ≥ 600 (tablet / large device).
  bool get isTabletOrWider => screenWidth >= 600;

  /// True when width ≥ 1024 (large tablet / desktop-class).
  bool get isDesktop => screenWidth >= 1024;

  bool get isSmallScreen => screenHeight < 700;
  bool get isMediumScreen => screenHeight >= 700 && screenHeight < 900;
  bool get isLargeScreen => screenHeight >= 900;

  bool get isNarrow => screenWidth < 360;

  /// Legacy alias: tablet = width ≥ 600.
  bool get isTablet => isTabletOrWider;

  double get safeHeight => screenHeight - padding.top - padding.bottom;
  double get safeWidth => screenWidth - padding.left - padding.right;

  double wp(double percentage) => screenWidth * (percentage / 100);

  double hp(double percentage) => screenHeight * (percentage / 100);

  /// Scaled font/spacing from a 375dp design width, clamped for readability.
  double sp(double size) {
    final scaleFactor = screenWidth / 375;
    return size * scaleFactor.clamp(0.85, 1.25);
  }

  /// Horizontal padding for screen edges (scaffold body, lists).
  double get horizontalPadding {
    switch (breakpoint) {
      case AppBreakpoint.compact:
        return 16;
      case AppBreakpoint.medium:
        return 24;
      case AppBreakpoint.expanded:
        return 32;
    }
  }

  /// Max width for single-column forms / readable content on tablets.
  /// On compact devices this matches screen width (no artificial cap).
  double get contentMaxWidthSingle {
    switch (breakpoint) {
      case AppBreakpoint.compact:
        return screenWidth;
      case AppBreakpoint.medium:
        return 640;
      case AppBreakpoint.expanded:
        return 720;
    }
  }

  /// Max width for wider layouts (grids, dashboards).
  double get contentMaxWidthWide {
    switch (breakpoint) {
      case AppBreakpoint.compact:
        return screenWidth;
      case AppBreakpoint.medium:
        return 900;
      case AppBreakpoint.expanded:
        return 1200;
    }
  }

  /// [GridView] / [StaggeredGrid] column count by width.
  int get gridCrossAxisCount {
    if (screenWidth >= 1100) return 4;
    if (screenWidth >= 840) return 3;
    if (screenWidth >= 600) return 3;
    return 2;
  }

  /// Tighter grid for dense tiles (e.g. small category chips).
  int gridCrossAxisCountWithMinTileWidth(double minTileWidth) {
    final cols = (screenWidth / minTileWidth).floor();
    return cols.clamp(2, 6);
  }

  double adaptiveValue({
    required double small,
    required double medium,
    required double large,
  }) {
    if (isSmallScreen) return small;
    if (isMediumScreen) return medium;
    return large;
  }

  double adaptiveWidth({
    required double mobile,
    double? tablet,
    double? desktop,
  }) {
    if (isDesktop) return desktop ?? tablet ?? mobile;
    if (isTabletOrWider) return tablet ?? mobile;
    return mobile;
  }

  EdgeInsets adaptivePadding({
    required EdgeInsets mobile,
    EdgeInsets? tablet,
    EdgeInsets? desktop,
  }) {
    if (isDesktop) return desktop ?? tablet ?? mobile;
    if (isTabletOrWider) return tablet ?? mobile;
    return mobile;
  }

  /// Standard symmetric horizontal screen padding as [EdgeInsets].
  EdgeInsets get screenHorizontalInsets =>
      EdgeInsets.symmetric(horizontal: horizontalPadding);

  /// Max width for modal bottom sheets on large screens.
  double get sheetMaxWidth => breakpoint == AppBreakpoint.compact ? screenWidth : 520;
}

extension ResponsiveExtension on BuildContext {
  Responsive get responsive => Responsive(this);
}
