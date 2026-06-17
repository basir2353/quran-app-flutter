import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/network/auth_api_config.dart';
import '../providers/lms_providers.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Course-level exam (admin Step 3). Unlocked when all other lessons are completed (unless admin disables).
class CourseExamScreen extends ConsumerStatefulWidget {
  const CourseExamScreen({
    super.key,
    required this.enrollmentId,
    required this.examId,
  });

  final String enrollmentId;
  final String examId;

  @override
  ConsumerState<CourseExamScreen> createState() => _CourseExamScreenState();
}

class _CourseExamScreenState extends ConsumerState<CourseExamScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _payload;
  final Map<String, String> _selectedOption = {};
  final Map<String, TextEditingController> _textControllers = {};

  @override
  void dispose() {
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _resolveMedia(String? url) {
    if (url == null || url.isEmpty) return '';
    final u = url.trim();
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = AuthApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = ref.read(lmsServiceProvider);
      final data = await service.getCourseExamForTake(
        examId: widget.examId,
        enrollmentId: widget.enrollmentId,
      );
      if (!mounted) return;
      final questions = (data['questions'] as List?) ?? [];
      for (final q in questions) {
        final m = q as Map<String, dynamic>;
        if (m['type']?.toString() == 'text') {
          final id = m['id']?.toString() ?? '';
          _textControllers[id] = TextEditingController();
        }
      }
      setState(() {
        _payload = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final payload = _payload;
    if (payload == null) return;
    final questions = (payload['questions'] as List?) ?? [];
    final answers = <Map<String, dynamic>>[];
    for (final q in questions) {
      final m = Map<String, dynamic>.from(q as Map);
      final id = m['id']?.toString() ?? '';
      final type = m['type']?.toString() ?? 'mcq';
      if (type == 'text') {
        answers.add({
          'questionId': id,
          'textAnswer': _textControllers[id]?.text ?? '',
        });
      } else {
        answers.add({
          'questionId': id,
          'selectedOptionId': _selectedOption[id] ?? '',
        });
      }
    }
    try {
      final service = ref.read(lmsServiceProvider);
      final result = await service.submitCourseExam(
        examId: widget.examId,
        enrollmentId: widget.enrollmentId,
        answers: answers,
      );
      if (!mounted) return;
      ref.invalidate(enrollmentDetailProvider(widget.enrollmentId));
      ref.invalidate(myEnrollmentsProvider);
      ref.invalidate(myCertificatesProvider);
      ref.read(enrollmentDetailProvider(widget.enrollmentId)).whenData((enr) {
        final cid = enr['courseId']?.toString();
        if (cid != null && cid.isNotEmpty) {
          ref.invalidate(courseDetailProvider(cid));
        }
      });
      final score = (result['score'] as num?)?.toInt() ?? 0;
      final passed = result['passed'] == true;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(passed ? 'Passed' : 'Results'),
          content: Text(
            passed
                ? 'You passed with $score%.\n\nIf this course offers a certificate and you have completed all lessons (and any other required exams), it will appear under E-Learning → Certificates.'
                : 'Score: $score%. Keep practicing and try again if attempts remain.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.pop();
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _openUrl(String url) async {
    final u = Uri.tryParse(url);
    if (u == null) return;
    if (await canLaunchUrl(u)) {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Course exam',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: const Color(0xFF1E293B),
        elevation: 0,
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
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    final payload = _payload!;
    final locked = payload['locked'] == true;
    final exam = Map<String, dynamic>.from(payload['exam'] as Map? ?? {});
    final title = exam['title']?.toString() ?? 'Exam';
    if (locked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 56, color: AppColors.textHint),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Complete all lessons in this course first. This exam unlocks when every lesson is marked complete.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), height: 1.4),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => context.pop(),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      );
    }

    final questions = (payload['questions'] as List?) ?? [];
    final attemptsLeft = (exam['attemptsRemaining'] as num?)?.toInt() ?? 0;
    if (attemptsLeft <= 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('No attempts remaining for this exam.'),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Attempts left: $attemptsLeft',
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < questions.length; i++)
            _QuestionCard(
              index: i + 1,
              question: Map<String, dynamic>.from(questions[i] as Map),
              selectedOptionId: _selectedOption,
              textControllers: _textControllers,
              resolveMedia: _resolveMedia,
              onOpenUrl: _openUrl,
              onSelectOption: (qid, oid) {
                setState(() => _selectedOption[qid] = oid);
              },
            ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'Submit exam',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.selectedOptionId,
    required this.textControllers,
    required this.resolveMedia,
    required this.onOpenUrl,
    required this.onSelectOption,
  });

  final int index;
  final Map<String, dynamic> question;
  final Map<String, String> selectedOptionId;
  final Map<String, TextEditingController> textControllers;
  final String Function(String?) resolveMedia;
  final void Function(String url) onOpenUrl;
  final void Function(String questionId, String optionId) onSelectOption;

  @override
  Widget build(BuildContext context) {
    final qId = question['id']?.toString() ?? '';
    final type = question['type']?.toString() ?? 'mcq';
    final text = question['text']?.toString() ?? '';
    final mediaUrl = question['mediaUrl']?.toString();
    final opts = (question['options'] as List?) ?? [];
    final resolved = resolveMedia(mediaUrl);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFEEF2FF),
                child: Text(
                  '$index',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF6366F1),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (resolved.isNotEmpty &&
              ['image', 'video', 'pdf', 'audio'].contains(type)) ...[
            const SizedBox(height: 12),
            if (type == 'image')
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  resolved,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('Could not load image'),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: () => onOpenUrl(resolved),
                icon: Icon(_iconForType(type)),
                label: Text(_labelForType(type)),
              ),
          ],
          const SizedBox(height: 12),
          if (type == 'text')
            TextField(
              controller: textControllers[qId],
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Your answer',
                border: OutlineInputBorder(),
              ),
            )
          else
            ...opts.map((o) {
              final om = Map<String, dynamic>.from(o as Map);
              final oid = om['id']?.toString() ?? '';
              final label = om['text']?.toString() ?? '';
              final sel = selectedOptionId[qId] == oid;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => onSelectOption(qId, oid),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: sel
                          ? const Color(0xFFEEF2FF)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: sel
                            ? const Color(0xFF6366F1)
                            : const Color(0xFFE2E8F0),
                        width: sel ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: sel
                            ? const Color(0xFF4338CA)
                            : const Color(0xFF374151),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  IconData _iconForType(String t) {
    return switch (t) {
      'video' => Icons.play_circle_outline,
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.audiotrack_outlined,
      _ => Icons.link,
    };
  }

  String _labelForType(String t) {
    return switch (t) {
      'video' => 'Open video',
      'pdf' => 'Open PDF',
      'audio' => 'Open audio',
      _ => 'Open',
    };
  }
}
