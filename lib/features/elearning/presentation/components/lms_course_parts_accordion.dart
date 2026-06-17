import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// One course "part" (module) with its **content** lessons (e.g. video, PDF), in display order.
/// When [quizCount] &gt; 0, matching quizzes are listed in the separate **Assessments** section.
class LmsPartSection {
  const LmsPartSection({
    required this.title,
    this.subtitle,
    required this.lessons,
    this.quizCount = 0,
  });

  final String title;
  final String? subtitle;
  final List<Map<String, dynamic>> lessons;

  /// Quizzes in this part (shown under course **Assessments**, not inside the accordion row).
  final int quizCount;
}

/// Result of grouping [lessons] under [modules] (from API). When the course has
/// no modules and no lesson has `moduleId`, [useAccordion] is false (flat list).
class LmsPartLayout {
  const LmsPartLayout({required this.sections, required this.useAccordion});

  final List<LmsPartSection> sections;
  final bool useAccordion;
}

/// Maps each lesson id → 0-based index in full course order (for badges).
Map<String, int> lmsGlobalLessonIndices(List<Map<String, dynamic>> lessons) {
  final sorted = List<Map<String, dynamic>>.from(lessons)
    ..sort(
      (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
        (b['order'] as num?)?.toInt() ?? 0,
      ),
    );
  final map = <String, int>{};
  for (var i = 0; i < sorted.length; i++) {
    final id = sorted[i]['id']?.toString();
    if (id != null && id.isNotEmpty) map[id] = i;
  }
  return map;
}

List<Map<String, dynamic>> _sortedLessons(List<Map<String, dynamic>> lessons) {
  return List<Map<String, dynamic>>.from(lessons)..sort(
    (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
      (b['order'] as num?)?.toInt() ?? 0,
    ),
  );
}

({List<Map<String, dynamic>> content, List<Map<String, dynamic>> quizzes})
_splitLessonsAndQuizzes(List<Map<String, dynamic>> lessons) {
  final sorted = _sortedLessons(lessons);
  final content = <Map<String, dynamic>>[];
  final quizzes = <Map<String, dynamic>>[];
  for (final l in sorted) {
    if (l['type']?.toString() == 'quiz') {
      quizzes.add(l);
    } else {
      content.add(l);
    }
  }
  return (content: content, quizzes: quizzes);
}

bool _hasPartContent(LmsPartSection s) =>
    s.lessons.isNotEmpty || s.quizCount > 0;

/// Groups lessons under modules. Lessons without a matching module go under
/// "Other lessons".
///
/// When [separateAssessmentsFromParts] is true, each section contains only non-quiz
/// lessons; [LmsPartSection.quizCount] holds how many quizzes belong to that part
/// (listed separately in [LmsCourseAssessmentsSection]; course exams appear in [LmsCourseExamsSection] below).
LmsPartLayout buildLmsPartLayout({
  required List<Map<String, dynamic>> modulesRaw,
  required List<Map<String, dynamic>> lessons,
  bool separateAssessmentsFromParts = false,
}) {
  final sortedLessons = _sortedLessons(lessons);
  final sortedModules = List<Map<String, dynamic>>.from(modulesRaw)
    ..sort(
      (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
        (b['order'] as num?)?.toInt() ?? 0,
      ),
    );

  if (sortedModules.isEmpty) {
    if (separateAssessmentsFromParts) {
      final split = _splitLessonsAndQuizzes(sortedLessons);
      return LmsPartLayout(
        sections: [
          LmsPartSection(
            title: 'Lessons',
            lessons: split.content,
            quizCount: split.quizzes.length,
          ),
        ],
        useAccordion: false,
      );
    }
    return LmsPartLayout(
      sections: [LmsPartSection(title: 'Lessons', lessons: sortedLessons)],
      useAccordion: false,
    );
  }

  final moduleIds = sortedModules
      .map((m) => m['id']?.toString() ?? '')
      .where((id) => id.isNotEmpty)
      .toSet();

  final sections = <LmsPartSection>[];

  for (final mod in sortedModules) {
    final mid = mod['id']?.toString() ?? '';
    if (mid.isEmpty) continue;
    final inMod = sortedLessons
        .where((l) => l['moduleId']?.toString() == mid)
        .toList();
    final title = mod['title']?.toString().trim().isNotEmpty == true
        ? mod['title']!.toString().trim()
        : 'Part';
    final desc = mod['description']?.toString().trim();
    if (separateAssessmentsFromParts) {
      final split = _splitLessonsAndQuizzes(inMod);
      sections.add(
        LmsPartSection(
          title: title,
          subtitle: (desc != null && desc.isNotEmpty) ? desc : null,
          lessons: split.content,
          quizCount: split.quizzes.length,
        ),
      );
    } else {
      sections.add(
        LmsPartSection(
          title: title,
          subtitle: (desc != null && desc.isNotEmpty) ? desc : null,
          lessons: inMod,
        ),
      );
    }
  }

  final orphan = sortedLessons.where((l) {
    final mid = l['moduleId']?.toString() ?? '';
    return mid.isEmpty || !moduleIds.contains(mid);
  }).toList();

  if (orphan.isNotEmpty) {
    if (separateAssessmentsFromParts) {
      final split = _splitLessonsAndQuizzes(orphan);
      sections.add(
        LmsPartSection(
          title: 'Other lessons',
          lessons: split.content,
          quizCount: split.quizzes.length,
        ),
      );
    } else {
      sections.add(LmsPartSection(title: 'Other lessons', lessons: orphan));
    }
  }

  return LmsPartLayout(sections: sections, useAccordion: true);
}

