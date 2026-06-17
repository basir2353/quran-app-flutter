import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/features/quran_learning/data/quran_learning_courses_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// One module/part row for the Quran Learning Progress tab (LMS enrollment only).
class QuranLearningModuleProgressVm {
  const QuranLearningModuleProgressVm({
    required this.title,
    required this.completed,
    required this.total,
  });

  final String title;
  final int completed;
  final int total;
}

/// Course progress from the active Quran Learning LMS enrollment — excludes
/// lessons/modules that look like the placement / entrance exam (not the main course).
class QuranLearningCourseProgressVm {
  const QuranLearningCourseProgressVm({
    required this.courseTitle,
    required this.completedLessons,
    required this.totalLessons,
    required this.progressPercent,
    required this.modules,
  });

  final String courseTitle;
  final int completedLessons;
  final int totalLessons;
  final int progressPercent;
  final List<QuranLearningModuleProgressVm> modules;
}

/// Heuristic: portal may add a lesson or module titled like the placement test.
/// The separate [GET /quran-learning/entrance-exam/active] flow is not part of LMS lessons.
bool quranLearningLessonLooksLikeEntranceExam(
  Map<String, dynamic> lesson,
  Map<String, dynamic>? module,
) {
  bool looksLikePlacement(String? raw) {
    final t = (raw ?? '').toLowerCase().trim();
    if (t.isEmpty) return false;
    if (t.contains('entrance exam')) return true;
    if (t.contains('placement test')) return true;
    if (t.contains('placement exam')) return true;
    if (t.contains('placement') && t.contains('exam')) return true;
    return false;
  }

  if (looksLikePlacement(lesson['title']?.toString())) return true;
  if (looksLikePlacement(lesson['description']?.toString())) return true;
  if (module != null) {
    if (looksLikePlacement(module['title']?.toString())) return true;
    if (looksLikePlacement(module['description']?.toString())) return true;
  }
  return false;
}

QuranLearningCourseProgressVm? _parseEnrollmentDetail(
  Map<String, dynamic> enrollment,
) {
  final course = enrollment['course'];
  if (course is! Map) return null;
  final c = Map<String, dynamic>.from(course);
  final title = c['title']?.toString().trim().isNotEmpty == true
      ? c['title'].toString().trim()
      : 'Your course';

  final modules = <Map<String, dynamic>>[];
  final rawModules = c['modules'];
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

  final moduleById = <String, Map<String, dynamic>>{};
  for (final m in modules) {
    final id = m['id']?.toString();
    if (id != null && id.isNotEmpty) moduleById[id] = m;
  }

  final lessons = <Map<String, dynamic>>[];
  final rawLessons = c['lessons'];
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

  final eligible = <Map<String, dynamic>>[];
  for (final l in lessons) {
    final mid = l['moduleId']?.toString();
    final mod = (mid != null && mid.isNotEmpty) ? moduleById[mid] : null;
    if (quranLearningLessonLooksLikeEntranceExam(l, mod)) continue;
    eligible.add(l);
  }

  final total = eligible.length;
  final done = eligible
      .where((l) => completed.contains(l['id']?.toString()))
      .length;
  final pct = total > 0 ? ((done / total) * 100).round().clamp(0, 100) : 0;

  final moduleRows = <QuranLearningModuleProgressVm>[];
  for (final mod in modules) {
    final mid = mod['id']?.toString();
    if (mid == null || mid.isEmpty) continue;
    final sub = eligible
        .where((l) => l['moduleId']?.toString() == mid)
        .toList();
    if (sub.isEmpty) continue;
    final mtitle = mod['title']?.toString().trim().isNotEmpty == true
        ? mod['title'].toString().trim()
        : 'Module';
    final d = sub.where((l) => completed.contains(l['id']?.toString())).length;
    moduleRows.add(
      QuranLearningModuleProgressVm(
        title: mtitle,
        completed: d,
        total: sub.length,
      ),
    );
  }

  final unassigned = eligible.where((l) => l['moduleId'] == null).toList();
  if (unassigned.isNotEmpty) {
    final d = unassigned
        .where((l) => completed.contains(l['id']?.toString()))
        .length;
    moduleRows.add(
      QuranLearningModuleProgressVm(
        title: 'Lessons',
        completed: d,
        total: unassigned.length,
      ),
    );
  }

  return QuranLearningCourseProgressVm(
    courseTitle: title,
    completedLessons: done,
    totalLessons: total,
    progressPercent: pct,
    modules: moduleRows,
  );
}

/// LMS course + lesson completion for the student’s Quran Learning enrollment
/// (same payload as “Your learning path”). Excludes entrance/placement-style lessons.
final quranLearningEnrollmentCourseProgressProvider =
    FutureProvider.autoDispose<QuranLearningCourseProgressVm?>((ref) async {
      final auth = ref.watch(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();

      final rows = await fetchQuranLearningMyEnrollments(auth.dio);
      String? enrollmentId;
      for (final e in rows) {
        final c = e['course'];
        final section = c is Map ? c['catalogSection']?.toString() : null;
        final status = e['status']?.toString() ?? '';
        if (section == 'quran_learning' && status != 'dropped') {
          enrollmentId = e['id']?.toString().trim();
          if (enrollmentId != null && enrollmentId.isNotEmpty) break;
        }
      }
      if (enrollmentId == null || enrollmentId.isEmpty) return null;

      final detail = await fetchQuranLearningEnrollmentDetail(
        auth.dio,
        enrollmentId,
      );
      if (detail == null) return null;
      return _parseEnrollmentDetail(detail);
    });
