import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/elearning/lms_currency.dart';
import 'package:quran_app/features/elearning/lms_roles.dart';
import '../components/lms_promo_video_section.dart';
import '../components/lesson_item.dart';
import '../components/lms_course_assessments_section.dart';
import '../components/lms_course_exam_tile.dart';
import '../components/lms_course_exams_section.dart';
import '../components/lms_course_parts_accordion.dart';
import '../components/lms_quiz_assessment_tile.dart';
import '../components/lms_type_badge.dart';
import '../providers/lms_providers.dart';

class _CourseDetailBody extends ConsumerStatefulWidget {
  const _CourseDetailBody({required this.course, required this.courseId});
  final Map<String, dynamic> course;
  final String courseId;

  @override
  ConsumerState<_CourseDetailBody> createState() => _CourseDetailBodyState();
}

class _CourseDetailBodyState extends ConsumerState<_CourseDetailBody> {
  bool _publishBusy = false;

  Future<void> _togglePublish(String courseId, bool isPublished) async {
    setState(() => _publishBusy = true);
    try {
      final svc = ref.read(lmsServiceProvider);
      if (isPublished) {
        await svc.unpublishCourse(courseId);
      } else {
        await svc.publishCourse(courseId);
      }
      ref.invalidate(courseDetailProvider(courseId));
      ref.invalidate(courseCatalogProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPublished
                ? 'Course unpublished — hidden from learners.'
                : 'Course published — visible to learners now!',
          ),
          backgroundColor: isPublished
              ? AppColors.softGold
              : const Color(0xFF27AE60),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
        ),
      );
    } finally {
      if (mounted) setState(() => _publishBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final title = course['title']?.toString() ?? 'Untitled';
    final description = course['description']?.toString() ?? '';
    final instructorName = course['instructorName']?.toString() ?? '';
    final instructorEmail = course['instructorEmail']?.toString() ?? '';
    final type = course['courseType']?.toString() ?? 'video';
    final hasCert = course['hasCertificate'] == true;
    final thumbnail = course['thumbnail']?.toString();
    final previewVideoUrl = course['previewVideoUrl']?.toString().trim();
    final status = course['status']?.toString() ?? 'published';
    final isPublished = status == 'published';
    final enrolledCount = (course['enrolled'] as num?)?.toInt();
    final lessonsRaw =
        (course['lessons'] as List?)
            ?.map((l) => l as Map<String, dynamic>)
            .toList() ??
        [];
    final lessons = List<Map<String, dynamic>>.from(lessonsRaw)
      ..sort(
        (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
          (b['order'] as num?)?.toInt() ?? 0,
        ),
      );

    final modulesRaw =
        (course['modules'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];
    final partLayout = buildLmsPartLayout(
      modulesRaw: modulesRaw,
      lessons: lessons,
      separateAssessmentsFromParts: true,
    );
    final quizLessons = lmsQuizLessonsInOrder(lessons);
    final lessonGlobalIndices = lmsGlobalLessonIndices(lessons);

    final lessonsLocked = course['lessonsLocked'] == true;
    final lessonCountMeta =
        (course['lessonsCount'] as num?)?.toInt() ?? lessons.length;

    final fromCourse = course['myEnrollmentId']?.toString();
    final myEnrollmentId = (fromCourse != null && fromCourse.isNotEmpty)
        ? fromCourse
        : ref
              .watch(myEnrollmentsProvider)
              .maybeWhen(
                data: (list) {
                  for (final e in list) {
                    if (e['courseId']?.toString() == widget.courseId) {
                      return e['id']?.toString();
                    }
                  }
                  return null;
                },
                orElse: () => null,
              );
    final canOpenLessonsFromCatalog =
        myEnrollmentId != null && myEnrollmentId.isNotEmpty && !lessonsLocked;

    final enrollmentRowForProgress = ref
        .watch(myEnrollmentsProvider)
        .maybeWhen(
          data: (list) {
            for (final e in list) {
              if (e['courseId']?.toString() == widget.courseId) {
                return Map<String, dynamic>.from(e as Map);
              }
            }
            return null;
          },
          orElse: () => null,
        );

    final enrolledForProgress =
        myEnrollmentId != null && myEnrollmentId.isNotEmpty;

    final progressDisplay = enrolledForProgress
        ? ((enrollmentRowForProgress?['progress'] as num?)?.toInt() ?? 0).clamp(
            0,
            100,
          )
        : 0;
    final progressFraction = progressDisplay / 100.0;

    final completedLessonsCount =
        (enrollmentRowForProgress?['completedLessons'] as num?)?.toInt();
    final totalLessonsOnEnrollment =
        (enrollmentRowForProgress?['totalLessons'] as num?)?.toInt();

    final completedLessonIds = <String>{};
    final rawCompleted = enrollmentRowForProgress?['completedLessonIds'];
    if (rawCompleted is List) {
      for (final x in rawCompleted) {
        final s = x?.toString().trim() ?? '';
        if (s.isNotEmpty) completedLessonIds.add(s);
      }
    }

    final nextLesson = lessons.firstWhereOrNull((l) {
      final id = l['id']?.toString().trim() ?? '';
      return id.isNotEmpty && !completedLessonIds.contains(id);
    });

    final courseExamsRaw = course['courseExams'] as List?;
    final courseExams = <Map<String, dynamic>>[];
    if (courseExamsRaw != null) {
      for (final e in courseExamsRaw) {
        if (e is Map) courseExams.add(Map<String, dynamic>.from(e));
      }
      courseExams.sort(
        (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
          (b['order'] as num?)?.toInt() ?? 0,
        ),
      );
    }

    final userAsync = ref.watch(authUserProvider);
    final isAdmin = userAsync.maybeWhen(
      data: isLmsStaffUser,
      orElse: () => false,
    );

    return CustomScrollView(
      slivers: [
        // ── Header / Hero ──
        SliverAppBar(
          expandedHeight: 220,
          pinned: true,
          backgroundColor: context.backgroundColor,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back,
                color: Colors.white,
                size: 20,
              ),
            ),
            onPressed: () => context.pop(),
          ),
          flexibleSpace: FlexibleSpaceBar(
            background: _buildHeroImage(thumbnail, type),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Back to courses (portal-style) ──
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: InkWell(
                    onTap: () => context.pop(),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Back to courses',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Course info card (portal-style) ──
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.1),
                    ),
                  ),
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
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusChip(status: status),
                          const SizedBox(width: 8),
                          LmsTypeBadge(type: type),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: instructorName.isEmpty
                            ? 'Unknown'
                            : instructorName,
                        sublabel: instructorEmail.isEmpty
                            ? null
                            : instructorEmail,
                        onTap:
                            looksLikeLmsInstructorRecordId(
                              course['instructorId']?.toString(),
                            )
                            ? () {
                                final id = course['instructorId']!
                                    .toString()
                                    .trim();
                                context.push('/e-learning/instructor/$id');
                              }
                            : null,
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          description,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.textSecondary,
                            height: 1.45,
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (previewVideoUrl != null &&
                          previewVideoUrl.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Icon(
                              Icons.play_circle_outline_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Course preview',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: context.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LmsPromoVideoSection(url: previewVideoUrl),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _MetaChip(
                            icon: Icons.menu_book_outlined,
                            label:
                                '$lessonCountMeta lesson${lessonCountMeta == 1 ? '' : 's'}',
                          ),
                          if (enrolledCount != null)
                            _MetaChip(
                              icon: Icons.people_outline_rounded,
                              label: '$enrolledCount enrolled',
                            ),
                          _MetaChip(
                            icon: Icons.workspace_premium_outlined,
                            label: hasCert
                                ? 'Certificate on completion: Yes'
                                : 'Certificate: No',
                            color: hasCert ? const Color(0xFFD4AC0D) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Admin publish banner ──
                if (isAdmin) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isPublished
                          ? const Color(0xFF27AE60).withValues(alpha: 0.08)
                          : AppColors.softGold.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isPublished
                            ? const Color(0xFF27AE60).withValues(alpha: 0.35)
                            : AppColors.softGold.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isPublished
                              ? Icons.public_rounded
                              : Icons.edit_note_rounded,
                          size: 22,
                          color: isPublished
                              ? const Color(0xFF27AE60)
                              : AppColors.softGold,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isPublished
                                    ? 'Published — visible to learners'
                                    : 'Draft — hidden from learners',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isPublished
                                      ? const Color(0xFF27AE60)
                                      : AppColors.softGold,
                                ),
                              ),
                              Text(
                                isPublished
                                    ? 'Tap Unpublish to hide from mobile catalog.'
                                    : 'Tap Publish to make it live on the app.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _publishBusy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : FilledButton(
                                onPressed: () => _togglePublish(
                                  widget.courseId,
                                  isPublished,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: isPublished
                                      ? AppColors.softGold
                                      : const Color(0xFF27AE60),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: Text(
                                  isPublished ? 'Unpublish' : 'Publish',
                                ),
                              ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Progress (browse view: 0% — enroll to start) ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your progress',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      '$progressDisplay%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progressFraction,
                    minHeight: 8,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  !enrolledForProgress
                      ? (lessonsLocked && lessonCountMeta > 0
                            ? 'Enroll below to unlock all $lessonCountMeta lessons (videos, PDFs, audio, quizzes) and track progress.'
                            : 'Enroll below to unlock lessons and track your progress.')
                      : progressDisplay >= 100
                      ? 'Course complete. Check My Courses for your certificate if this course offers one.'
                      : (completedLessonsCount != null &&
                            totalLessonsOnEnrollment != null &&
                            totalLessonsOnEnrollment > 0)
                      ? '$completedLessonsCount of $totalLessonsOnEnrollment lessons completed — open a lesson below to continue.'
                      : 'You are enrolled. Complete lessons below to increase your progress.',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),

                // ── Lessons: hidden until enrolled (API strips content for Members) ──
                if (lessonsLocked && lessonCountMeta > 0) ...[
                  Text(
                    'Lessons',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Lesson titles and materials are available after you enroll and complete payment (if required).',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (lessons.isNotEmpty) ...[
                  Text(
                    partLayout.useAccordion ? 'Parts' : 'Lessons',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LmsCoursePartsAccordion(
                    layout: partLayout,
                    globalIndexByLessonId: lessonGlobalIndices,
                    buildLessonTile: (context, lesson, globalIdx) {
                      final lessonId = lesson['id']?.toString().trim() ?? '';
                      final isDone =
                          lessonId.isNotEmpty &&
                          completedLessonIds.contains(lessonId);
                      final isNext =
                          nextLesson?['id']?.toString().trim() == lessonId;
                      return LessonItem(
                        index: globalIdx,
                        lesson: lesson,
                        isCompleted: isDone,
                        isNext: isNext,
                        isLocked: !canOpenLessonsFromCatalog,
                        onTap: canOpenLessonsFromCatalog && lessonId.isNotEmpty
                            ? () => context.push(
                                '/e-learning/enrollment/$myEnrollmentId/lesson/$lessonId',
                              )
                            : null,
                      );
                    },
                  ),
                  if (quizLessons.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    LmsCourseAssessmentsSection(
                      courseUsesModuleParts: partLayout.useAccordion,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final lesson in quizLessons)
                            LmsQuizAssessmentTile(
                              index: globalIndexFor(
                                lesson,
                                lessonGlobalIndices,
                              ),
                              lesson: lesson,
                              isCompleted: completedLessonIds.contains(
                                lesson['id']?.toString().trim() ?? '',
                              ),
                              isNext:
                                  nextLesson?['id']?.toString().trim() ==
                                  lesson['id']?.toString().trim(),
                              isLocked: !canOpenLessonsFromCatalog,
                              partTitle: lmsPartTitleForLesson(
                                lesson,
                                modulesRaw,
                              ),
                              onTap:
                                  canOpenLessonsFromCatalog &&
                                      (lesson['id']?.toString().trim() ?? '')
                                          .isNotEmpty
                                  ? () => context.push(
                                      '/e-learning/enrollment/$myEnrollmentId/lesson/${lesson['id']}',
                                    )
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (courseExams.isNotEmpty &&
                      myEnrollmentId != null &&
                      myEnrollmentId.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    LmsCourseExamsSection(
                      courseUsesModuleParts: partLayout.useAccordion,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final ex in courseExams)
                            LmsCourseExamTile(
                              exam: ex,
                              enrollmentId: myEnrollmentId,
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (lessons.any(
                  (l) =>
                      l['type']?.toString() == 'quiz' &&
                      l['isFinalAssessment'] == true,
                )) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.workspace_premium_rounded,
                              size: 18,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Final assessment',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'This course includes a marked final quiz. Pass it to unlock your certificate after you complete all lessons.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // ── Reviews section ──────────────────────────────────────
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                _ReviewsTeaser(
                  courseId: widget.courseId,
                  courseTitle: widget.course['title']?.toString() ?? '',
                  isEnrolled: myEnrollmentId != null,
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroImage(String? url, String type) {
    return url != null && url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => _heroPlaceholder(type),
            errorWidget: (_, _, _) => _heroPlaceholder(type),
          )
        : _heroPlaceholder(type);
  }

  Widget _heroPlaceholder(String type) {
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
            AppColors.primary.withValues(alpha: 0.8),
            AppColors.primaryLight.withValues(alpha: 0.6),
          ],
        ),
      ),
      child: Center(
        child: Icon(icon, size: 80, color: Colors.white.withValues(alpha: 0.7)),
      ),
    );
  }
}

// ─── Info Row ─────────────────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.sublabel,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String? sublabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.textSecondary;
    final labelColor = onTap != null ? AppColors.primary : c;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: labelColor),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: labelColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (sublabel != null && sublabel!.isNotEmpty)
                Text(
                  sublabel!,
                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                ),
            ],
          ),
        ),
        if (onTap != null)
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.primary.withValues(alpha: 0.7),
          ),
      ],
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: row,
      ),
    );
  }
}

