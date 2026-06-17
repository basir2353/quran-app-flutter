import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Course-level exam (Step 3) — styled to sit below [LmsQuizAssessmentTile] in Assessments.
class LmsCourseExamTile extends StatelessWidget {
  const LmsCourseExamTile({
    super.key,
    required this.exam,
    required this.enrollmentId,
  });

  final Map<String, dynamic> exam;
  final String enrollmentId;

  static Widget _chip(
    BuildContext context,
    IconData icon,
    String label, {
    Color? fg,
    Color? bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg ?? Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFF27AE60).withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg ?? const Color(0xFF166534)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: fg ?? const Color(0xFF166534),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eid = exam['id']?.toString() ?? '';
    final locked = exam['locked'] == true;
    final title = exam['title']?.toString() ?? 'Course exam';
    final qCount = (exam['questionCount'] as num?)?.toInt() ?? 0;
    final pass = (exam['passingScore'] as num?)?.toInt();
    final maxA = (exam['maxAttempts'] as num?)?.toInt();
    final attemptsLeft = (exam['attemptsRemaining'] as num?)?.toInt() ?? 0;
    final tl = exam['timeLimit'];
    final desc = exam['description']?.toString().trim();

    final canOpen = !locked && attemptsLeft > 0 && eid.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canOpen
            ? () => context.push(
                '/e-learning/enrollment/$enrollmentId/course-exam/$eid',
              )
            : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF0D9488).withValues(alpha: locked ? 0.06 : 0.08),
                const Color(0xFF0F766E).withValues(alpha: 0.05),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: locked
                  ? const Color(0xFF94A3B8).withValues(alpha: 0.35)
                  : const Color(0xFF0D9488).withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      locked
                          ? Icons.lock_outline_rounded
                          : Icons.school_rounded,
                      size: 20,
                      color: locked
                          ? const Color(0xFF64748B)
                          : const Color(0xFF0F766E),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _chip(
                              context,
                              Icons.assignment_turned_in_outlined,
                              'Course exam',
                              fg: const Color(0xFF0F766E),
                              bg: const Color(
                                0xFFCCFBF1,
                              ).withValues(alpha: 0.6),
                            ),
                            if (qCount > 0)
                              _chip(
                                context,
                                Icons.help_outline_rounded,
                                '$qCount questions',
                              ),
                            if (pass != null)
                              _chip(
                                context,
                                Icons.flag_outlined,
                                'Pass $pass%',
                              ),
                            if (maxA != null)
                              _chip(
                                context,
                                Icons.repeat_rounded,
                                '$attemptsLeft of $maxA attempts',
                              ),
                            if (tl != null && (tl is num) && tl > 0)
                              _chip(
                                context,
                                Icons.timer_outlined,
                                '${tl.toInt()} min',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (canOpen)
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.textSecondary.withValues(alpha: 0.6),
                    ),
                ],
              ),
              if (desc != null && desc.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  desc,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: context.textSecondary,
                  ),
                ),
              ],
              if (locked) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: context.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Complete all lessons above to unlock (unless your instructor opened this early).',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (attemptsLeft <= 0 && eid.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.hourglass_disabled_outlined,
                      size: 14,
                      color: context.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'No attempts remaining',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
