import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/utils/responsive.dart';

/// Centers [child] and caps width for readable single-column layouts on tablets.
///
/// On phones, [child] gets full width minus [horizontalPadding] (from [Responsive]).
class ResponsiveBody extends StatelessWidget {
  const ResponsiveBody({
    super.key,
    required this.child,
    this.maxWidthMode = ResponsiveMaxWidthMode.singleColumn,
    this.padding,
    this.alignTop = true,
  });

  final Widget child;

  /// Which max-width token from [Responsive] to use.
  final ResponsiveMaxWidthMode maxWidthMode;

  /// Outer padding; defaults to symmetric horizontal [AppSpacing.screenHorizontal].
  final EdgeInsets? padding;

  /// If true, content is top-aligned inside the centered column (typical for forms).
  final bool alignTop;

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final maxW = switch (maxWidthMode) {
      ResponsiveMaxWidthMode.singleColumn => r.contentMaxWidthSingle,
      ResponsiveMaxWidthMode.wide => r.contentMaxWidthWide,
    };
    final outer = padding ?? AppSpacing.screenHorizontalInsets(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMax = maxW.clamp(0.0, constraints.maxWidth);
        return Padding(
          padding: outer,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: effectiveMax),
              child: alignTop
                  ? Align(alignment: Alignment.topCenter, child: child)
                  : child,
            ),
          ),
        );
      },
    );
  }
}

enum ResponsiveMaxWidthMode {
  singleColumn,
  wide,
}

/// Centers [child] and caps width using [Responsive] tokens — no extra horizontal padding.
///
/// Use under [SafeArea] when the child already applies its own insets (e.g. auth forms).
class ResponsiveMaxWidth extends StatelessWidget {
  const ResponsiveMaxWidth({
    super.key,
    required this.child,
    this.mode = ResponsiveMaxWidthMode.singleColumn,
  });

  final Widget child;
  final ResponsiveMaxWidthMode mode;

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final maxW = switch (mode) {
      ResponsiveMaxWidthMode.singleColumn => r.contentMaxWidthSingle,
      ResponsiveMaxWidthMode.wide => r.contentMaxWidthWide,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveMax = maxW.clamp(0.0, constraints.maxWidth);
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: effectiveMax),
            child: child,
          ),
        );
      },
    );
  }
}

/// Wraps a scrollable or column with responsive horizontal insets only (no max width).
class ResponsivePadding extends StatelessWidget {
  const ResponsivePadding({
    super.key,
    required this.child,
    this.vertical = 0,
  });

  final Widget child;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    final h = context.responsive.horizontalPadding;
    return Padding(
      padding: EdgeInsets.fromLTRB(h, vertical, h, vertical),
      child: child,
    );
  }
}
