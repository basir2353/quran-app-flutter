import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';

class CategoryCard extends StatefulWidget {
  const CategoryCard({
    super.key,
    required this.title,
    this.imagePath,
    this.imageUrl,
    this.svgPath,
    this.icon,
    this.onTap,
    this.backgroundColor,
    this.iconColor,
    this.accentIndex = 0,
  });

  final String title;
  final String? imagePath;
  final String? imageUrl;
  final String? svgPath;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? iconColor;
  final int accentIndex;

  @override
  State<CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<CategoryCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color tileFill =
        widget.backgroundColor ??
        (isDark ? Colors.white.withValues(alpha: 0.07) : AppColors.bgSurface);

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: tileFill,
            borderRadius: BorderRadius.circular(AppRadius.large),
            border: Border.all(
              color: isDark ? AppColors.dividerDark : AppColors.goldFaint,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: _isPressed
                      ? (isDark ? 0.14 : 0.04)
                      : (isDark ? 0.22 : 0.055),
                ),
                blurRadius: _isPressed ? 6 : 12,
                offset: Offset(0, _isPressed ? 2 : 4),
                spreadRadius: isDark ? 0 : -0.5,
              ),
              if (!isDark)
                BoxShadow(
                  color: AppColors.goldPrimary.withValues(
                    alpha: _isPressed ? 0.05 : 0.07,
                  ),
                  blurRadius: _isPressed ? 8 : 12,
                  offset: const Offset(0, 3),
                  spreadRadius: -4,
                ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.goldPrimary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: _buildIcon(widget.iconColor ?? AppColors.goldPrimary),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                    letterSpacing: -0.08,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.92)
                        : AppColors.textPrimary.withValues(alpha: 0.92),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon(Color accentColor) {
    final col = widget.iconColor ?? accentColor;

    if (widget.svgPath != null) {
      return Padding(
        padding: const EdgeInsets.all(7),
        child: SvgPicture.asset(
          widget.svgPath!,
          width: 22,
          height: 22,
          colorFilter: ColorFilter.mode(col, BlendMode.srcIn),
        ),
      );
    } else if (widget.imageUrl != null) {
      return Padding(
        padding: const EdgeInsets.all(7),
        child: Image.network(
          widget.imageUrl!,
          width: 22,
          height: 22,
          fit: BoxFit.contain,
          errorBuilder: (ctx, err, st) =>
              Icon(widget.icon ?? Icons.category, size: 22, color: col),
        ),
      );
    } else if (widget.imagePath != null) {
      return Padding(
        padding: const EdgeInsets.all(7),
        child: Image.asset(
          widget.imagePath!,
          width: 22,
          height: 22,
          fit: BoxFit.contain,
        ),
      );
    } else if (widget.icon != null) {
      return Icon(widget.icon, size: 22, color: col);
    }
    return const SizedBox.shrink();
  }
}

// ── Grid ──────────────────────────────────────────────────────────────────

class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    this.crossAxisCount = 4,
    this.spacing = 8,
  });

  final List<CategoryItem> categories;
  final int crossAxisCount;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: spacing,
          mainAxisSpacing: spacing,
          mainAxisExtent: 100,
        ),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          return CategoryCard(
            title: cat.title,
            imagePath: cat.imagePath,
            imageUrl: cat.imageUrl,
            svgPath: cat.svgPath,
            icon: cat.icon,
            onTap: cat.onTap,
            backgroundColor: cat.backgroundColor,
            iconColor: cat.iconColor,
            accentIndex: index,
          );
        },
      ),
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────────

class CategoryItem {
  const CategoryItem({
    required this.title,
    this.imagePath,
    this.imageUrl,
    this.svgPath,
    this.icon,
    this.onTap,
    this.backgroundColor,
    this.iconColor,
  });

  final String title;
  final String? imagePath;
  final String? imageUrl;
  final String? svgPath;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? iconColor;
}
