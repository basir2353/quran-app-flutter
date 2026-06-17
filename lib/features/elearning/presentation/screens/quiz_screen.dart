import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quiz_progress_storage.dart';
import '../providers/lms_providers.dart';
import 'package:quran_app/core/theme/app_colors.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Quiz Screen
// ─────────────────────────────────────────────────────────────────────────────

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.lessonId,
    required this.enrollmentId,
    required this.lessonTitle,

    /// When true (e.g. "Review answers" from the lesson screen), load the latest attempt and show the results view.
    this.openLatestResults = false,
  });

  final String lessonId;
  final String enrollmentId;
  final String lessonTitle;
  final bool openLatestResults;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _quiz;
  bool _loading = true;
  String? _error;

  // Answers: { questionId -> selectedOptionId }
  final Map<String, String> _answers = {};
  bool _submitted = false;
  Map<String, dynamic>? _result;
  bool _submitting = false;

  /// Wall-clock deadline from the server ([expiresAt] on start). Timer keeps running while the app is closed.
  DateTime? _expiresAt;
  Timer? _timer;
  int _secondsLeft = 0;
  String? _sessionId;

  /// Timed quiz: user must read the warning and tap Begin before [startQuizSession] runs.
  bool _timedIntro = false;

  /// True while [startQuizSession] runs after the user taps Begin.
  bool _startingTimedSession = false;

  /// After "Try again", skip re-loading only the review screen from [openLatestResults].
  bool _ignoreOpenLatestResults = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadQuiz();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncSecondsFromExpiry();
    }
  }

  Future<void> _loadQuiz() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
      _sessionId = null;
      _expiresAt = null;
      _timedIntro = false;
    });
    try {
      final service = ref.read(lmsServiceProvider);
      final quiz = await service.getQuizForLesson(widget.lessonId);
      if (!mounted) return;

      if (quiz == null) {
        setState(() {
          _quiz = null;
          _loading = false;
        });
        return;
      }

      final rawQuestions = quiz['questions'];
      final hasQuestions = rawQuestions is List && rawQuestions.isNotEmpty;
      if (!hasQuestions) {
        setState(() {
          _quiz = quiz;
          _loading = false;
          _timedIntro = false;
          _secondsLeft = 0;
        });
        return;
      }

      final qid = quiz['id']?.toString() ?? '';
      final tl = (quiz['timeLimit'] as num?)?.toInt() ?? 0;

      /// Skip timed intro / session — show stored attempt results (lesson screen "Review answers").
      if (widget.openLatestResults && !_ignoreOpenLatestResults) {
        setState(() {
          _quiz = quiz;
          _loading = false;
          _timedIntro = false;
          _secondsLeft = 0;
        });
        await _hydrateLatestAttemptResult();
        return;
      }

      if (tl <= 0) {
        setState(() {
          _quiz = quiz;
          _loading = false;
          _secondsLeft = 0;
        });
        return;
      }

      final restored = await QuizProgressStorage.loadIfMatch(
        lessonId: widget.lessonId,
        enrollmentId: widget.enrollmentId,
        quizId: qid,
      );

      if (restored != null &&
          restored.sessionId.isNotEmpty &&
          restored.expiresAtIso.isNotEmpty) {
        final exp = DateTime.tryParse(restored.expiresAtIso);
        if (exp != null) {
          if (DateTime.now().isBefore(exp)) {
            setState(() {
              _quiz = quiz;
              _sessionId = restored.sessionId;
              _expiresAt = exp;
              _answers.clear();
              _answers.addAll(restored.answers);
              _loading = false;
              _timedIntro = false;
            });
            _syncSecondsFromExpiry();
            _startTimer();
            return;
          }
          setState(() {
            _quiz = quiz;
            _sessionId = restored.sessionId;
            _answers.clear();
            _answers.addAll(restored.answers);
            _expiresAt = exp;
            _loading = false;
            _timedIntro = false;
          });
          await QuizProgressStorage.clear();
          _syncSecondsFromExpiry();
          if (mounted && !_submitted && !_submitting) {
            await _submitQuiz();
          }
          return;
        }
      }

      setState(() {
        _quiz = quiz;
        _loading = false;
        _timedIntro = true;
        _secondsLeft = tl * 60;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _hydrateLatestAttemptResult() async {
    final quiz = _quiz;
    if (quiz == null || !mounted) return;
    final id = quiz['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final service = ref.read(lmsServiceProvider);
      final attempts = await service.getQuizAttempts(
        quizId: id,
        enrollmentId: widget.enrollmentId,
      );
      if (!mounted || attempts.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No quiz attempts found yet.')),
          );
        }
        return;
      }
      final latest = Map<String, dynamic>.from(attempts.first);
      final maxA = (quiz['maxAttempts'] as num?)?.toInt() ?? 3;
      final gradedRaw = latest['answers'];
      final gradedAnswers = <Map<String, dynamic>>[];
      if (gradedRaw is List) {
        for (final e in gradedRaw) {
          if (e is Map) gradedAnswers.add(Map<String, dynamic>.from(e));
        }
      }
      if (!mounted) return;
      setState(() {
        _result = {
          'score': latest['score'],
          'passed': latest['passed'],
          'passingScore': quiz['passingScore'] ?? 70,
          'attemptsRemaining': (maxA - attempts.length).clamp(0, maxA),
          'gradedAnswers': gradedAnswers,
        };
        _submitted = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception:', '').trim()),
        ),
      );
    }
  }

  Future<void> _beginTimedAttempt() async {
    final quiz = _quiz;
    if (quiz == null || _submitting) return;
    final qid = quiz['id']?.toString() ?? '';
    if (qid.isEmpty) return;

    setState(() => _startingTimedSession = true);
    try {
      final service = ref.read(lmsServiceProvider);
      final start = await service.startQuizSession(
        quizId: qid,
        enrollmentId: widget.enrollmentId,
      );
      final sessionId = start['sessionId']?.toString();
      final expiresIso = start['expiresAt']?.toString();
      if (sessionId == null ||
          sessionId.isEmpty ||
          expiresIso == null ||
          expiresIso.isEmpty) {
        throw Exception('Could not start timed session');
      }
      final exp = DateTime.parse(expiresIso);
      if (!mounted) return;
      setState(() {
        _sessionId = sessionId;
        _expiresAt = exp;
        _timedIntro = false;
        _startingTimedSession = false;
      });
      await QuizProgressStorage.save(
        lessonId: widget.lessonId,
        enrollmentId: widget.enrollmentId,
        quizId: qid,
        sessionId: sessionId,
        expiresAtIso: exp.toUtc().toIso8601String(),
        answers: {},
      );
      _syncSecondsFromExpiry();
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() => _startingTimedSession = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  void _syncSecondsFromExpiry() {
    final exp = _expiresAt;
    if (exp == null || _submitted) return;
    final left = exp.difference(DateTime.now()).inSeconds;
    final clamped = left < 0 ? 0 : left;
    if (!mounted) return;
    setState(() => _secondsLeft = clamped);
    if (clamped == 0 && !_submitted && !_submitting) {
      _submitQuiz();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncSecondsFromExpiry(),
    );
  }

  Future<void> _persistAnswers() async {
    final sid = _sessionId;
    final exp = _expiresAt;
    final quiz = _quiz;
    if (sid == null || exp == null || quiz == null) return;
    final qid = quiz['id']?.toString() ?? '';
    if (qid.isEmpty) return;
    await QuizProgressStorage.save(
      lessonId: widget.lessonId,
      enrollmentId: widget.enrollmentId,
      quizId: qid,
      sessionId: sid,
      expiresAtIso: exp.toUtc().toIso8601String(),
      answers: Map<String, String>.from(_answers),
    );
  }

  void _onAnswer(String qId, String optId) {
    setState(() => _answers[qId] = optId);
    _persistAnswers();
  }

  Future<void> _submitQuiz() async {
    if (_submitting || _submitted) return;
    setState(() => _submitting = true);
    final quiz = _quiz!;
    final questions = (quiz['questions'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final answers = questions.map((q) {
      final qId = q['id']?.toString() ?? '';
      final selectedId = _answers[qId] ?? '';
      return {'questionId': qId, 'selectedOptionId': selectedId};
    }).toList();

    try {
      final service = ref.read(lmsServiceProvider);
      final tl = (_quiz?['timeLimit'] as num?)?.toInt();
      final elapsed = tl != null && tl > 0 ? tl * 60 - _secondsLeft : null;
      final result = await service.submitQuiz(
        quizId: quiz['id']?.toString() ?? '',
        enrollmentId: widget.enrollmentId,
        answers: answers,
        timeTaken: elapsed,
        sessionId: _sessionId,
      );
      _timer?.cancel();
      await QuizProgressStorage.clear();
      if (!mounted) return;
      setState(() {
        _result = result;
        _submitted = true;
        _submitting = false;
      });
      ref.invalidate(enrollmentDetailProvider(widget.enrollmentId));
      ref.invalidate(myEnrollmentsProvider);
      final qid = quiz['id']?.toString() ?? '';
      if (qid.isNotEmpty) {
        ref.invalidate(
          quizAttemptsProvider((
            quizId: qid,
            enrollmentId: widget.enrollmentId,
          )),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  bool get _showTimerChip =>
      !_submitted &&
      _quiz != null &&
      _sessionId != null &&
      _expiresAt != null &&
      !_timedIntro &&
      _secondsLeft > 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.lessonTitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: const Color(0xFF1E293B),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE2E8F0)),
        ),
        actions: [
          if (_showTimerChip)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: _TimerChip(seconds: _secondsLeft)),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _loadQuiz, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (_quiz == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.quiz_outlined, size: 64, color: AppColors.goldFaint),
            const SizedBox(height: 16),
            const Text(
              'No quiz for this lesson',
              style: TextStyle(color: AppColors.textHint, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'This lesson does not have a quiz yet.',
              style: TextStyle(color: AppColors.textHint),
            ),
          ],
        ),
      );
    }

    final rawQuestions = _quiz!['questions'];
    final hasQuestions = rawQuestions is List && rawQuestions.isNotEmpty;

    if (_timedIntro) {
      final tl = (_quiz!['timeLimit'] as num?)?.toInt() ?? 0;
      return _TimedAssessmentIntro(
        timeLimitMinutes: tl,
        onBegin: _beginTimedAttempt,
        loading: _startingTimedSession,
      );
    }

    if (!hasQuestions) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.quiz_outlined, size: 64, color: AppColors.textHint),
              const SizedBox(height: 16),
              Text(
                'No questions in this quiz yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'In the admin portal, open this course → Parts & lessons, add or edit the quiz, '
                'then click Save (or add questions in Quiz Manager). After saving, pull to refresh in the app.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.45,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_submitted && _result != null) {
      return _ResultView(
        result: _result!,
        quiz: _quiz!,
        onRetry: () {
          setState(() {
            _ignoreOpenLatestResults = true;
            _submitted = false;
            _result = null;
            _answers.clear();
          });
          _loadQuiz();
        },
      );
    }
    return _QuizView(
      quiz: _quiz!,
      answers: _answers,
      onAnswer: _onAnswer,
      onSubmit: _submitQuiz,
      submitting: _submitting,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Timed assessment — warning before the server session starts
// ─────────────────────────────────────────────────────────────────────────────

class _TimedAssessmentIntro extends StatelessWidget {
  const _TimedAssessmentIntro({
    required this.timeLimitMinutes,
    required this.onBegin,
    required this.loading,
  });

  final int timeLimitMinutes;
  final VoidCallback onBegin;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Icon(Icons.warning_amber_rounded, size: 56, color: AppColors.warning),
          const SizedBox(height: 20),
          Text(
            'Before you start',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'This assessment is timed ($timeLimitMinutes min).',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDBA74)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Important',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 10),
                _bullet('The timer cannot be paused for any reason.'),
                _bullet(
                  'Closing the app, switching apps, or losing connection does not stop the timer.',
                ),
                _bullet(
                  'When time runs out, your answers will be submitted automatically and scored.',
                ),
                _bullet('Only tap Begin when you are ready to start.'),
              ],
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : onBegin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Begin assessment',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: loading ? null : () => Navigator.of(context).pop(),
            child: const Text('Go back'),
          ),
        ],
      ),
    );
  }

  static Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: TextStyle(
              color: AppColors.warning,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Quiz View (questions list)
// ─────────────────────────────────────────────────────────────────────────────

class _QuizView extends StatelessWidget {
  const _QuizView({
    required this.quiz,
    required this.answers,
    required this.onAnswer,
    required this.onSubmit,
    required this.submitting,
  });

  final Map<String, dynamic> quiz;
  final Map<String, String> answers;
  final void Function(String qId, String optId) onAnswer;
  final VoidCallback onSubmit;
  final bool submitting;

  @override
  Widget build(BuildContext context) {
    final questions = (quiz['questions'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final answered = answers.length;
    final total = questions.length;

    return Column(
      children: [
        LinearProgressIndicator(
          value: total > 0 ? answered / total : 0,
          backgroundColor: const Color(0xFFE2E8F0),
          valueColor: const AlwaysStoppedAnimation(Color(0xFF6366F1)),
          minHeight: 4,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$answered / $total answered',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              if (quiz['passingScore'] != null)
                Text(
                  'Pass: ${quiz['passingScore']}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            itemCount: questions.length,
            itemBuilder: (ctx, i) {
              final q = questions[i];
              final qId = q['id']?.toString() ?? '$i';
              final opts = (q['options'] as List? ?? [])
                  .cast<Map<String, dynamic>>();
              final selected = answers[qId];
              return _QuestionCard(
                index: i + 1,
                question: q['text']?.toString() ?? '',
                options: opts,
                selectedOptionId: selected,
                onSelect: (optId) => onAnswer(qId, optId),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x1A000000),
                blurRadius: 8,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: answered > 0 && !submitting ? onSubmit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        answered < total
                            ? 'Submit ($answered/$total answered)'
                            : 'Submit Quiz',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Question Card
// ─────────────────────────────────────────────────────────────────────────────

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.options,
    required this.selectedOptionId,
    required this.onSelect,
  });

  final int index;
  final String question;
  final List<Map<String, dynamic>> options;
  final String? selectedOptionId;
  final void Function(String optId) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: Color(0xFF6366F1),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    question,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...options.map((opt) {
              final optId = opt['id']?.toString() ?? '';
              final text = opt['text']?.toString() ?? '';
              final isSelected = selectedOptionId == optId;
              return GestureDetector(
                onTap: () => onSelect(optId),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFEEF2FF)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF6366F1)
                          : const Color(0xFFE2E8F0),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? const Color(0xFF6366F1)
                              : Colors.transparent,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF6366F1)
                                : const Color(0xFFCBD5E1),
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 12,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 14,
                            color: isSelected
                                ? const Color(0xFF4338CA)
                                : const Color(0xFF374151),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Result View
// ─────────────────────────────────────────────────────────────────────────────

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.result,
    required this.quiz,
    required this.onRetry,
  });

  final Map<String, dynamic> result;
  final Map<String, dynamic> quiz;
  final VoidCallback onRetry;

  static String? _optionTextById(Map<String, dynamic> question, String? optId) {
    if (optId == null || optId.isEmpty) return null;
    final opts = (question['options'] as List?) ?? [];
    for (final o in opts) {
      if (o is Map && o['id']?.toString() == optId) {
        return o['text']?.toString();
      }
    }
    return null;
  }

  static String? _correctOptionTextFromQuestion(Map<String, dynamic> question) {
    final opts = (question['options'] as List?) ?? [];
    for (final o in opts) {
      if (o is Map && o['isCorrect'] == true) {
        return o['text']?.toString();
      }
    }
    return null;
  }

  static Widget _answerLine({
    required IconData icon,
    required String label,
    required String value,
    required bool emphasize,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: emphasize ? const Color(0xFF059669) : const Color(0xFF64748B),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500,
                  color: emphasize
                      ? const Color(0xFF047857)
                      : const Color(0xFF334155),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = (result['score'] as num?)?.toInt() ?? 0;
    final passed = result['passed'] as bool? ?? false;
    final passingScore = (result['passingScore'] as num?)?.toInt() ?? 70;
    final attemptsLeft = (result['attemptsRemaining'] as num?)?.toInt() ?? 0;
    final gradedRaw = result['gradedAnswers'];
    final gradedAnswers = <Map<String, dynamic>>[];
    if (gradedRaw is List) {
      for (final e in gradedRaw) {
        if (e is Map) gradedAnswers.add(Map<String, dynamic>.from(e));
      }
    }
    final questions = (quiz['questions'] as List? ?? [])
        .cast<Map<String, dynamic>>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: passed
                    ? [const Color(0xFF10B981), const Color(0xFF059669)]
                    : [const Color(0xFFEF4444), const Color(0xFFDC2626)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color:
                      (passed
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444))
                          .withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Icon(
                  passed ? Icons.emoji_events : Icons.restart_alt,
                  size: 56,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                Text(
                  '$score%',
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  passed
                      ? '🎉 Congratulations! You passed!'
                      : 'Not quite there yet',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Passing score: $passingScore%',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (gradedAnswers.isNotEmpty) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Answer review',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your choices, correct answers, and explanations.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...gradedAnswers.asMap().entries.map((entry) {
              final ga = entry.value;
              final qId = ga['questionId']?.toString() ?? '';
              final correct = ga['correct'] as bool? ?? false;
              final explanation = ga['explanation']?.toString();
              final question = questions.firstWhere(
                (q) => q['id']?.toString() == qId,
                orElse: () => <String, dynamic>{},
              );
              final qText =
                  question['text']?.toString() ?? 'Question ${entry.key + 1}';
              final selId = ga['selectedOptionId']?.toString();
              final yourText =
                  ga['selectedOptionText']?.toString() ??
                  (question.isNotEmpty
                      ? _optionTextById(question, selId)
                      : null);
              final correctText =
                  ga['correctOptionText']?.toString() ??
                  (question.isNotEmpty
                      ? _correctOptionTextFromQuestion(question)
                      : null);
              final yourLabel = (yourText != null && yourText.isNotEmpty)
                  ? yourText
                  : (selId == null || selId.isEmpty
                        ? 'No answer selected'
                        : '—');
              final correctLabel =
                  (correctText != null && correctText.isNotEmpty)
                  ? correctText
                  : '—';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: correct
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: correct
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFFCA5A5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          correct ? Icons.check_circle : Icons.cancel,
                          color: correct
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            qText,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _ResultView._answerLine(
                      icon: Icons.person_outline_rounded,
                      label: 'Your answer',
                      value: yourLabel,
                      emphasize: false,
                    ),
                    const SizedBox(height: 6),
                    _ResultView._answerLine(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Correct answer',
                      value: correctLabel,
                      emphasize: true,
                    ),
                    if (explanation != null &&
                        explanation.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              explanation.trim(),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontStyle: FontStyle.italic,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
          ] else ...[
            Text(
              'Score recorded. Detailed review was not returned — pull to refresh and try again, or contact support.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
          ],

          if (!passed && attemptsLeft > 0) ...[
            Text(
              '$attemptsLeft attempt${attemptsLeft == 1 ? '' : 's'} remaining',
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onRetry,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Try Again',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ),
          ] else if (!passed) ...[
            const Text(
              'No attempts remaining.',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Back to Lesson'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Timer Chip
// ─────────────────────────────────────────────────────────────────────────────

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.seconds});
  final int seconds;

  @override
  Widget build(BuildContext context) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    final isUrgent = seconds <= 60;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isUrgent ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isUrgent ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 14,
            color: isUrgent ? Colors.red : const Color(0xFF64748B),
          ),
          const SizedBox(width: 4),
          Text(
            '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isUrgent ? Colors.red : const Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }
}
