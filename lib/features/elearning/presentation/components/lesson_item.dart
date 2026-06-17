import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Reusable lesson row: index, title, type, duration, completed/next state.
/// Used in Learning (enrollment) screen and Course Detail.
class LessonItem extends StatelessWidget {
  const LessonItem({
    super.key,
    required this.index,
    required this.lesson,
    required this.isCompleted,
    required this.isNext,
    this.isLocked = false,
    required this.onTap,
  });

  final int index;
  final Map<String, dynamic> lesson;
  final bool isCompleted;
  final bool isNext;
  final bool isLocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = lesson['title']?.toString() ?? 'Lesson ${index + 1}';
    final type = lesson['type']?.toString() ?? 'video';
    final duration = lesson['duration']?.toString();
    final isFinalAssessment = lesson['isFinalAssessment'] == true;

    final (typeColor, typeIcon) = switch (type) {
      'pdf' => (const Color(0xFFE74C3C), Icons.picture_as_pdf_outlined),
      'audio' => (const Color(0xFF9B59B6), Icons.headphones_rounded),
      'image' => (const Color(0xFF16A085), Icons.image_outlined),
      'quiz' => (const Color(0xFF27AE60), Icons.quiz_outlined),
      'text' => (const Color(0xFF6B4D3A), Icons.article_outlined),
      'quran_verses' ||
      'quran_content' => (const Color(0xFF1B5E20), Icons.menu_book_rounded),
      'quran_audio' => (const Color(0xFF4A148C), Icons.headphones_rounded),
      'memorization' => (const Color(0xFFE65100), Icons.psychology_rounded),
      _ => (const Color(0xFF2980B9), Icons.play_circle_outline_rounded),
    };

    return GestureDetector(
      onTap: isLocked ? null : onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isCompleted
              ? const Color(0xFF27AE60).withValues(alpha: 0.06)
              : isNext
              ? AppColors.primary.withValues(alpha: 0.06)
              : context.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCompleted
                ? const Color(0xFF27AE60).withValues(alpha: 0.25)
                : isNext
                ? AppColors.primary.withValues(alpha: 0.3)
                : AppColors.primary.withValues(alpha: 0.08),
            width: isNext ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isCompleted
                    ? const Color(0xFF27AE60).withValues(alpha: 0.12)
                    : isNext
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : typeColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Color(0xFF27AE60),
                      )
                    : Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isNext ? AppColors.primary : typeColor,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(typeIcon, size: 11, color: typeColor),
                      const SizedBox(width: 4),
                      Text(
                        () {
                          final label =
                              const {
                                'quran_verses': 'Quran Verses',
                                'quran_audio': 'Audio Recitation',
                                'quran_content': 'Quran Content',
                                'memorization': 'Memorization',
                              }[type] ??
                              '${type[0].toUpperCase()}${type.substring(1)}';
                          return duration != null && duration.isNotEmpty
                              ? '$label $duration'
                              : label;
                        }(),
                        style: TextStyle(
                          fontSize: 10,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (isFinalAssessment) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(
                            0xFFF59E0B,
                          ).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Final test · Certificate',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isNext)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Next',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              )
            else if (isLocked)
              Icon(Icons.lock_outline, size: 16, color: context.textSecondary)
            else
              Icon(
                isCompleted
                    ? Icons.check_circle_rounded
                    : Icons.play_arrow_rounded,
                size: 18,
                color: isCompleted
                    ? const Color(0xFF27AE60)
                    : AppColors.primary.withValues(alpha: 0.5),
              ),
          ],
        ),
      ),
    );
  }
}
