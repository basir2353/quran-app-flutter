import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Separate section **below** [LmsCourseAssessmentsSection] for Step 3 course exams.
/// Cards inside [child] use [LmsCourseExamTile]; each respects API `locked` until lessons are done.
class LmsCourseExamsSection extends StatelessWidget {
  const LmsCourseExamsSection({
    super.key,
    required this.child,
    this.courseUsesModuleParts = false,
  });

  final Widget child;

  final bool courseUsesModuleParts;

  static const _teal = Color(0xFF0F766E);
  static const _tealSoft = Color(0xFF14B8A6);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Exams',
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
            color: _tealSoft.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _tealSoft.withValues(alpha: 0.24)),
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
                      color: Colors.white.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _tealSoft.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Icon(
                      Icons.school_rounded,
                      size: 18,
                      color: _teal.withValues(alpha: 0.95),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      courseUsesModuleParts
                          ? 'Course exams are separate from part quizzes. They stay locked until you complete all lessons and assessments above, unless your instructor allows early access.'
                          : 'Course exams are separate from the quizzes above. They stay locked until you complete all lessons and assessments above, unless your instructor allows early access.',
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
                  color: _tealSoft.withValues(alpha: 0.2),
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