// ─── Status chip (Published / Draft, portal-style) ─────────────────────────────

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final isPublished = status.toLowerCase() == 'published';
    final color = isPublished
        ? const Color(0xFF27AE60)
        : const Color(0xFFD4AC0D);
    final label = isPublished ? 'Published' : 'Draft';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

// ─── Meta chip (e.g. "3 lessons", "2 enrolled", portal-style) ───────────────────

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c),
        ),
      ],
    );
  }
}

List<Map<String, dynamic>> _enrollmentCustomFieldsFromCourse(
  Map<String, dynamic> course,
) {
  final raw = course['enrollmentCustomFields'];
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) {
      final m = Map<String, dynamic>.from(e);
      final name = m['name']?.toString().trim() ?? '';
      if (name.isNotEmpty) out.add(m);
    }
  }
  return out;
}

// ─── Course detail (browse: 0% + Enroll) + bottom enroll ──────────────────────

class CourseDetailWithEnrollScreen extends ConsumerWidget {
  const CourseDetailWithEnrollScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courseAsync = ref.watch(courseDetailProvider(courseId));
    final catalogNotifier = ref.read(catalogListNotifierProvider.notifier);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) catalogNotifier.refresh();
      },
      child: Scaffold(
        backgroundColor: context.backgroundColor,
        bottomNavigationBar: courseAsync.maybeWhen(
          data: (course) {
            final lessonsRaw =
                (course['lessons'] as List?)
                    ?.map((e) => Map<String, dynamic>.from(e as Map))
                    .toList() ??
                [];
            return _CourseDetailBottomBar(
              courseId: courseId,
              courseTitle: course['title']?.toString() ?? 'Course',
              enrollmentFee:
                  (course['enrollmentFee'] as num?)?.toDouble() ??
                  kLmsDefaultEnrollmentFeeEtb,
              enrollmentCustomFields: _enrollmentCustomFieldsFromCourse(course),
              courseLessons: lessonsRaw,
            );
          },
          orElse: () => null,
        ),
        body: courseAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 56,
                  color: AppColors.primary.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 12),
                Text(e.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      ref.invalidate(courseDetailProvider(courseId)),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          data: (course) =>
              _CourseDetailBody(course: course, courseId: courseId),
        ),
      ),
    );
  }
}

