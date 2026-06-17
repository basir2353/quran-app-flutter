import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

(String label, Color color, IconData icon) _lmsTypeVisuals(String raw) {
  final t = raw.toLowerCase().trim();
  if (t == 'pdf') {
    return (
      'PDF',
      const Color(0xFFC2410C),
      Icons.picture_as_pdf_outlined,
    );
  }
  if (t == 'audio') {
    return (
      'Audio',
      AppColors.secondaryDark,
      Icons.headphones_rounded,
    );
  }
  if (t == 'quiz') {
    return (
      'Quiz',
      AppColors.softGold,
      Icons.quiz_outlined,
    );
  }
  if (t == 'image' || t == 'images' || t == 'media' || t == 'mixed') {
    return (
      'Video',
      AppColors.softGold,
      Icons.play_circle_outline_rounded,
    );
  }
  if (t.isEmpty || t == 'video') {
    return (
      'Video',
      AppColors.softGold,
      Icons.play_circle_outline_rounded,
    );
  }
  return (
    '${t[0].toUpperCase()}${t.length > 1 ? t.substring(1) : ''}',
    AppColors.softGold,
    Icons.play_circle_outline_rounded,
  );
}

/// Badge for course/lesson type: video, pdf, audio, quiz (champagne / slate — no bright green).
class LmsTypeBadge extends StatelessWidget {
  const LmsTypeBadge({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = _lmsTypeVisuals(type);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
