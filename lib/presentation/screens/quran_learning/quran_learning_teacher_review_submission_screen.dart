import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';

/// Teacher rubric values (stored in API as these strings).
enum _TeacherEval { approved, needsRepetition, incorrect }

extension on _TeacherEval {
  String get apiValue => switch (this) {
    _TeacherEval.approved => 'approved',
    _TeacherEval.needsRepetition => 'needs_repetition',
    _TeacherEval.incorrect => 'incorrect',
  };

  String get label => switch (this) {
    _TeacherEval.approved => 'Approved',
    _TeacherEval.needsRepetition => 'Needs Repetition',
    _TeacherEval.incorrect => 'Incorrect',
  };

  IconData get icon => switch (this) {
    _TeacherEval.approved => Icons.check_circle_outline_rounded,
    _TeacherEval.needsRepetition => Icons.error_outline_rounded,
    _TeacherEval.incorrect => Icons.cancel_outlined,
  };
}

String? _mediaUrlFromNote(String? note) {
  final s = note?.trim() ?? '';
  if (s.isEmpty) return null;
  if (s.startsWith('http://') || s.startsWith('https://')) return s;
  return null;
}

String _contextLine(Map<String, dynamic> r) {
  final sn = (r['surahNumber'] as num?)?.toInt();
  final sa = (r['startAyah'] as num?)?.toInt();
  if (sn != null && sn >= 1 && sn <= 114 && sa != null) {
    return 'Surah $sn · Ayah $sa';
  }
  return r['taskTitle']?.toString() ?? '';
}

/// Full-screen review flow for a single submitted task (matches teacher Review Queue mockups).
class QuranLearningTeacherReviewSubmissionScreen
    extends ConsumerStatefulWidget {
  const QuranLearningTeacherReviewSubmissionScreen({
    super.key,
    required this.review,
  });

  final Map<String, dynamic> review;

  @override
  ConsumerState<QuranLearningTeacherReviewSubmissionScreen> createState() =>
      _QuranLearningTeacherReviewSubmissionScreenState();
}

