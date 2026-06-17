import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/elearning/lms_roles.dart';
import '../components/lesson_item.dart';
import '../components/lms_course_assessments_section.dart';
import '../components/lms_course_exam_tile.dart';
import '../components/lms_course_exams_section.dart';
import '../components/lms_course_parts_accordion.dart';
import '../components/lms_quiz_assessment_tile.dart';
import '../components/lms_progress_bar.dart';
import '../providers/lms_providers.dart';

class EnrollmentDetailScreen extends ConsumerWidget {
  const EnrollmentDetailScreen({super.key, required this.enrollmentId});
  final String enrollmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrollmentAsync = ref.watch(enrollmentDetailProvider(enrollmentId));

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: enrollmentAsync.when(
        loading: () => _buildShimmer(context),
        error: (e, _) => _buildError(context, ref, e.toString()),
        data: (enrollment) =>
            _EnrollmentBody(enrollment: enrollment, enrollmentId: enrollmentId),
      ),
    );
  }

  Widget _buildShimmer(BuildContext context) {
    return SafeArea(
      child: Shimmer.fromColors(
        baseColor: AppColors.primary.withValues(alpha: 0.1),
        highlightColor: AppColors.primary.withValues(alpha: 0.05),
        child: Column(
          children: [
            Container(height: 200, color: Colors.white),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: List.generate(
                  5,
                  (_) => Container(
                    height: 64,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, WidgetRef ref, String msg) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 56,
            color: AppColors.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textSecondary),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () =>
                ref.invalidate(enrollmentDetailProvider(enrollmentId)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Body ─────────────────────────────────────────────────────────────────────

class _EnrollmentBody extends StatefulWidget {
  const _EnrollmentBody({required this.enrollment, required this.enrollmentId});
  final Map<String, dynamic> enrollment;
  final String enrollmentId;

  @override
  State<_EnrollmentBody> createState() => _EnrollmentBodyState();
}

class _EnrollmentBodyState extends State<_EnrollmentBody> {
  String _lessonTypeFilter = 'all';
  static const List<String> _lessonTypes = [
    'all',
    'video',
    'pdf',
    'audio',
    'image',
    'quiz',
  ];

  @override
  Widget build(BuildContext context) {
    final enrollment = widget.enrollment;
    final enrollmentId = widget.enrollmentId;
    final course = enrollment['course'] as Map<String, dynamic>? ?? {};
    final title = course['title']?.toString() ?? 'Course';
    final description = course['description']?.toString() ?? '';
    final instructorName = course['instructorName']?.toString() ?? '';
    final instructorId = course['instructorId']?.toString().trim() ?? '';
    final type = course['courseType']?.toString() ?? 'video';
    final thumbnail = course['thumbnail']?.toString();
    final hasCert = course['hasCertificate'] == true;
    final progress = (enrollment['progress'] as num?)?.toInt() ?? 0;
    final completedCount =
        (enrollment['completedLessons'] as num?)?.toInt() ?? 0;
    final totalCount = (enrollment['totalLessons'] as num?)?.toInt() ?? 0;
    final completedIds = <String>{
      for (final x in (enrollment['completedLessonIds'] as List?) ?? const [])
        if (x != null && x.toString().trim().isNotEmpty) x.toString().trim(),
    };
    final status = enrollment['status']?.toString() ?? 'active';
    final enrolledAt = enrollment['enrolledAt']?.toString();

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
    final filteredLessons = _lessonTypeFilter == 'all'
        ? lessons
        : lessons
              .where(
                (l) => (l['type']?.toString() ?? 'video') == _lessonTypeFilter,
              )
              .toList();
    final quizLessonsFiltered = lmsQuizLessonsInOrder(filteredLessons);
    final partLayout = buildLmsPartLayout(
      modulesRaw: modulesRaw,
      lessons: filteredLessons,
      separateAssessmentsFromParts: true,
    );
    final lessonGlobalIndices = lmsGlobalLessonIndices(lessons);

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

    // Find first incomplete lesson for "Continue" button
    final nextLesson = lessons.firstWhereOrNull(
      (l) => !completedIds.contains(l['id']?.toString().trim() ?? ''),
    );

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 200,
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
            background: _buildHero(thumbnail, type, title),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Title + Status ──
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
                    _StatusChip(status: status),
                  ],
                ),
                const SizedBox(height: 10),

                // ── Meta info ──
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    if (instructorName.isNotEmpty)
                      _MetaItem(
                        icon: Icons.person_outline_rounded,
                        text: instructorName,
                        onTap: looksLikeLmsInstructorRecordId(instructorId)
                            ? () => context.push(
                                '/e-learning/instructor/$instructorId',
                              )
                            : null,
                      ),
                    _MetaItem(
                      icon: Icons.menu_book_outlined,
                      text:
                          '${lessons.length} lesson${lessons.length == 1 ? '' : 's'}',
                    ),
                    if (hasCert)
                      const _MetaItem(
                        icon: Icons.workspace_premium_outlined,
                        text: 'Certificate',
                        color: Color(0xFFD4AC0D),
                      ),
                    if (enrolledAt != null)
                      _MetaItem(
                        icon: Icons.calendar_today_outlined,
                        text: 'Enrolled ${_formatDate(enrolledAt)}',
                      ),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Progress Card ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color:
                        (status == 'completed'
                                ? const Color(0xFF27AE60)
                                : AppColors.primary)
                            .withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color:
                          (status == 'completed'
                                  ? const Color(0xFF27AE60)
                                  : AppColors.primary)
                              .withValues(alpha: 0.15),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: progress / 100,
                                  strokeWidth: 5,
                                  backgroundColor:
                                      (status == 'completed'
                                              ? const Color(0xFF27AE60)
                                              : AppColors.primary)
                                          .withValues(alpha: 0.15),
                                  valueColor: AlwaysStoppedAnimation(
                                    status == 'completed'
                                        ? const Color(0xFF27AE60)
                                        : AppColors.primary,
                                  ),
                                ),
                                Text(
                                  '$progress%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: status == 'completed'
                                        ? const Color(0xFF27AE60)
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  status == 'completed'
                                      ? 'Course Completed!'
                                      : 'Keep going!',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$completedCount of $totalCount lessons completed',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LmsProgressBar(
                        progress: progress,
                        completedCount: completedCount,
                        totalCount: totalCount,
                        showPercentage: false,
                        completedColor: status == 'completed'
                            ? const Color(0xFF27AE60)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Continue Learning Button ──
                if (status != 'completed' && nextLesson != null) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final lessonId = nextLesson['id']?.toString() ?? '';
                        context.push(
                          '/e-learning/enrollment/$enrollmentId/lesson/$lessonId',
                        );
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: Text(
                        completedCount == 0
                            ? 'Start Learning'
                            : 'Continue Learning',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // ── Description ──
                if (description.isNotEmpty) ...[
                  Text(
                    'About',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // ── Lessons ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      partLayout.useAccordion ? 'Parts' : 'Lessons',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$completedCount / $totalCount',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _lessonTypes.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final t = _lessonTypes[i];
                      final selected = _lessonTypeFilter == t;
                      return ChoiceChip(
                        label: Text(
                          t == 'all'
                              ? 'All'
                              : t[0].toUpperCase() + t.substring(1),
                          style: TextStyle(
                            fontSize: 11,
                            color: selected ? Colors.white : AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _lessonTypeFilter = t),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.08,
                        ),
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                if (filteredLessons.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        _lessonTypeFilter == 'all'
                            ? 'No lessons available.'
                            : 'No ${_lessonTypeFilter[0].toUpperCase()}${_lessonTypeFilter.substring(1)} lessons available.',
                        style: TextStyle(color: context.textSecondary),
                      ),
                    ),
                  )
                else ...[
                  LmsCoursePartsAccordion(
                    layout: partLayout,
                    globalIndexByLessonId: lessonGlobalIndices,
                    buildLessonTile: (context, lesson, globalIdx) {
                      final lessonId = lesson['id']?.toString().trim() ?? '';
                      final isDone =
                          lessonId.isNotEmpty &&
                          completedIds.contains(lessonId);
                      final isNext =
                          nextLesson?['id']?.toString().trim() == lessonId;
                      return LessonItem(
                        index: globalIdx,
                        lesson: lesson,
                        isCompleted: isDone,
                        isNext: isNext,
                        onTap: () => context.push(
                          '/e-learning/enrollment/$enrollmentId/lesson/$lessonId',
                        ),
                      );
                    },
                  ),
                  if (quizLessonsFiltered.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    LmsCourseAssessmentsSection(
                      courseUsesModuleParts: partLayout.useAccordion,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final lesson in quizLessonsFiltered)
                            LmsQuizAssessmentTile(
                              index: globalIndexFor(
                                lesson,
                                lessonGlobalIndices,
                              ),
                              lesson: lesson,
                              isCompleted: completedIds.contains(
                                lesson['id']?.toString().trim() ?? '',
                              ),
                              isNext:
                                  nextLesson?['id']?.toString().trim() ==
                                  lesson['id']?.toString().trim(),
                              partTitle: lmsPartTitleForLesson(
                                lesson,
                                modulesRaw,
                              ),
                              onTap: () => context.push(
                                '/e-learning/enrollment/$enrollmentId/lesson/${lesson['id']}',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (courseExams.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    LmsCourseExamsSection(
                      courseUsesModuleParts: partLayout.useAccordion,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final ex in courseExams)
                            LmsCourseExamTile(
                              exam: ex,
                              enrollmentId: enrollmentId,
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero(String? url, String type, String title) {
    final icon = switch (type) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_rounded,
      'quiz' => Icons.quiz_outlined,
      _ => Icons.play_circle_outline_rounded,
    };

    final bg = url != null && url.isNotEmpty
        ? DecorationImage(
            image: CachedNetworkImageProvider(url),
            fit: BoxFit.cover,
          )
        : null;

    return Container(
      decoration: BoxDecoration(
        image: bg,
        gradient: bg == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary.withValues(alpha: 0.8),
                  AppColors.primaryLight.withValues(alpha: 0.6),
                ],
              )
            : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.6)],
          ),
        ),
        child: bg == null
            ? Center(
                child: Icon(
                  icon,
                  size: 70,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              )
            : null,
      ),
    );
  }

  String _formatDate(String raw) {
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
      return '';
    }
  }
}

// ─── Status Chip ──────────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (color, label, icon) = switch (status) {
      'completed' => (
        const Color(0xFF27AE60),
        'Completed',
        Icons.check_circle_outline_rounded,
      ),
      'dropped' => (const Color(0xFFE74C3C), 'Dropped', Icons.cancel_outlined),
      _ => (
        AppColors.primaryLight,
        'Active',
        Icons.play_circle_outline_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Meta Item ────────────────────────────────────────────────────────────────

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    this.color,
    this.onTap,
  });
  final IconData icon;
  final String text;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.textSecondary;
    final accent = onTap != null ? AppColors.primary : c;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: accent,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: accent.withValues(alpha: 0.7),
          ),
        ],
      ],
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: row,
      ),
    );
  }
}
