import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_entrance_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Loads the **active** placement exam from the API (same exam admins configure under
/// Quran Learning → Entrance exam in the web portal) and renders MCQs + submit.
///
/// When there is nothing to show ([onFinished]), the parent should show normal content
/// (e.g. lessons placeholder).
class QuranLearningEntranceExamPanel extends ConsumerStatefulWidget {
  const QuranLearningEntranceExamPanel({
    super.key,
    required this.onFinished,
    this.showTopClose = false,
    this.onTopClose,
    this.embeddedSubtitle,
    this.compact = false,
    this.onMayLeaveChanged,
  });

  /// After 404, already completed, or successful submit — hide this panel.
  final VoidCallback onFinished;

  /// When true, shows a close control (full-screen exam route).
  final bool showTopClose;

  /// Called when user taps close (only if [showTopClose]).
  final VoidCallback? onTopClose;

  /// Optional line under the title when embedded (e.g. on learning path).
  final String? embeddedSubtitle;

  /// When true, no nested [Expanded] — use inside [SingleChildScrollView] (learning path).
  final bool compact;

  /// When false, user should not dismiss the route (full-screen flow).
  final ValueChanged<bool>? onMayLeaveChanged;

  @override
  ConsumerState<QuranLearningEntranceExamPanel> createState() =>
      _QuranLearningEntranceExamPanelState();
}

class _QuranLearningEntranceExamPanelState
    extends ConsumerState<QuranLearningEntranceExamPanel>
    with SingleTickerProviderStateMixin {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _examPayload;
  final Map<String, int> _answers = {};
  final Set<String> _revealedQuestionIds = {};
  bool _submitting = false;
  int _currentQuestionIndex = 0;

  late final AnimationController _revealPopController;
  late final Animation<double> _revealPopScale;

  @override
  void initState() {
    super.initState();
    _revealPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _revealPopScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.045,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.045,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.elasticOut)),
        weight: 58,
      ),
    ]).animate(_revealPopController);

    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onMayLeaveChanged?.call(false);
    });
  }

  @override
  void dispose() {
    _revealPopController.dispose();
    super.dispose();
  }

  void _setMayLeave(bool v) => widget.onMayLeaveChanged?.call(v);

  int? _correctChoiceIndexFor(Map<String, dynamic> q, int choicesLength) {
    final raw = q['correctChoiceIndex'];
    final n = raw is int ? raw : int.tryParse('$raw');
    if (n == null || n < 0 || n >= choicesLength) return null;
    return n;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final data = await getQuranLearningEntranceExamActive(auth.dio);
      if (!mounted) return;
      if (data['completed'] == true) {
        _setMayLeave(true);
        widget.onFinished();
        return;
      }
      final exam = data['exam'];
      if (exam is Map) {
        final payload = Map<String, dynamic>.from(exam);
        final q = payload['questions'];
        final total = q is List ? q.length : 0;
        setState(() {
          _examPayload = payload;
          _currentQuestionIndex = total > 0 ? 0 : 0;
          _answers.clear();
          _revealedQuestionIds.clear();
          _loading = false;
        });
        _setMayLeave(false);
        return;
      }
      setState(() {
        _error = 'Invalid response';
        _loading = false;
      });
      _setMayLeave(true);
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 404) {
        _setMayLeave(true);
        widget.onFinished();
        return;
      }
      final msg = e.response?.data is Map
          ? (e.response!.data as Map)['error']?.toString()
          : e.message;
      setState(() {
        _error = msg ?? 'Could not load exam';
        _loading = false;
      });
      _setMayLeave(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
      _setMayLeave(true);
    }
  }

  Future<void> _submit() async {
    final exam = _examPayload;
    if (exam == null) return;
    final questions = exam['questions'];
    if (questions is! List) return;

    for (final q in questions) {
      if (q is! Map) continue;
      final id = q['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      if (!_answers.containsKey(id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please answer all questions.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final examId = exam['id']?.toString().trim();
      final result = await submitQuranLearningEntranceExam(
        auth.dio,
        examId: examId?.isNotEmpty == true ? examId : null,
        answers: _answers,
      );
      if (!mounted) return;
      final score = result['scorePercent'];
      final correct = result['correct'];
      final total = result['total'];
      final assignedLevel = result['assignedLevel'];
      final assignedTeacher = result['assignedTeacher'];
      final scorePercent = score is num ? score.toInt() : 0;
      final correctCount = correct is num ? correct.toInt() : 0;
      final totalCount = total is num ? total.toInt() : 0;
      _setMayLeave(true);
      if (!mounted) return;
      context.go(
        '/quran-learning/assessment-complete',
        extra: <String, dynamic>{
          'scorePercent': scorePercent,
          'correct': correctCount,
          'total': totalCount,
          'levelName': assignedLevel is Map
              ? assignedLevel['name']?.toString()
              : null,
          'levelDescription': assignedLevel is Map
              ? assignedLevel['description']?.toString()
              : null,
          'teacherName': assignedTeacher is Map
              ? assignedTeacher['name']?.toString()
              : null,
          'teacherSubtitle': assignedTeacher is Map
              ? assignedTeacher['email']?.toString()
              : null,
        },
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data is Map
          ? (e.response!.data as Map)['error']?.toString()
          : e.message;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg ?? 'Submit failed')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  bool get _mustBlockTopClose =>
      widget.showTopClose &&
      (_loading || (_examPayload != null && _error == null));

  void _onDismissClose() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Complete the placement exam to continue.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _scheduleAdvanceAfterReveal({
    required String questionId,
    required int questionIndex,
    required int totalQuestions,
  }) {
    Future.delayed(const Duration(milliseconds: 1650), () {
      if (!mounted) return;
      if (_examPayload == null) return;
      if (_currentQuestionIndex != questionIndex) return;
      if (!_revealedQuestionIds.contains(questionId)) return;
      if (questionIndex >= totalQuestions - 1) {
        setState(() {});
        return;
      }
      setState(() => _currentQuestionIndex = questionIndex + 1);
    });
  }

  void _onChoiceSelected({
    required Map<String, dynamic> question,
    required int questionIndex,
    required int totalQuestions,
    required int choiceIndex,
  }) {
    if (_submitting) return;
    final id = question['id']?.toString() ?? '';
    if (id.isEmpty) return;

    final choicesRaw = question['choices'];
    final choices = choicesRaw is List
        ? choicesRaw.map((e) => e.toString()).toList()
        : <String>[];
    final correctIdx = _correctChoiceIndexFor(question, choices.length);

    if (correctIdx == null) {
      setState(() => _answers[id] = choiceIndex);
      final isLast = questionIndex >= totalQuestions - 1;
      if (isLast) {
        _submit();
      } else {
        setState(() => _currentQuestionIndex = questionIndex + 1);
      }
      return;
    }

    if (_revealedQuestionIds.contains(id)) return;

    setState(() {
      _answers[id] = choiceIndex;
      _revealedQuestionIds.add(id);
    });
    _revealPopController.forward(from: 0);
    _scheduleAdvanceAfterReveal(
      questionId: id,
      questionIndex: questionIndex,
      totalQuestions: totalQuestions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.primaryColor;

    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: CircularProgressIndicator(color: primary),
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    if (_examPayload == null) {
      return const SizedBox.shrink();
    }

    final exam = _examPayload!;
    final title = exam['title']?.toString() ?? 'Initial Assessment';
    final description = exam['description']?.toString() ?? '';
    final questions = exam['questions'];
    final list = questions is List ? questions : <dynamic>[];
    final totalQuestions = list.length;
    final safeIndex = totalQuestions == 0
        ? 0
        : _currentQuestionIndex.clamp(0, totalQuestions - 1);
    final current = totalQuestions > 0 && list[safeIndex] is Map
        ? Map<String, dynamic>.from(list[safeIndex] as Map)
        : null;
    final progress = totalQuestions > 0
        ? (safeIndex + 1) / totalQuestions
        : 0.0;

    final currentId = current?['id']?.toString() ?? '';
    final currentRevealed =
        currentId.isNotEmpty && _revealedQuestionIds.contains(currentId);
    final isLastQuestion =
        totalQuestions > 0 && safeIndex >= totalQuestions - 1;
    final showSubmitCta =
        current != null && isLastQuestion && currentRevealed && !_submitting;

    final scrollBody = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.embeddedSubtitle != null &&
              widget.embeddedSubtitle!.trim().isNotEmpty) ...[
            Text(
              widget.embeddedSubtitle!.trim(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : const Color(0xFFE5E0D8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Question ${totalQuestions == 0 ? 0 : safeIndex + 1} of $totalQuestions',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    color: primary,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFFEBE7E0),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (current != null)
            AnimatedBuilder(
              animation: _revealPopController,
              builder: (context, child) {
                return Transform.scale(
                  scale: currentRevealed ? _revealPopScale.value : 1.0,
                  child: child,
                );
              },
              child: _questionCard(
                context,
                primary,
                isDark,
                index: safeIndex + 1,
                q: current,
                revealed: currentRevealed,
                onSelect: (ci) => _onChoiceSelected(
                  question: current,
                  questionIndex: safeIndex,
                  totalQuestions: totalQuestions,
                  choiceIndex: ci,
                ),
              ),
            ),
          if (showSubmitCta) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Submit assessment'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
          if (_submitting) ...[
            const SizedBox(height: 14),
            Center(child: CircularProgressIndicator(color: primary)),
          ],
        ],
      ),
    );

    if (widget.compact) {
      return scrollBody;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showTopClose)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
            child: Row(
              children: [
                IconButton(
                  onPressed: _mustBlockTopClose
                      ? _onDismissClose
                      : (widget.onTopClose ?? () {}),
                  icon: const Icon(Icons.close_rounded),
                ),
                Expanded(
                  child: Text(
                    'Quick assessment',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: scrollBody),
      ],
    );
  }

  Widget _questionCard(
    BuildContext context,
    Color primary,
    bool isDark, {
    required int index,
    required Map<String, dynamic> q,
    required bool revealed,
    required ValueChanged<int> onSelect,
  }) {
    final id = q['id']?.toString() ?? '';
    final prompt = q['prompt']?.toString() ?? '';
    final choicesRaw = q['choices'];
    final choices = choicesRaw is List
        ? choicesRaw.map((e) => e.toString()).toList()
        : <String>[];
    final correctIdx = _correctChoiceIndexFor(q, choices.length);
    final selected = _answers[id];

    final correct = correctIdx != null && revealed;
    final isCorrectSelection = correct && selected == correctIdx;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE5E0D8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$index. $prompt',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          if (revealed && correctIdx != null) ...[
            const SizedBox(height: 10),
            _RevealBanner(
              key: ValueKey<String>('reveal-banner-$id'),
              isCorrect: isCorrectSelection,
              correctLabel: choices[correctIdx],
            ),
          ],
          const SizedBox(height: 12),
          ...List.generate(choices.length, (ci) {
            final selectedHere = selected == ci;
            final isCorrectRow = correct && ci == correctIdx;
            final isWrongRow = correct && selectedHere && ci != correctIdx;

            Color borderColor;
            double borderWidth;
            Color? fillColor;
            if (isCorrectRow) {
              borderColor = const Color(0xFF2E7D32);
              borderWidth = 2;
              fillColor = const Color(0xFF2E7D32).withValues(alpha: 0.12);
            } else if (isWrongRow) {
              borderColor = const Color(0xFFC62828);
              borderWidth = 2;
              fillColor = const Color(0xFFC62828).withValues(alpha: 0.1);
            } else if (selectedHere) {
              borderColor = primary;
              borderWidth = 2;
              fillColor = primary.withValues(alpha: 0.08);
            } else if (correct && ci != correctIdx) {
              borderColor = AppColors.goldFaint;
              borderWidth = 1;
              fillColor = null;
            } else {
              borderColor = AppColors.textHint;
              borderWidth = 1;
              fillColor = null;
            }

            final trailingIcon = revealed && correctIdx != null
                ? Icon(
                    isCorrectRow
                        ? Icons.check_circle_rounded
                        : (isWrongRow
                              ? Icons.cancel_rounded
                              : (selectedHere
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off)),
                    color: isCorrectRow
                        ? const Color(0xFF2E7D32)
                        : (isWrongRow
                              ? const Color(0xFFC62828)
                              : (selectedHere ? primary : AppColors.textHint)),
                    size: 24,
                  )
                : Icon(
                    selectedHere
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selectedHere ? primary : AppColors.textHint,
                    size: 22,
                  );

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ChoiceTile(
                enabled: !revealed || correctIdx == null,
                borderColor: borderColor,
                borderWidth: borderWidth,
                fillColor: fillColor,
                animateAccent: revealed && (isCorrectRow || isWrongRow),
                onTap: () => onSelect(ci),
                leading: trailingIcon,
                label: choices[ci],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _RevealBanner extends StatelessWidget {
  const _RevealBanner({
    super.key,
    required this.isCorrect,
    required this.correctLabel,
  });

  final bool isCorrect;
  final String correctLabel;

  @override
  Widget build(BuildContext context) {
    final bg = isCorrect ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE);
    final fg = isCorrect ? const Color(0xFF1B5E20) : const Color(0xFFB71C1C);
    final title = isCorrect ? 'Correct!' : 'Not quite';
    final sub = isCorrect
        ? 'Nice work — keep going.'
        : 'Correct answer: $correctLabel';

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: child,
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isCorrect
                  ? Icons.celebration_rounded
                  : Icons.lightbulb_outline_rounded,
              color: fg,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: fg.withValues(alpha: 0.95),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatefulWidget {
  const _ChoiceTile({
    required this.enabled,
    required this.borderColor,
    required this.borderWidth,
    required this.fillColor,
    required this.animateAccent,
    required this.onTap,
    required this.leading,
    required this.label,
  });

  final bool enabled;
  final Color borderColor;
  final double borderWidth;
  final Color? fillColor;
  final bool animateAccent;
  final VoidCallback onTap;
  final Widget leading;
  final String label;

  @override
  State<_ChoiceTile> createState() => _ChoiceTileState();
}

class _ChoiceTileState extends State<_ChoiceTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _accent;

  @override
  void initState() {
    super.initState();
    _accent = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    if (widget.animateAccent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _accent.forward(from: 0);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _ChoiceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animateAccent && !oldWidget.animateAccent) {
      _accent.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _accent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _accent,
      builder: (context, child) {
        final wobble = widget.animateAccent
            ? 0.008 * (1 - _accent.value) * (_accent.value < 0.5 ? 1 : -1)
            : 0.0;
        return Transform.rotate(angle: wobble, child: child);
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.enabled ? widget.onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.borderColor,
                width: widget.borderWidth,
              ),
              color: widget.fillColor,
            ),
            child: Row(
              children: [
                widget.leading,
                const SizedBox(width: 10),
                Expanded(child: Text(widget.label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