/// Expandable parts (modules) with **content** lesson rows (quizzes omitted — see Assessments section).
class LmsCoursePartsAccordion extends StatelessWidget {
  const LmsCoursePartsAccordion({
    super.key,
    required this.layout,
    required this.globalIndexByLessonId,
    required this.buildLessonTile,
  });

  final LmsPartLayout layout;
  final Map<String, int> globalIndexByLessonId;
  final Widget Function(
    BuildContext context,
    Map<String, dynamic> lesson,
    int globalIndex,
  )
  buildLessonTile;

  @override
  Widget build(BuildContext context) {
    final visible = layout.sections.where(_hasPartContent).toList();

    if (!layout.useAccordion) {
      if (visible.isEmpty) return const SizedBox.shrink();
      final only = visible.first;
      return _PartFlatLessonList(
        section: only,
        globalIndexByLessonId: globalIndexByLessonId,
        buildLessonTile: buildLessonTile,
      );
    }

    var expandFirstIndex = 0;
    for (var j = 0; j < visible.length; j++) {
      if (visible[j].lessons.isNotEmpty) {
        expandFirstIndex = j;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visible.length; i++)
          _PartExpansionTile(
            section: visible[i],
            initiallyExpanded: i == expandFirstIndex,
            globalIndexByLessonId: globalIndexByLessonId,
            buildLessonTile: buildLessonTile,
          ),
      ],
    );
  }
}

class _PartFlatLessonList extends StatelessWidget {
  const _PartFlatLessonList({
    required this.section,
    required this.globalIndexByLessonId,
    required this.buildLessonTile,
  });

  final LmsPartSection section;
  final Map<String, int> globalIndexByLessonId;
  final Widget Function(
    BuildContext context,
    Map<String, dynamic> lesson,
    int globalIndex,
  )
  buildLessonTile;

  @override
  Widget build(BuildContext context) {
    final s = section;
    if (s.lessons.isEmpty) {
      if (s.quizCount <= 0) return const SizedBox.shrink();
      return _QuizOnlyPartHint(quizCount: s.quizCount);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final lesson in s.lessons)
          buildLessonTile(
            context,
            lesson,
            globalIndexFor(lesson, globalIndexByLessonId),
          ),
        if (s.quizCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
            child: Text(
              s.quizCount == 1
                  ? 'Quiz for this section is listed under Assessments below.'
                  : 'Quizzes for this section (${s.quizCount}) are listed under Assessments below.',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: context.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }
}

class _QuizOnlyPartHint extends StatelessWidget {
  const _QuizOnlyPartHint({required this.quizCount});

  final int quizCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: context.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              quizCount == 1
                  ? 'This section has a quiz — see Assessments below.'
                  : 'This section has $quizCount quizzes — see Assessments below.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: context.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

int globalIndexFor(
  Map<String, dynamic> lesson,
  Map<String, int> globalIndexByLessonId,
) {
  final id = lesson['id']?.toString() ?? '';
  return globalIndexByLessonId[id] ?? 0;
}

class _PartExpansionTile extends StatefulWidget {
  const _PartExpansionTile({
    required this.section,
    required this.initiallyExpanded,
    required this.globalIndexByLessonId,
    required this.buildLessonTile,
  });

  final LmsPartSection section;
  final bool initiallyExpanded;
  final Map<String, int> globalIndexByLessonId;
  final Widget Function(
    BuildContext context,
    Map<String, dynamic> lesson,
    int globalIndex,
  )
  buildLessonTile;

  @override
  State<_PartExpansionTile> createState() => _PartExpansionTileState();
}

class _PartExpansionTileState extends State<_PartExpansionTile> {
  String _partSummaryLine(LmsPartSection s) {
    final nContent = s.lessons.length;
    final nQuiz = s.quizCount;
    if (nContent == 0 && nQuiz == 0) return 'No items';
    if (nQuiz == 0) {
      return '$nContent lesson${nContent == 1 ? '' : 's'}';
    }
    if (nContent == 0) {
      return nQuiz == 1 ? '1 assessment below' : '$nQuiz assessments below';
    }
    return '$nContent lesson${nContent == 1 ? '' : 's'} · $nQuiz assessment${nQuiz == 1 ? '' : 's'} below';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final n = s.lessons.length + s.quizCount;
    final subtitle = s.subtitle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: AppColors.primary.withValues(alpha: 0.08),
          ),
          child: ExpansionTile(
            key: PageStorageKey('lms-part-${s.title}-$n'),
            initiallyExpanded: widget.initiallyExpanded,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              s.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  _partSummaryLine(s),
                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textSecondary.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ],
            ),
            children: [
              if (s.lessons.isEmpty && s.quizCount > 0)
                _QuizOnlyPartHint(quizCount: s.quizCount)
              else ...[
                for (final lesson in s.lessons)
                  widget.buildLessonTile(
                    context,
                    lesson,
                    globalIndexFor(lesson, widget.globalIndexByLessonId),
                  ),
                if (s.quizCount > 0)
                  Padding(
                    padding: EdgeInsets.only(
                      left: 4,
                      top: s.lessons.isNotEmpty ? 10 : 0,
                      right: 4,
                    ),
                    child: Text(
                      s.quizCount == 1
                          ? 'Quiz for this part is listed under Assessments below.'
                          : 'Quizzes for this part (${s.quizCount}) are listed under Assessments below.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: context.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
