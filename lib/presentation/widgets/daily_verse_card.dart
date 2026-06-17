import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/presentation/providers/bookmark_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

class DailyVerseCard extends ConsumerWidget {
  const DailyVerseCard({
    super.key,
    required this.arabicText,
    required this.translation,
    required this.surahName,
    required this.surahId,
    required this.ayahId,
    required this.verseNumber,
    required this.juzNumber,
  });

  final String arabicText;
  final String translation;
  final String surahName;
  final int surahId;
  final int ayahId;
  final int verseNumber;
  final int juzNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bookmarksAsync = ref.watch(bookmarkNotifierProvider);
    final isBookmarked =
        bookmarksAsync.whenOrNull(
          data: (bookmarks) =>
              bookmarks.any((b) => b.surahId == surahId && b.ayahId == ayahId),
        ) ??
        false;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.surfaceDark,
                    AppColors.backgroundDark2,
                  ],
                )
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFFAEF), Color(0xFFFFF6E5)],
                ),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: isDark
              ? Border.all(color: AppColors.dividerDark)
              : null,
          boxShadow: [
            BoxShadow(
              color: AppColors.softGold.withValues(alpha: isDark ? 0.06 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 10),
              spreadRadius: -10,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Subtle Islamic geometric pattern overlay
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                child: CustomPaint(painter: _IslamicPatternPainter()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Header row
                  Row(
                    children: [
                      _BookmarkButton(
                        isBookmarked: isBookmarked,
                        onTap: () => ref
                            .read(bookmarkNotifierProvider.notifier)
                            .toggleBookmark(surahId, ayahId),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softGold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '$surahName • $verseNumber',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Arabic text
                  Text(
                    arabicText,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTextStyles.arabicAyah(
                          fontSize: 24,
                          color: context.textPrimary,
                          height: 1.8,
                        ).copyWith(
                          fontFamily: AppTextStyles.resolveArabicFontFamily(
                            ref.watch(arabicFontProvider),
                          ),
                        ),
                  ),
                  const SizedBox(height: AppSpacing.smd),
                  // Divider
                  Container(
                    height: 1,
                    color: AppColors.softGold.withValues(alpha: 0.22),
                  ),
                  const SizedBox(height: AppSpacing.smd),
                  // Translation
                  Text(
                    translation,
                    textAlign: TextAlign.left,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Juz info
                  Text(
                    'Juz $juzNumber',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.softGold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({required this.isBookmarked, required this.onTap});

  final bool isBookmarked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isBookmarked
              ? AppColors.goldPrimary.withValues(alpha: 0.12)
              : (isDark ? AppColors.surfaceDark : AppColors.bgSurface),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isBookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 18,
          color: isBookmarked
              ? AppColors.goldPrimary
              : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
        ),
      ),
    );
  }
}

/// Subtle Islamic geometric pattern painted as decoration.
class _IslamicPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.softGold.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    const spacing = 32.0;
    for (double x = 0; x < size.width + spacing; x += spacing) {
      for (double y = 0; y < size.height + spacing; y += spacing) {
        canvas.drawCircle(Offset(x, y), 8, paint);
        final diamond = Path()
          ..moveTo(x, y - 12)
          ..lineTo(x + 12, y)
          ..lineTo(x, y + 12)
          ..lineTo(x - 12, y)
          ..close();
        canvas.drawPath(diamond, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Carousel ──────────────────────────────────────────────────────────────

class DailyVerseCarousel extends StatefulWidget {
  const DailyVerseCarousel({super.key, required this.verses});

  final List<DailyVerseData> verses;

  @override
  State<DailyVerseCarousel> createState() => _DailyVerseCarouselState();
}

class _DailyVerseCarouselState extends State<DailyVerseCarousel> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.verses.isEmpty) return const SizedBox.shrink();

    final currentVerse = widget.verses[_currentIndex];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity;
            if (v == null) return;
            if (v < 0 && _currentIndex < widget.verses.length - 1) {
              setState(() => _currentIndex++);
            } else if (v > 0 && _currentIndex > 0) {
              setState(() => _currentIndex--);
            }
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: DailyVerseCard(
              key: ValueKey(_currentIndex),
              arabicText: currentVerse.arabicText,
              translation: currentVerse.translation,
              surahName: currentVerse.surahName,
              surahId: currentVerse.surahId,
              ayahId: currentVerse.ayahId,
              verseNumber: currentVerse.verseNumber,
              juzNumber: currentVerse.juzNumber,
            ),
          ),
        ),
        if (widget.verses.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.verses.length, (i) {
              final isActive = i == _currentIndex;
              return GestureDetector(
                onTap: () => setState(() => _currentIndex = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: isActive ? 24 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.goldPrimary
                        : AppColors.goldFaint,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────────

class DailyVerseData {
  const DailyVerseData({
    required this.arabicText,
    required this.translation,
    required this.surahName,
    required this.surahId,
    required this.ayahId,
    required this.verseNumber,
    required this.juzNumber,
  });

  final String arabicText;
  final String translation;
  final String surahName;
  final int surahId;
  final int ayahId;
  final int verseNumber;
  final int juzNumber;
}
