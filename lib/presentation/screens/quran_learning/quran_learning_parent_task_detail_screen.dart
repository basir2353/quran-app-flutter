import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Resolves [task] `studentNote` to a playable URL (upload path, pasted link, or relative).
String? parentTaskRecordingSource(Map<String, dynamic> task) {
  final note = task['studentNote']?.toString().trim();
  if (note == null || note.isEmpty) return null;
  if (note.startsWith('http://') || note.startsWith('https://')) return note;
  if (note.startsWith('/')) return note;
  if (note.contains('quran-learning/student-recordings')) {
    return note.startsWith('/') ? note : '/$note';
  }
  return null;
}

String _parentTaskStatusLabel(Map<String, dynamic> task) {
  final status = (task['status']?.toString() ?? '').toLowerCase();
  switch (status) {
    case 'submitted':
      return 'Awaiting teacher review';
    case 'reviewed':
      return 'Reviewed';
    case 'assigned':
      return 'In progress';
    default:
      return status.isEmpty ? '—' : status;
  }
}

/// Read-only task detail for parents: assignment info and student recording playback.
class QuranLearningParentTaskDetailScreen extends ConsumerStatefulWidget {
  const QuranLearningParentTaskDetailScreen({
    super.key,
    required this.childUserId,
    required this.task,
    this.studentDisplayName,
  });

  final String childUserId;
  final Map<String, dynamic> task;
  final String? studentDisplayName;

  @override
  ConsumerState<QuranLearningParentTaskDetailScreen> createState() =>
      _QuranLearningParentTaskDetailScreenState();
}

class _QuranLearningParentTaskDetailScreenState
    extends ConsumerState<QuranLearningParentTaskDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final title = t['title']?.toString().trim().isNotEmpty == true
        ? t['title'].toString()
        : 'Memorization task';
    final course = t['courseTitle']?.toString() ?? '';
    final desc = t['description']?.toString() ?? '';
    final sn = t['surahNumber'];
    final start = t['startAyah'];
    final end = t['endAyah'];
    final rangeLine = (sn != null)
        ? 'Surah $sn · Ayahs ${start ?? '—'}–${end ?? '—'}'
        : null;

    final teacherNote = t['teacherNote']?.toString().trim();
    final evaluation = t['teacherEvaluation']?.toString().trim();
    final score = t['teacherScore'];
    final reviewedAt = t['reviewedAt']?.toString();

    final rawRecording = parentTaskRecordingSource(t);
    final resolvedRecording = rawRecording != null
        ? resolveImageUrl(rawRecording)
        : null;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onCard = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: const Text('Assignment'), elevation: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (widget.studentDisplayName != null &&
              widget.studentDisplayName!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.studentDisplayName!.trim(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: onCard.withValues(alpha: 0.65),
                ),
              ),
            ),
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: onCard,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _parentTaskStatusLabel(t),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          if (course.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              course,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: onCard.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (rangeLine != null) ...[
            const SizedBox(height: 8),
            Text(
              rangeLine,
              style: TextStyle(
                fontSize: 14,
                color: onCard.withValues(alpha: 0.6),
              ),
            ),
          ],
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              desc,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: onCard.withValues(alpha: 0.88),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            "Student's recording",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: onCard,
            ),
          ),
          const SizedBox(height: 10),
          if (resolvedRecording != null && resolvedRecording.isNotEmpty)
            _ParentRecordingPlayback(
              audioUrl: resolvedRecording,
              primary: primary,
              onCard: onCard,
              isDark: isDark,
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? onCard.withValues(alpha: 0.06)
                    : AppColors.bgBase,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: onCard.withValues(alpha: isDark ? 0.14 : 0.1),
                ),
              ),
              child: Text(
                'No recording submitted yet for this assignment.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: onCard.withValues(alpha: 0.65),
                ),
              ),
            ),
          if (teacherNote != null && teacherNote.isNotEmpty) ...[
            const SizedBox(height: 28),
            Text(
              'Teacher feedback',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: onCard,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              teacherNote,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: onCard.withValues(alpha: 0.88),
              ),
            ),
          ],
          if (evaluation != null && evaluation.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Evaluation: $evaluation',
              style: TextStyle(
                fontSize: 14,
                color: onCard.withValues(alpha: 0.75),
              ),
            ),
          ],
          if (score != null) ...[
            const SizedBox(height: 8),
            Text(
              'Score: $score',
              style: TextStyle(
                fontSize: 14,
                color: onCard.withValues(alpha: 0.75),
              ),
            ),
          ],
          if (reviewedAt != null && reviewedAt.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Reviewed: $reviewedAt',
              style: TextStyle(
                fontSize: 13,
                color: onCard.withValues(alpha: 0.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ParentRecordingPlayback extends ConsumerStatefulWidget {
  const _ParentRecordingPlayback({
    required this.audioUrl,
    required this.primary,
    required this.onCard,
    required this.isDark,
  });

  final String audioUrl;
  final Color primary;
  final Color onCard;
  final bool isDark;

  @override
  ConsumerState<_ParentRecordingPlayback> createState() =>
      _ParentRecordingPlaybackState();
}

class _ParentRecordingPlaybackState
    extends ConsumerState<_ParentRecordingPlayback> {
  late final AudioPlayer _player = AudioPlayer();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_ensureAuthAndBind());
  }

  Future<void> _ensureAuthAndBind() async {
    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.ensureAuthTokenOnDio();
    await _bind();
  }

  Future<void> _bind() async {
    final url = widget.audioUrl.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _player.stop();
      await _player.setUrl(url);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load this recording.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cream = widget.isDark
        ? widget.onCard.withValues(alpha: 0.06)
        : AppColors.bgBase;
    final border = widget.onCard.withValues(alpha: widget.isDark ? 0.14 : 0.1);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: _loading
          ? Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: widget.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Loading audio…',
                    style: TextStyle(
                      color: widget.onCard.withValues(alpha: 0.7),
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            )
          : _error != null
          ? Text(
              _error!,
              style: TextStyle(color: AppColors.error, fontSize: 14),
            )
          : StreamBuilder<PlayerState>(
              stream: _player.playerStateStream,
              builder: (context, snap) {
                final playing = snap.data?.playing ?? false;
                return Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () async {
                        if (playing) {
                          await _player.pause();
                        } else {
                          await _player.play();
                        }
                      },
                      icon: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StreamBuilder<Duration?>(
                        stream: _player.positionStream,
                        builder: (context, posSnap) {
                          final pos = posSnap.data ?? Duration.zero;
                          final dur = _player.duration ?? Duration.zero;
                          final totalMs = dur.inMilliseconds;
                          final curMs = pos.inMilliseconds;
                          final frac = totalMs > 0
                              ? (curMs / totalMs).clamp(0.0, 1.0)
                              : 0.0;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 6,
                                  backgroundColor: widget.onCard.withValues(
                                    alpha: 0.08,
                                  ),
                                  color: widget.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${_fmt(pos)} / ${_fmt(dur)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: widget.onCard.withValues(alpha: 0.55),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$m:$s';
    }
    return '$m:$s';
  }
}
