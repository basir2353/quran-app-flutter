import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/domain/entities/surah.dart';

class SurahListTile extends StatefulWidget {
  final Surah surah;
  final VoidCallback? onTap;

  const SurahListTile({super.key, required this.surah, this.onTap});

  @override
  State<SurahListTile> createState() => _SurahListTileState();
}

class _SurahListTileState extends State<SurahListTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: _pressed
              ? (isDark
                    ? AppColors.goldPrimary.withValues(alpha: 0.08)
                    : AppColors.goldPrimary.withValues(alpha: 0.06))
              : (isDark ? AppColors.surfaceDark : AppColors.bgSurface),
          borderRadius: BorderRadius.circular(AppRadius.large),
          border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.goldFaint,
            width: 1,
          ),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.045),
                blurRadius: 20,
                offset: const Offset(0, 9),
                spreadRadius: -10,
              ),
          ],
        ),
        child: Row(
          children: [
            // Circular index badge
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.goldPrimary.withValues(alpha: 0.12)
                    : AppColors.bgSubtle,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Text(
                  '${widget.surah.id}',
                  style: TextStyle(
                    color: AppColors.goldPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Center: title + subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.surah.nameEnglish,
                    style: AppTextStyles.surahEnglishName(
                      fontSize: 16,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${widget.surah.revelationType} • ${widget.surah.ayahCount} Ayahs',
                    style: AppTextStyles.surahInfo(
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // Right: Arabic name
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  widget.surah.nameArabic,
                  style: AppTextStyles.surahName(
                    fontSize: 22,
                    color: AppColors.goldPrimary,
                  ),
                ),
                if (widget.surah.nameEnglishTranslation != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      widget.surah.nameEnglishTranslation!,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
