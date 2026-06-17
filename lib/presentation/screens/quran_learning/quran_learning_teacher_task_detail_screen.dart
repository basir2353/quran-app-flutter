import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Teacher view: full task metadata and each learner’s completion row.
class QuranLearningTeacherTaskDetailScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherTaskDetailScreen({
    super.key,
    required this.initialTask,
  });

  /// At least `id`; other fields from the list row paint immediately before refresh.
  final Map<String, dynamic> initialTask;

  @override
  ConsumerState<QuranLearningTeacherTaskDetailScreen> createState() =>
      _QuranLearningTeacherTaskDetailScreenState();
}

class _QuranLearningTeacherTaskDetailScreenState
    extends ConsumerState<QuranLearningTeacherTaskDetailScreen> {
  Map<String, dynamic>? _task;
  bool _loading = true;
  String? _error;

  String get _taskId => widget.initialTask['id']?.toString().trim() ?? '';

  @override
  void initState() {
    super.initState();
    _task = Map<String, dynamic>.from(widget.initialTask);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final id = _taskId;
    if (id.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Missing task id.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final row = await fetchQuranTeacherTaskDetail(auth.dio, id);
      if (!mounted) return;
      setState(() {
        _task = row;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      setState(() {
        _error = msg ?? 'Could not load task details.';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load task details.';
        _loading = false;
      });
    }
  }

  String _fmtIso(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return DateFormat.yMMMd().add_jm().format(d.toLocal());
  }

  String _statusLabel(String raw) {
    switch (raw.toLowerCase()) {
      case 'assigned':
        return 'Assigned';
      case 'submitted':
        return 'Submitted';
      case 'reviewed':
        return 'Reviewed';
      default:
        return raw;
    }
  }

  List<Color> _statusColors(String status) {
    switch (status.toLowerCase()) {
      case 'submitted':
        return [const Color(0xFFE3F2FD), const Color(0xFF1565C0)];
      case 'reviewed':
        return [const Color(0xFFE8F5E9), const Color(0xFF2E7D32)];
      case 'assigned':
      default:
        return [const Color(0xFFFFF8E1), const Color(0xFFF57F17)];
    }
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: context.textSecondary,
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: context.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppColors.goldFaint;
    final t = _task ?? widget.initialTask;

    final title = t['title']?.toString() ?? 'Task';
    final course = t['courseTitle']?.toString() ?? '';
    final type = t['taskType']?.toString() ?? 'custom';
    final pri = (t['priority']?.toString() ?? 'normal').toLowerCase();
    final sn = t['surahNumber'];
    final sa = t['startAyah'];
    final ea = t['endAyah'];
    final desc = t['description']?.toString().trim() ?? '';
    final due = t['dueAt']?.toString();
    final created = t['createdAt']?.toString();
    final overdue = t['isOverdue'] == true;
    final completionsRaw = t['completions'];
    final completions = completionsRaw is List
        ? completionsRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];

    final ayahLine = (sn != null)
        ? 'Surah $sn${(sa != null && ea != null) ? ' · Ayahs $sa–$ea' : ''}'
        : '';

    if (_taskId.isEmpty) {
      return Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: context.textPrimary,
          title: const Text('Task details'),
        ),
        body: Center(
          child: Text(
            'Invalid task link.',
            style: TextStyle(color: context.textSecondary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
        title: Text(
          'Task details',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            if (_loading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(
                  color: primary,
                  minHeight: 3,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.error,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Text(
              title,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: context.textPrimary,
              ),
            ),
            if (overdue) ...[
              const SizedBox(height: 8),
              Text(
                'Overdue',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.warning,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(context, 'Overview'),
                  if (course.isNotEmpty) _kv(context, 'Course', course),
                  _kv(context, 'Type', type),
                  if (pri == 'high') _kv(context, 'Priority', 'High'),
                  if (ayahLine.isNotEmpty)
                    _kv(context, 'Quran scope', ayahLine),
                  _kv(context, 'Due', _fmtIso(due)),
                  _kv(context, 'Created', _fmtIso(created)),
                  _kv(
                    context,
                    'Progress',
                    '${t['completionsCount'] ?? completions.length} students · '
                        '${t['assignedCount'] ?? '—'} assigned · '
                        '${t['submittedCount'] ?? '—'} submitted · '
                        '${t['reviewedCount'] ?? '—'} reviewed',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(context, 'Instructions'),
                  Text(
                    desc.isEmpty
                        ? 'No description was added for this task.'
                        : desc,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: desc.isEmpty
                          ? context.textSecondary
                          : context.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _sectionTitle(context, 'Students'),
            if (completions.isEmpty)
              Text(
                _loading
                    ? 'Loading student list…'
                    : 'No students were assigned to this task.',
                style: TextStyle(fontSize: 14, color: context.textSecondary),
              )
            else
              ...completions.map((c) {
                final st = (c['status']?.toString() ?? 'assigned')
                    .toLowerCase();
                final label = _statusLabel(st);
                final colors = _statusColors(st);
                final nameRaw = c['studentName']?.toString().trim() ?? '';
                final name = nameRaw.isNotEmpty ? nameRaw : 'Student';
                final email = c['studentEmail']?.toString().trim() ?? '';
                final note = c['studentNote']?.toString().trim() ?? '';
                final tNote = c['teacherNote']?.toString().trim() ?? '';
                final ev = c['teacherEvaluation']?.toString().trim() ?? '';
                final score = c['teacherScore'];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  if (email.isNotEmpty)
                                    Text(
                                      email,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors[0],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: colors[1],
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (note.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Student submission',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            note,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: context.textPrimary,
                            ),
                          ),
                        ],
                        if (tNote.isNotEmpty || ev.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Your feedback',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: context.textSecondary,
                            ),
                          ),
                          if (ev.isNotEmpty)
                            Text(
                              'Evaluation: $ev'
                              '${score is num ? ' · Score: ${score.toInt()}' : ''}',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textPrimary,
                              ),
                            ),
                          if (tNote.isNotEmpty)
                            SelectableText(
                              tNote,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: context.textPrimary,
                              ),
                            ),
                        ],
                        if (c['completedAt'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Submitted: ${_fmtIso(c['completedAt']?.toString())}',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ),
                        if (c['reviewedAt'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Reviewed: ${_fmtIso(c['reviewedAt']?.toString())}',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
              label: const Text('Back to tasks'),
            ),
          ],
        ),
      ),
    );
  }
}