class _QuranLearningTeacherReviewSubmissionScreenState
    extends ConsumerState<QuranLearningTeacherReviewSubmissionScreen> {
  final _feedbackCtrl = TextEditingController();
  final AudioPlayer _audio = AudioPlayer();
  _TeacherEval? _eval;
  double _score = 8;
  bool _audioLoading = false;
  bool _submitting = false;
  bool _audioReady = false;

  Map<String, dynamic> get _r => widget.review;

  bool get _isAyah {
    final sn = _r['surahNumber'];
    final n = sn is num ? sn.toInt() : int.tryParse(sn?.toString() ?? '');
    return n != null && n >= 1 && n <= 114;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_initAudio());
  }

  Future<void> _initAudio() async {
    final url = _mediaUrlFromNote(_r['studentNote']?.toString());
    if (url == null) return;
    setState(() => _audioLoading = true);
    try {
      await _audio.setUrl(url);
      if (!mounted) return;
      setState(() {
        _audioReady = true;
        _audioLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _audioReady = false;
        _audioLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    unawaited(_audio.dispose());
    super.dispose();
  }

  String _evalHint() {
    switch (_eval) {
      case _TeacherEval.approved:
        return 'Great work — student met expectations.';
      case _TeacherEval.needsRepetition:
        return 'Ask the student to practice this passage again.';
      case _TeacherEval.incorrect:
        return 'Provide clear correction in your feedback below.';
      case null:
        return 'Choose an evaluation to continue.';
    }
  }

  Color _evalAccentColor(BuildContext context) {
    final primary = context.primaryColor;
    switch (_eval) {
      case _TeacherEval.approved:
        return primary;
      case _TeacherEval.needsRepetition:
        return const Color(0xFFE65100);
      case _TeacherEval.incorrect:
        return AppColors.error;
      case null:
        return Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    }
  }

  Future<void> _submit() async {
    if (_eval == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select Approved, Needs Repetition, or Incorrect.'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final id = _r['id']?.toString() ?? '';
      await reviewQuranTaskCompletion(
        auth.dio,
        id,
        teacherNote: _feedbackCtrl.text.trim(),
        teacherEvaluation: _eval!.apiValue,
        teacherScore: _score.round(),
      );
      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Ayah? _pickAyah(List<Ayah> ayahs) {
    final target = (_r['startAyah'] as num?)?.toInt();
    if (target == null) return ayahs.isNotEmpty ? ayahs.first : null;
    for (final a in ayahs) {
      if (a.ayahNumberInSurah == target || a.ayahNumber == target) return a;
    }
    return ayahs.isNotEmpty ? ayahs.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final pageBg = context.backgroundColor;
    final onCard = context.textPrimary;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final primary = context.primaryColor;
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.12);
    final name = _r['studentName']?.toString() ?? 'Student';
    final photo = _r['studentProfilePhoto']?.toString().trim();
    final hasPhoto =
        photo != null &&
        photo.isNotEmpty &&
        (photo.startsWith('http://') || photo.startsWith('https://'));
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final surahId = (_r['surahNumber'] as num?)?.toInt() ?? 0;
    final mediaUrl = _mediaUrlFromNote(_r['studentNote']?.toString());

    final pendingBg = const Color(0xFFE3F2FD);
    final pendingFg = const Color(0xFF1565C0);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: onCard),
          onPressed: () => context.pop(false),
        ),
        title: Text(
          'Review Submission',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: onCard,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Card(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: primarySoft,
                    backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                    child: hasPhoto
                        ? null
                        : Text(
                            initial,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: primary,
                              fontSize: 18,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: onCard,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _contextLine(_r),
                          style: TextStyle(
                            fontSize: 13,
                            color: onCard.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: pendingBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: pendingFg,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Pending Review',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: pendingFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_isAyah && surahId >= 1 && surahId <= 114) ...[
              const SizedBox(height: 12),
              Consumer(
                builder: (context, ref, _) {
                  final async = ref.watch(ayahsBySurahProvider(surahId));
                  return async.when(
                    data: (ayahs) {
                      final ayah = _pickAyah(ayahs);
                      if (ayah == null) {
                        return const SizedBox.shrink();
                      }
                      return _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              ayah.textArabic,
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontSize: 22,
                                height: 1.6,
                                color: onCard,
                              ),
                            ),
                            if (ayah.textSimple != null &&
                                ayah.textSimple!.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                ayah.textSimple!,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.45,
                                  color: onCard.withValues(alpha: 0.72),
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                    loading: () => _Card(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: CircularProgressIndicator(color: primary),
                        ),
                      ),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  );
                },
              ),
            ] else if (!_isAyah) ...[
              const SizedBox(height: 12),
              _Card(
                child: Text(
                  _r['courseTitle']?.toString().trim().isNotEmpty == true
                      ? _r['courseTitle'].toString()
                      : (_r['taskTitle']?.toString() ?? 'Course submission'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: onCard,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (mediaUrl != null) ...[
              Text(
                "STUDENT'S RECORDING",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: onCard.withValues(alpha: 0.45),
                ),
              ),
              const SizedBox(height: 8),
              _Card(
                child: _audioLoading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : !_audioReady
                    ? Text(
                        'Recording could not be loaded.',
                        style: TextStyle(color: onCard.withValues(alpha: 0.6)),
                      )
                    : StreamBuilder<PlayerState>(
                        stream: _audio.playerStateStream,
                        builder: (context, snap) {
                          final playing = snap.data?.playing ?? false;
                          return Row(
                            children: [
                              Material(
                                color: primary.withValues(alpha: 0.15),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () async {
                                    if (playing) {
                                      await _audio.pause();
                                    } else {
                                      await _audio.play();
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Icon(
                                      playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: primary,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: StreamBuilder<Duration>(
                                  stream: _audio.positionStream,
                                  initialData: Duration.zero,
                                  builder: (context, posSnap) {
                                    final pos = posSnap.data ?? Duration.zero;
                                    final dur =
                                        _audio.duration ?? Duration.zero;
                                    final totalMs = dur.inMilliseconds > 0
                                        ? dur.inMilliseconds
                                        : 1;
                                    final frac = pos.inMilliseconds / totalMs;
                                    String fmt(Duration x) {
                                      final m = x.inMinutes;
                                      final s = x.inSeconds % 60;
                                      return '$m:${s.toString().padLeft(2, '0')}';
                                    }

                                    final timeLabel = dur > Duration.zero
                                        ? '${fmt(pos)} / ${fmt(dur)}'
                                        : fmt(pos);
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: frac.clamp(0.0, 1.0),
                                            minHeight: 6,
                                            backgroundColor: primary.withValues(
                                              alpha: 0.12,
                                            ),
                                            color: primary.withValues(
                                              alpha: 0.45,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            timeLabel,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: onCard.withValues(
                                                alpha: 0.55,
                                              ),
                                            ),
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
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Evaluation',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: onCard,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final e in _TeacherEval.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Material(
                        color: _eval == e
                            ? _evalAccentColor(context).withValues(alpha: 0.12)
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => setState(() => _eval = e),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _eval == e
                                    ? _evalAccentColor(context)
                                    : border,
                                width: _eval == e ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  e.icon,
                                  color: _eval == e
                                      ? _evalAccentColor(context)
                                      : onCard.withValues(alpha: 0.45),
                                  size: 22,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  e.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _eval == e
                                        ? _evalAccentColor(context)
                                        : onCard,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _evalHint(),
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: _evalAccentColor(context).withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Score',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: onCard,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_score.round()}/10',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: _score,
              min: 1,
              max: 10,
              divisions: 9,
              activeColor: primary,
              onChanged: (v) => setState(() => _score = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: onCard.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 8),
                Text(
                  'Feedback Comment',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: onCard,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _feedbackCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'Provide constructive feedback…',
                filled: true,
                fillColor: cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: primary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: isDark
                      ? AppColors.primaryDark
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Submit review',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = Theme.of(
      context,
    ).dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
