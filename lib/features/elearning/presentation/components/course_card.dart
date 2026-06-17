import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'lms_type_badge.dart';
import 'certificate_modals.dart';

/// Reusable course card for catalog: title, instructor, thumbnail, lesson count.
/// Tap navigates to course detail.
class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.course,
    this.isCompletedReview = false,
    this.isEnrolledInProgress = false,
  });
  final Map<String, dynamic> course;

  /// Shown when this course is listed after 100% completion (review, not new enroll).
  final bool isCompletedReview;

  /// You have an active enrollment; course still appears in full catalog like the portal.
  final bool isEnrolledInProgress;

  @override
  Widget build(BuildContext context) {
    final title = course['title']?.toString() ?? 'Untitled';
    final description = course['description']?.toString() ?? '';
    final instructor =
        course['instructorName']?.toString() ??
        course['instructor']?.toString() ??
        '';
    final type = course['courseType']?.toString() ?? 'video';
    final lessonCount =
        (course['lessonsCount'] as num?)?.toInt() ??
        (course['lessonCount'] as num?)?.toInt() ??
        0;
    final enrolledCount =
        (course['enrolled'] as num?)?.toInt() ??
        int.tryParse('${course['enrolled'] ?? 0}') ??
        0;
    final status = course['status']?.toString();
    final thumbnail = course['thumbnail']?.toString();
    final hasCert = course['hasCertificate'] == true;
    final courseId = course['id']?.toString() ?? '';

    return GestureDetector(
      onTap: () {
        if (courseId.isEmpty) return;
        context.push('/e-learning/course/$courseId');
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: SizedBox(
                height: 140,
                width: double.infinity,
                child: thumbnail != null && thumbnail.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: thumbnail,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => _thumbnailPlaceholder(type),
                        errorWidget: (_, __, ___) =>
                            _thumbnailPlaceholder(type),
                      )
                    : _thumbnailPlaceholder(type),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isCompletedReview) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF27AE60,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Review',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF27AE60),
                            ),
                          ),
                        ),
                      ] else if (isEnrolledInProgress) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFE67E22,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'In progress',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE67E22),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      LmsTypeBadge(type: type),
                      if (status != null && status.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _CourseStatusPill(status: status),
                      ],
                      const SizedBox(width: 8),
                      Icon(
                        Icons.menu_book_outlined,
                        size: 13,
                        color: context.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          '$lessonCount lesson${lessonCount == 1 ? '' : 's'} · $enrolledCount enrolled',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasCert) ...[
                        GestureDetector(
                          onTap: () =>
                              showCourseCertificateOfferModal(context, course),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.workspace_premium_outlined,
                                  size: 14,
                                  color: Color(0xFFD4AC0D),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Certificate',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: const Color(0xFFD4AC0D),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (instructor.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            Icons.person,
                            size: 12,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            instructor,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbnailPlaceholder(String type) {
    final icon = switch (type) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_rounded,
      'quiz' => Icons.quiz_outlined,
      _ => Icons.play_circle_outline_rounded,
    };
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primaryLight.withValues(alpha: 0.1),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 40,
          color: AppColors.primary.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

class _CourseStatusPill extends StatelessWidget {
  const _CourseStatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final published = s == 'published';
    final draft = s == 'draft';
    final Color bg;
    final Color fg;
    final String label;
    if (published) {
      bg = const Color(0xFF27AE60).withValues(alpha: 0.12);
      fg = const Color(0xFF27AE60);
      label = 'Published';
    } else if (draft) {
      bg = const Color(0xFFE67E22).withValues(alpha: 0.12);
      fg = const Color(0xFFE67E22);
      label = 'Draft';
    } else {
      bg = AppColors.primary.withValues(alpha: 0.1);
      fg = AppColors.primary;
      label = status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Same visual layout as [CourseCard] for **My Courses**: hero thumbnail, title,
/// description, type, lessons, certificate, instructor — plus progress + Continue.
class MyCourseCard extends StatelessWidget {
  const MyCourseCard({super.key, required this.enrollment});
  final Map<String, dynamic> enrollment;

  @override
  Widget build(BuildContext context) {
    final course = enrollment['course'] as Map<String, dynamic>? ?? {};
    final title =
        course['title']?.toString() ??
        enrollment['courseTitle']?.toString() ??
        'Course';
    final description = course['description']?.toString() ?? '';
    final instructor =
        course['instructorName']?.toString() ??
        course['instructor']?.toString() ??
        '';
    final type = course['courseType']?.toString() ?? 'video';
    final totalLessons =
        (enrollment['totalLessons'] as num?)?.toInt() ??
        (course['lessonsCount'] as num?)?.toInt() ??
        0;
    final thumbnail = course['thumbnail']?.toString();
    final hasCert = course['hasCertificate'] == true;
    final enrollmentId = enrollment['id']?.toString() ?? '';
    final courseId =
        (enrollment['courseId'] ?? course['id'])?.toString().trim() ?? '';

    void openCourseDetail() {
      if (courseId.isNotEmpty) {
        context.push('/e-learning/course/$courseId');
        return;
      }
      if (enrollmentId.isNotEmpty) {
        context.push('/e-learning/enrollment/$enrollmentId');
      }
    }

    final courseMap = <String, dynamic>{
      ...course,
      'title': title,
      'description': description,
      'courseType': type,
      'lessonsCount': totalLessons,
      'hasCertificate': hasCert,
      'instructorName': instructor,
      'instructor': instructor,
    };

    return GestureDetector(
      onTap: openCourseDetail,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: SizedBox(
                height: 140,
                width: double.infinity,
                child: thumbnail != null && thumbnail.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: thumbnail,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            _MyCourseThumbPlaceholder(type: type),
                        errorWidget: (_, __, ___) =>
                            _MyCourseThumbPlaceholder(type: type),
                      )
                    : _MyCourseThumbPlaceholder(type: type),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      LmsTypeBadge(type: type),
                      const SizedBox(width: 10),
                      Icon(
                        Icons.menu_book_outlined,
                        size: 13,
                        color: context.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$totalLessons lesson${totalLessons == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textSecondary,
                        ),
                      ),
                      if (hasCert) ...[
                        const Spacer(),
                        GestureDetector(
                          onTap: () => showCourseCertificateOfferModal(
                            context,
                            courseMap,
                          ),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.workspace_premium_outlined,
                                  size: 14,
                                  color: Color(0xFFD4AC0D),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Certificate',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: const Color(0xFFD4AC0D),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (instructor.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            Icons.person,
                            size: 12,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            instructor,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyCourseThumbPlaceholder extends StatelessWidget {
  const _MyCourseThumbPlaceholder({required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final icon = switch (type) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_rounded,
      'quiz' => Icons.quiz_outlined,
      _ => Icons.play_circle_outline_rounded,
    };
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primaryLight.withValues(alpha: 0.1),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 40,
          color: AppColors.primary.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