class _CourseDetailBottomBar extends ConsumerStatefulWidget {
  const _CourseDetailBottomBar({
    required this.courseId,
    required this.courseTitle,
    required this.enrollmentFee,
    required this.enrollmentCustomFields,
    required this.courseLessons,
  });
  final String courseId;
  final String courseTitle;
  final double enrollmentFee;
  final List<Map<String, dynamic>> enrollmentCustomFields;

  /// Same order as course detail (used to open the next incomplete lesson).
  final List<Map<String, dynamic>> courseLessons;

  @override
  ConsumerState<_CourseDetailBottomBar> createState() =>
      _CourseDetailBottomBarState();
}

class _CourseDetailBottomBarState
    extends ConsumerState<_CourseDetailBottomBar> {
  bool _busy = false;

  ({String? enrollmentId, List<String> completedIds}) _enrollmentRow() {
    return ref
        .watch(myEnrollmentsProvider)
        .maybeWhen(
          data: (list) {
            for (final e in list) {
              if (e['courseId']?.toString() == widget.courseId) {
                final id = e['id']?.toString();
                final raw = e['completedLessonIds'];
                final ids = <String>[];
                if (raw is List) {
                  for (final x in raw) {
                    final s = x?.toString().trim() ?? '';
                    if (s.isNotEmpty) ids.add(s);
                  }
                }
                return (
                  enrollmentId: (id != null && id.isNotEmpty) ? id : null,
                  completedIds: ids,
                );
              }
            }
            return (enrollmentId: null, completedIds: <String>[]);
          },
          orElse: () => (enrollmentId: null, completedIds: <String>[]),
        );
  }

  String? _nextLessonId(String? enrollmentId, List<String> completedIds) {
    if (enrollmentId == null || enrollmentId.isEmpty) return null;
    final done = completedIds.toSet();
    final sorted = List<Map<String, dynamic>>.from(widget.courseLessons)
      ..sort(
        (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
          (b['order'] as num?)?.toInt() ?? 0,
        ),
      );
    for (final l in sorted) {
      final lid = l['id']?.toString().trim() ?? '';
      if (lid.isNotEmpty && !done.contains(lid)) return lid;
    }
    return null;
  }

  Future<void> _startEnrollment() async {
    setState(() => _busy = true);
    final user = await ref.read(authUserProvider.future);
    if (!mounted) return;
    setState(() => _busy = false);
    if (user == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please log in to enroll.')));
      return;
    }
    context.push(
      '/e-learning/course/${widget.courseId}/enroll-details',
      extra: <String, dynamic>{
        'courseTitle': widget.courseTitle,
        'enrollmentFee': widget.enrollmentFee,
        'enrollmentCustomFields': widget.enrollmentCustomFields,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.surfaceColor;
    return Material(
      elevation: 8,
      color: surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: _enrollButton(context),
        ),
      ),
    );
  }

  Widget _enrollButton(BuildContext context) {
    final row = _enrollmentRow();
    final existingEnrollmentId = row.enrollmentId;
    final alreadyEnrolled =
        existingEnrollmentId != null && existingEnrollmentId.isNotEmpty;
    return FilledButton.icon(
      onPressed: _busy
          ? null
          : alreadyEnrolled
          ? () {
              final nextId = _nextLessonId(
                existingEnrollmentId,
                row.completedIds,
              );
              if (nextId != null && nextId.isNotEmpty) {
                context.push(
                  '/e-learning/enrollment/$existingEnrollmentId/lesson/$nextId',
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'All lessons completed — you\'re caught up with this course.',
                    ),
                  ),
                );
              }
            }
          : _startEnrollment,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
      icon: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.school_rounded, size: 22),
      label: Text(
        _busy
            ? 'Please wait…'
            : alreadyEnrolled
            ? 'Continue learning'
            : 'Enroll now',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reviews Teaser (summary + link to full reviews screen)
// ─────────────────────────────────────────────────────────────────────────────

class _ReviewsTeaser extends ConsumerWidget {
  const _ReviewsTeaser({
    required this.courseId,
    required this.courseTitle,
    required this.isEnrolled,
  });
  final String courseId;
  final String courseTitle;
  final bool isEnrolled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsState = ref.watch(courseReviewsProvider(courseId));
    final userAsync = ref.watch(authUserProvider);
    final userId = userAsync.valueOrNull?['id']?.toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.star, color: Color(0xFFFBBF24), size: 18),
                const SizedBox(width: 4),
                Text(
                  reviewsState.loading
                      ? 'Reviews'
                      : '${reviewsState.avgRating.toStringAsFixed(1)} · ${reviewsState.total} review${reviewsState.total == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () => context.push(
                '/e-learning/course/$courseId/reviews',
                extra: {
                  'courseTitle': courseTitle,
                  'isEnrolled': isEnrolled,
                  'userId': userId,
                },
              ),
              child: const Text(
                'See all',
                style: TextStyle(color: Color(0xFF6366F1)),
              ),
            ),
          ],
        ),
        if (!reviewsState.loading && reviewsState.reviews.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'No reviews yet. Be the first to review!',
              style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
            ),
          )
        else if (!reviewsState.loading) ...[
          ...reviewsState.reviews.take(2).map((review) {
            final user = review['user'] as Map<String, dynamic>? ?? {};
            final firstName = user['firstName']?.toString() ?? '';
            final lastName = user['lastName']?.toString() ?? '';
            final name =
                user['name']?.toString() ??
                (firstName.isNotEmpty
                    ? '$firstName $lastName'.trim()
                    : 'Anonymous');
            final rating = (review['rating'] as num?)?.toInt() ?? 0;
            final comment = review['comment']?.toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < rating ? Icons.star : Icons.star_border,
                              size: 12,
                              color: const Color(0xFFFBBF24),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (comment != null && comment.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        comment,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
