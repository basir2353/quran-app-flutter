import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';

/// Reusable progress bar with optional label and percentage.
/// progress: 0–100; [completedCount] and [totalCount] optional for "X / Y lessons".
class LmsProgressBar extends StatelessWidget {
  const LmsProgressBar({
    super.key,
    required this.progress,
    this.completedCount,
    this.totalCount,
    this.label,
    this.showPercentage = true,
    this.completedColor,
    this.height = 8,
  });

  final int progress;
  final int? completedCount;
  final int? totalCount;
  final String? label;
  final bool showPercentage;
  final Color? completedColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = completedColor ?? AppColors.primary;
    final value = (progress.clamp(0, 100) / 100).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null || showPercentage || completedCount != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (label != null)
                Text(
                  label!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
              const Spacer(),
              if (completedCount != null && totalCount != null)
                Text(
                  '$completedCount / $totalCount',
                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                ),
              if (completedCount != null &&
                  totalCount != null &&
                  showPercentage)
                const SizedBox(width: 8),
              if (showPercentage)
                Text(
                  '$progress%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value,
            minHeight: height,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
