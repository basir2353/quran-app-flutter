import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Course-level block below **Parts** / **Lessons**: heading + green panel with quiz tiles as [child].
class LmsCourseAssessmentsSection extends StatelessWidget {
  const LmsCourseAssessmentsSection({
    super.key,
    required this.child,
    this.courseUsesModuleParts = false,
  });

  final Widget child;

  /// Adjusts helper copy when the course is split into named parts.
  final bool courseUsesModuleParts;

  static const _green = Color(0xFF166534);
  static const _greenSoft = Color(0xFF27AE60);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Assessments',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            color: _greenSoft.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _greenSoft.withValues(alpha: 0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _greenSoft.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Icon(
                      Icons.fact_check_rounded,
                      size: 18,
                      color: _green.withValues(alpha: 0.95),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      courseUsesModuleParts
                          ? 'These are the quizzes and checks your instructor placed in this course. Expand a card for a question outline, then tap to open and submit answers.'
                          : 'Quizzes and checks for this course. Expand a card for a question outline, then tap to open and submit answers.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: context.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: _greenSoft.withValues(alpha: 0.18),
                ),
              ),
              child,
            ],
          ),
        ),
      ],
    );
  }
}

/// Quiz-type lessons in global [order], non-mutating.
List<Map<String, dynamic>> lmsQuizLessonsInOrder(
  List<Map<String, dynamic>> lessons,
) {
  final sorted = List<Map<String, dynamic>>.from(lessons)
    ..sort(
      (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
        (b['order'] as num?)?.toInt() ?? 0,
      ),
    );
  return sorted.where((l) => l['type']?.toString() == 'quiz').toList();
}

/// Title of the course part (module) this lesson belongs to, or null if unassigned.
String? lmsPartTitleForLesson(
  Map<String, dynamic> lesson,
  List<Map<String, dynamic>> modulesRaw,
) {
  final mid = lesson['moduleId']?.toString() ?? '';
  if (mid.isEmpty) return null;
  for (final m in modulesRaw) {
    if (m['id']?.toString() == mid) {
      final t = m['title']?.toString().trim();
      return (t != null && t.isNotEmpty) ? t : 'Part';
    }
  }
  return null;
}
