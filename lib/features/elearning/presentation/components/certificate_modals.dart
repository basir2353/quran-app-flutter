import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';

/// Centered modal: course offers a certificate (catalog card tap).
void showCourseCertificateOfferModal(
  BuildContext context,
  Map<String, dynamic> course,
) {
  final title = course['title']?.toString() ?? 'Course';
  final description = course['description']?.toString() ?? '';
  final instructor =
      course['instructorName']?.toString() ??
      course['instructor']?.toString() ??
      '';

  showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: ctx.surfaceColor,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFD4AC0D).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                size: 36,
                color: Color(0xFFD4AC0D),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Certificate',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: ctx.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: ctx.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Complete this course (100%) to earn your certificate. You can view and download it from the Certificates tab.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: ctx.textSecondary,
                height: 1.4,
              ),
            ),
            if (instructor.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    size: 16,
                    color: ctx.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      instructor,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ctx.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String _formatCertDate(String raw) {
  try {
    final dt = DateTime.parse(raw).toLocal();
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[dt.month - 1]} ${dt.day}, ${dt.year}';
  } catch (_) {
    return raw;
  }
}

String _formatCourseType(String type) {
  switch (type.toLowerCase()) {
    case 'video':
      return 'Video';
    case 'pdf':
      return 'PDF';
    case 'audio':
      return 'Audio';
    case 'quiz':
      return 'Quiz';
    default:
      return type;
  }
}

/// Centered modal: earned certificate details (Certificates tab).
/// Optional [courseDescription], [instructorName], [courseType], [completedLessons],
/// [totalLessons], [studentEmail] show course and completion details.
void showEarnedCertificateDetailModal(
  BuildContext context, {
  required String courseTitle,
  required String studentName,
  required String issuedAt,
  required String certificateId,
  required VoidCallback onShare,
  required VoidCallback onDownload,
  bool downloadEnabled = true,
  String? courseDescription,
  String? instructorName,
  String? courseType,
  int? completedLessons,
  int? totalLessons,
  String? studentEmail,
}) {
  final hasCourseDetails =
      (courseDescription?.isNotEmpty ?? false) ||
      (instructorName?.isNotEmpty ?? false) ||
      (courseType?.isNotEmpty ?? false);
  final hasCompletionInfo =
      completedLessons != null && totalLessons != null && totalLessons > 0;

  showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: ctx.surfaceColor,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AC0D).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        size: 36,
                        color: Color(0xFFD4AC0D),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF27AE60),
                      size: 28,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Certificate of completion',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ctx.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      courseTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ctx.textPrimary,
                      ),
                    ),
                    if (studentName.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        studentName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: ctx.textSecondary,
                        ),
                      ),
                    ],
                    if (studentEmail != null && studentEmail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        studentEmail,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: ctx.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 14,
                          color: ctx.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Issued ${_formatCertDate(issuedAt)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: ctx.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (hasCourseDetails || hasCompletionInfo) ...[
                const SizedBox(height: 16),
                Text(
                  'Course & what you achieved',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ctx.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (courseDescription != null &&
                          courseDescription.isNotEmpty) ...[
                        Text(
                          courseDescription,
                          style: TextStyle(
                            fontSize: 12,
                            color: ctx.textPrimary,
                            height: 1.4,
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (instructorName != null ||
                            courseType != null ||
                            hasCompletionInfo)
                          const SizedBox(height: 10),
                      ],
                      if (instructorName != null &&
                          instructorName.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              size: 14,
                              color: ctx.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              instructorName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ctx.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (courseType != null && courseType.isNotEmpty)
                          const SizedBox(height: 4),
                      ],
                      if (courseType != null && courseType.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.category_outlined,
                              size: 14,
                              color: ctx.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _formatCourseType(courseType),
                              style: TextStyle(
                                fontSize: 12,
                                color: ctx.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        if (hasCompletionInfo) const SizedBox(height: 4),
                      ],
                      if (hasCompletionInfo) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 14,
                              color: const Color(0xFF27AE60),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Completed $completedLessons of $totalLessons lessons (100%)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ctx.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Certificate ID',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ctx.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      certificateId.isEmpty ? '—' : certificateId,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: ctx.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: certificateId.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: certificateId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Certificate ID copied'),
                            ),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy ID'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        onShare();
                      },
                      icon: const Icon(Icons.share_rounded, size: 20),
                      label: const Text('Share'),
                    ),
                  ),
                  if (downloadEnabled) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onDownload,
                        icon: const Icon(Icons.download_rounded, size: 20),
                        label: const Text('Download'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
