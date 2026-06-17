import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Rich card for quiz-type lessons: metadata + expandable question outline (no correct answers).
class LmsQuizAssessmentTile extends StatelessWidget {
  const LmsQuizAssessmentTile({
    super.key,
    required this.index,
    required this.lesson,
    required this.isCompleted,
    required this.isNext,
    this.isLocked = false,
    this.partTitle,
    required this.onTap,
  });

  final int index;
  final Map<String, dynamic> lesson;
  final bool isCompleted;
  final bool isNext;
  final bool isLocked;

  /// Course module this quiz belongs to (if any).
  final String? partTitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = lesson['title']?.toString() ?? 'Quiz';
    final preview = lesson['quizPreview'];
    final isFinal = lesson['isFinalAssessment'] == true;
    final qp = preview is Map<String, dynamic> ? preview : null;

    final pass = qp?['passingScore'];
    final qCount =
        qp?['questionCount'] ??
        (qp?['questions'] is List ? (qp!['questions'] as List).length : null);
    final maxA = qp?['maxAttempts'];
    final tl = qp?['timeLimit'];
    final shuffle = qp?['shuffleQuestions'] == true;
    final desc = qp?['description']?.toString().trim();
    final quizTitle = qp?['title']?.toString().trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLocked ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(
                  0xFF27AE60,
                ).withValues(alpha: isCompleted ? 0.08 : 0.06),
                const Color(0xFF16A085).withValues(alpha: 0.04),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCompleted
                  ? const Color(0xFF27AE60).withValues(alpha: 0.35)
                  : isNext
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : const Color(0xFF27AE60).withValues(alpha: 0.2),
              width: isNext ? 1.5 : 1,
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
                      color: const Color(0xFF27AE60).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: isCompleted
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: Color(0xFF27AE60),
                            )
                          : Text(
                              '${index + 1}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF27AE60),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            if (isNext) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Next',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (partTitle != null &&
                            partTitle!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.view_module_outlined,
                                size: 12,
                                color: context.textSecondary.withValues(
                                  alpha: 0.85,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Part: ${partTitle!.trim()}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(
                                      0xFF166534,
                                    ).withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (quizTitle != null &&
                            quizTitle.isNotEmpty &&
                            quizTitle != title) ...[
                          const SizedBox(height: 4),
                          Text(
                            quizTitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _chip(context, Icons.quiz_outlined, 'Assessment'),
                            if (isFinal)
                              _chip(
                                context,
                                Icons.workspace_premium_rounded,
                                'Final · Certificate',
                                fg: AppColors.warning,
                                bg: AppColors.softGold.withValues(alpha: 0.14),
                              ),
                            if (qCount != null)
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
                                '$maxA attempts',
                              ),
                            if (tl != null && (tl is num) && tl > 0)
                              _chip(
                                context,
                                Icons.timer_outlined,
                                '${tl.toInt()} min',
                              ),
                            if (shuffle)
                              _chip(context, Icons.shuffle_rounded, 'Shuffled'),
                          ],
                        ),
                      ],
                    ),
                  ),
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
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: context.textSecondary,
                  ),
                ),
              ],
              if (qp != null &&
                  qp['questions'] is List &&
                  (qp['questions'] as List).isNotEmpty) ...[
                const SizedBox(height: 12),
                Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(top: 4),
                    title: Text(
                      'Questions & answer choices',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF27AE60).withValues(alpha: 0.95),
                      ),
                    ),
                    subtitle: Text(
                      'Outline only (correct answers hidden). Open the quiz to submit.',
                      style: TextStyle(
                        fontSize: 10,
                        color: context.textSecondary,
                      ),
                    ),
                    children: [
                      for (
                        var qi = 0;
                        qi < (qp['questions'] as List).length;
                        qi++
                      )
                        _questionOutline(
                          context,
                          qi + 1,
                          (qp['questions'] as List)[qi],
                        ),
                    ],
                  ),
                ),
              ],
              if (isLocked) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: context.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Enroll to access',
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

  static Widget _questionOutline(BuildContext context, int n, dynamic raw) {
    if (raw is! Map) return const SizedBox.shrink();
    final m = Map<String, dynamic>.from(raw);
    final text = m['text']?.toString() ?? '';
    final opts = (m['options'] as List?) ?? [];
    final isTf = m['type']?.toString() == 'true_false';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Q$n',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text.isEmpty ? '—' : text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
                height: 1.35,
              ),
            ),
            if (!isTf && opts.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...opts.asMap().entries.map((e) {
                final letter = String.fromCharCode(65 + e.key);
                final om = e.value is Map
                    ? Map<String, dynamic>.from(e.value as Map)
                    : <String, dynamic>{};
                final optText = om['text']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '$letter.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          optText,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.textPrimary,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ] else if (isTf) ...[
              const SizedBox(height: 6),
              Text(
                'True or False',
                style: TextStyle(
                  fontSize: 10,
                  color: context.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
