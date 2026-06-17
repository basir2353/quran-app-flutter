import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_courses_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_entrance_exam_panel.dart';
import 'package:quran_app/presentation/screens/quran_learning/culuma_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_grid_background.dart';

/// Hides LMS [description] when it clearly isn’t real course copy (e.g. stray AI paste).
String? _studentCourseDescriptionOrNull(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return null;
  final lower = t.toLowerCase();
  if (lower.contains('payslip')) return null;
  if (lower.contains('i can now make') &&
      lower.contains('professional finish')) {
    return null;
  }
  return t;
}

/// **Your learning path** — placement exam (if configured in the portal) then **lessons**
/// from the enrolled Quran Learning LMS course (same content admins add under LMS / Quran Learning).
class QuranLearningStudentCoursesScreen extends ConsumerStatefulWidget {
  const QuranLearningStudentCoursesScreen({super.key});

  @override
  ConsumerState<QuranLearningStudentCoursesScreen> createState() =>
      _QuranLearningStudentCoursesScreenState();
}

class _QuranLearningStudentCoursesScreenState
    extends ConsumerState<QuranLearningStudentCoursesScreen> {
  /// After API says no exam / already done / user submitted, show course content.
  bool _examFlowResolved = false;

  bool _metaLoading = true;
  String? _qlEnrollmentId;
  bool _noQuranEnrollment = false;

  bool _detailLoading = false;
  String? _detailError;
  Map<String, dynamic>? _enrollmentDetail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_loadEnrollmentMeta()),
    );
  }

  /// Newest-first [fetchQuranLearningMyEnrollments] — first Quran Learning row wins.
  Future<void> _loadEnrollmentMeta() async {
    setState(() {
      _metaLoading = true;
      _noQuranEnrollment = false;
      _qlEnrollmentId = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranLearningMyEnrollments(auth.dio);
      if (!mounted) return;
      String? id;
      for (final e in rows) {
        final c = e['course'];
        final section = c is Map ? c['catalogSection']?.toString() : null;
        final status = e['status']?.toString() ?? '';
        if (section == 'quran_learning' && status != 'dropped') {
          id = e['id']?.toString().trim();
          if (id != null && id.isNotEmpty) break;
        }
      }
      setState(() {
        _metaLoading = false;
        _qlEnrollmentId = id;
        _noQuranEnrollment = id == null || id.isEmpty;
      });
      if (_examFlowResolved && _qlEnrollmentId != null) {
        await _loadCourseDetail();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _metaLoading = false;
        _noQuranEnrollment = true;
        _qlEnrollmentId = null;
      });
    }
  }

  Future<void> _loadCourseDetail() async {
    final eid = _qlEnrollmentId;
    if (eid == null || eid.isEmpty) return;
    setState(() {
      _detailLoading = true;
      _detailError = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final detail = await fetchQuranLearningEnrollmentDetail(auth.dio, eid);
      if (!mounted) return;
      setState(() {
        _enrollmentDetail = detail;
        _detailLoading = false;
        _detailError = detail == null ? 'Could not load course.' : null;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data is Map
          ? (e.response!.data as Map)['error']?.toString()
          : e.message;
      setState(() {
        _detailLoading = false;
        _detailError = msg ?? 'Could not load course.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _detailLoading = false;
        _detailError = 'Could not load course.';
      });
    }
  }

  void _onExamFlowFinished() {
    setState(() => _examFlowResolved = true);
    if (_qlEnrollmentId != null) {
      unawaited(_loadCourseDetail());
    }
  }

  Future<void> _openLesson(String lessonId) async {
    final eid = _qlEnrollmentId;
    if (eid == null || lessonId.isEmpty) return;
    // Lesson viewer uses [LmsService], which reads the **main** app JWT. Quran Learning
    // stores a separate token — always copy it over before opening LMS routes so the
    // enrollment `userId` matches the Bearer user (403 Forbidden if another account is logged in).
    final storage = ref.read(authStorageProvider);
    final ql = await storage.getAnyQuranLearningToken();
    if (ql != null && ql.isNotEmpty) {
      await storage.saveToken(ql);
    }
    if (!mounted) return;
    context.push('/e-learning/enrollment/$eid/lesson/$lessonId');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = context.backgroundColor;
    final gridColor = (isDark ? Colors.white : AppColors.textPrimaryLight)
        .withValues(alpha: isDark ? 0.06 : 0.12);
    final primary = context.primaryColor;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE8E0D5);

    return Scaffold(
      backgroundColor: pageBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: QuranLearningGridPainter(color: gridColor),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to dashboard',
                        onPressed: () =>
                            context.go('/quran-learning/student-dashboard'),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quran Learning',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.textSecondary,
                                letterSpacing: 0.2,
                              ),
                            ),
                            Text(
                              'Your learning path',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _metaLoading
                      ? Center(child: CircularProgressIndicator(color: primary))
                      : RefreshIndicator(
                          color: primary,
                          onRefresh: () async {
                            await _loadEnrollmentMeta();
                            if (_examFlowResolved && _qlEnrollmentId != null) {
                              await _loadCourseDetail();
                            }
                          },
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'This space is only for your Quran Learning enrollment and lessons. '
                                  'It is separate from the rest of the app.',
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.45,
                                    color: context.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (_noQuranEnrollment) ...[
                                  _NoEnrollmentCard(
                                    border: border,
                                    isDark: isDark,
                                    primary: primary,
                                  ),
                                ] else ...[
                                  if (!_examFlowResolved) ...[
                                    Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        12,
                                        14,
                                        12,
                                      ),
                                      margin: const EdgeInsets.only(bottom: 16),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.surfaceDark
                                            : AppColors.surfaceLight,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.info_outline_rounded,
                                            color: primary,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'If your center set a placement exam in the admin portal, '
                                              'it appears below after you enroll in a Quran Learning course.',
                                              style: TextStyle(
                                                fontSize: 13,
                                                height: 1.35,
                                                color: context.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    QuranLearningEntranceExamPanel(
                                      compact: true,
                                      embeddedSubtitle:
                                          'Placement test (from admin portal — Entrance exam)',
                                      onFinished: _onExamFlowFinished,
                                    ),
                                  ] else ...[
                                    if (_detailLoading)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 32,
                                        ),
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            color: primary,
                                          ),
                                        ),
                                      )
                                    else if (_detailError != null)
                                      _ErrorCard(
                                        message: _detailError!,
                                        primary: primary,
                                        border: border,
                                        onRetry: _loadCourseDetail,
                                      )
                                    else if (_enrollmentDetail != null)
                                      _CourseContentSection(
                                        enrollment: _enrollmentDetail!,
                                        primary: primary,
                                        border: border,
                                        isDark: isDark,
                                        onLessonTap: _openLesson,
                                      )
                                    else
                                      const SizedBox.shrink(),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoEnrollmentCard extends StatelessWidget {
  const _NoEnrollmentCard({
    required this.border,
    required this.isDark,
    required this.primary,
  });

  final Color border;
  final bool isDark;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.school_outlined, color: primary, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'You are not enrolled in a Quran Learning course yet. '
              'Open the dashboard, go to Courses, choose a course, and tap Enroll.',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: context.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.primary,
    required this.border,
    required this.onRetry,
  });

  final String message;
  final Color primary;
  final Color border;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message, style: TextStyle(color: context.textPrimary)),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () => unawaited(onRetry()),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _CourseContentSection extends StatelessWidget {
  const _CourseContentSection({
    required this.enrollment,
    required this.primary,
    required this.border,
    required this.isDark,
    required this.onLessonTap,
  });

  final Map<String, dynamic> enrollment;
  final Color primary;
  final Color border;
  final bool isDark;
  final Future<void> Function(String lessonId) onLessonTap;

  @override
  Widget build(BuildContext context) {
    final course = enrollment['course'];
    if (course is! Map) {
      return const SizedBox.shrink();
    }
    final c = Map<String, dynamic>.from(course);
    final title = c['title']?.toString() ?? 'Course';
    final description = _studentCourseDescriptionOrNull(
      c['description']?.toString(),
    );
    final instructor = c['instructorName']?.toString().trim();
    final culumaMap = c['culuma'];
    String? culumaId = c['quranCulumaId']?.toString().trim();
    if (culumaId != null && culumaId.isEmpty) culumaId = null;
    String? culumaTitle;
    if (culumaMap is Map) {
      final tid = culumaMap['id']?.toString().trim();
      if (tid != null && tid.isNotEmpty) culumaId = tid;
      culumaTitle = culumaMap['title']?.toString().trim();
    }

    final rawModules = c['modules'];
    final modules = <Map<String, dynamic>>[];
    if (rawModules is List) {
      for (final m in rawModules) {
        if (m is Map) modules.add(Map<String, dynamic>.from(m));
      }
      modules.sort((a, b) {
        final oa = (a['order'] as num?)?.toInt() ?? 0;
        final ob = (b['order'] as num?)?.toInt() ?? 0;
        return oa.compareTo(ob);
      });
    }

    final rawLessons = c['lessons'];
    final lessons = <Map<String, dynamic>>[];
    if (rawLessons is List) {
      for (final l in rawLessons) {
        if (l is Map) lessons.add(Map<String, dynamic>.from(l));
      }
      lessons.sort((a, b) {
        final oa = (a['order'] as num?)?.toInt() ?? 0;
        final ob = (b['order'] as num?)?.toInt() ?? 0;
        return oa.compareTo(ob);
      });
    }

    final completedRaw = enrollment['completedLessonIds'];
    final completed = <String>{};
    if (completedRaw is List) {
      for (final x in completedRaw) {
        final s = x?.toString().trim();
        if (s != null && s.isNotEmpty) completed.add(s);
      }
    }

    final total = lessons.length;
    final done = lessons
        .where((l) => completed.contains(l['id']?.toString()))
        .length;
    final progress = total > 0 ? done / total : 0.0;

    final byModule = <String?, List<Map<String, dynamic>>>{};
    for (final l in lessons) {
      final mid = l['moduleId']?.toString();
      byModule.putIfAbsent(mid, () => []).add(l);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
          ),
        ),
        if (instructor != null && instructor.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Instructor: $instructor',
            style: TextStyle(fontSize: 13, color: context.textSecondary),
          ),
        ],
        if (culumaId != null && culumaId.isNotEmpty) ...[
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CulumaDetailScreen(culumaId: culumaId!),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.library_books_outlined,
                      color: primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Culuma for this course',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (culumaTitle != null && culumaTitle.isNotEmpty)
                                ? culumaTitle
                                : 'Open in Culuma',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (description != null && description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Text(
              description,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: context.textPrimary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: total > 0 ? progress : null,
            minHeight: 8,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : primary.withValues(alpha: 0.12),
            color: primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          total > 0 ? '$done of $total lessons completed' : 'No lessons yet',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Lessons',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        if (lessons.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Text(
              'Lessons are not published for this course yet. '
              'Your administrator can add them in the portal (LMS course editor).',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: context.textSecondary,
              ),
            ),
          )
        else if (modules.isEmpty)
          ...lessons.map(
            (l) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _LessonTile(
                lesson: l,
                completed: completed.contains(l['id']?.toString()),
                border: border,
                isDark: isDark,
                primary: primary,
                onTap: () => unawaited(onLessonTap(l['id']?.toString() ?? '')),
              ),
            ),
          )
        else ...[
          for (final mod in modules) ...[
            Builder(
              builder: (context) {
                final mid = mod['id']?.toString();
                final modLessons = byModule[mid];
                if (modLessons == null || modLessons.isEmpty) {
                  return const SizedBox.shrink();
                }
                final mtitle = mod['title']?.toString() ?? 'Module';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        mtitle,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...modLessons.map(
                        (l) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _LessonTile(
                            lesson: l,
                            completed: completed.contains(l['id']?.toString()),
                            border: border,
                            isDark: isDark,
                            primary: primary,
                            onTap: () => unawaited(
                              onLessonTap(l['id']?.toString() ?? ''),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          if (byModule[null] != null && byModule[null]!.isNotEmpty) ...[
            Text(
              'Other lessons',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
            const SizedBox(height: 8),
            ...byModule[null]!.map(
              (l) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _LessonTile(
                  lesson: l,
                  completed: completed.contains(l['id']?.toString()),
                  border: border,
                  isDark: isDark,
                  primary: primary,
                  onTap: () =>
                      unawaited(onLessonTap(l['id']?.toString() ?? '')),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.completed,
    required this.border,
    required this.isDark,
    required this.primary,
    required this.onTap,
  });

  final Map<String, dynamic> lesson;
  final bool completed;
  final Color border;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = lesson['title']?.toString() ?? 'Lesson';
    final type = lesson['type']?.toString() ?? '';
    final duration = lesson['duration']?.toString().trim();
    final icon = _lessonTypeIcon(type);

    return Material(
      color: isDark ? AppColors.surfaceDark : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(icon, color: primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    if (duration != null && duration.isNotEmpty)
                      Text(
                        duration,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (completed)
                Icon(Icons.check_circle_rounded, color: primary, size: 22)
              else
                Icon(Icons.chevron_right_rounded, color: context.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _lessonTypeIcon(String type) {
  switch (type.toLowerCase()) {
    case 'video':
      return Icons.play_circle_outline_rounded;
    case 'audio':
    case 'quran_audio':
      return Icons.headphones_rounded;
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'quiz':
      return Icons.quiz_rounded;
    case 'quran_verses':
    case 'quran_content':
      return Icons.menu_book_rounded;
    case 'memorization':
      return Icons.psychology_rounded;
    case 'text':
      return Icons.article_outlined;
    default:
      return Icons.article_rounded;
  }
}
