import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

enum _ReviewStatus { approved, needsRepetition, rejected }

extension on _ReviewStatus {
  String get apiValue => switch (this) {
    _ReviewStatus.approved => 'approved',
    _ReviewStatus.needsRepetition => 'needs_repetition',
    _ReviewStatus.rejected => 'rejected',
  };

  String get label => switch (this) {
    _ReviewStatus.approved => 'Approved',
    _ReviewStatus.needsRepetition => 'Needs Repetition',
    _ReviewStatus.rejected => 'Rejected',
  };

  IconData get icon => switch (this) {
    _ReviewStatus.approved => Icons.check_circle_outline_rounded,
    _ReviewStatus.needsRepetition => Icons.refresh_rounded,
    _ReviewStatus.rejected => Icons.cancel_outlined,
  };

  Color accentColor(Color primary) => switch (this) {
    _ReviewStatus.approved => const Color(0xFF15803D),
    _ReviewStatus.needsRepetition => const Color(0xFFE65100),
    _ReviewStatus.rejected => AppColors.error,
  };
}

class QuranLearningTeacherLessonReviewScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherLessonReviewScreen({
    super.key,
    required this.submission,
  });

  final Map<String, dynamic> submission;

  @override
  ConsumerState<QuranLearningTeacherLessonReviewScreen> createState() =>
      _ScreenState();
}

class _ScreenState
    extends ConsumerState<QuranLearningTeacherLessonReviewScreen> {
  final _noteCtrl = TextEditingController();
  final AudioPlayer _player = AudioPlayer();
  _ReviewStatus? _status;
  double _score = 8;
  bool _submitting = false;
  bool _audioLoading = false;
  bool _audioReady = false;

  Map<String, dynamic> get _s => widget.submission;

  String get _verseKey => _s['verseKey']?.toString() ?? '';
  String get _audioUrl => _s['audioUrl']?.toString() ?? '';
  String get _studentName => _s['studentName']?.toString() ?? '';
  String get _lessonTitle =>
      (_s['lesson'] as Map?)?['title']?.toString() ?? 'Lesson';
  String get _courseTitle =>
      ((_s['lesson'] as Map?)?['course'] as Map?)?['title']?.toString() ?? '';

  bool get _isArabicLetter => _verseKey.startsWith('arabic_letter_');

  String get _displayTitle {
    if (!_isArabicLetter) return 'Verse $_verseKey';
    final parts = _verseKey.replaceFirst('arabic_letter_', '').split('_');
    if (parts.length >= 2) return 'Letter: ${parts.sublist(1).join(' ')}';
    return 'Arabic Letter Recitation';
  }

  String? get _arabicChar {
    if (!_isArabicLetter) return null;
    final parts = _verseKey.replaceFirst('arabic_letter_', '').split('_');
    if (parts.length < 2) return null;
    final name = parts.sublist(1).join(' ').toLowerCase();
    const nameToChar = {
      'alif': 'ا',
      'ba': 'ب',
      'ta': 'ت',
      'tha': 'ث',
      'jim': 'ج',
      'ha': 'ح',
      'kha': 'خ',
      'dal': 'د',
      'dhal': 'ذ',
      'ra': 'ر',
      'zay': 'ز',
      'sin': 'س',
      'shin': 'ش',
      'sad': 'ص',
      'dad': 'ض',
      'tah': 'ط',
      'dhah': 'ظ',
      'ayn': 'ع',
      'ghayn': 'غ',
      'fa': 'ف',
      'qaf': 'ق',
      'kaf': 'ك',
      'lam': 'ل',
      'mim': 'م',
      'nun': 'ن',
      'haa': 'ه',
      'waw': 'و',
      'ya': 'ي',
    };
    return nameToChar[name];
  }

  @override
  void initState() {
    super.initState();
    unawaited(_initAudio());
  }

  Future<void> _initAudio() async {
    if (_audioUrl.isEmpty) return;
    setState(() => _audioLoading = true);
    try {
      await _player.setUrl(_audioUrl);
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
    _noteCtrl.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  String _statusHint() => switch (_status) {
    _ReviewStatus.approved => 'Great work — student pronounced it correctly.',
    _ReviewStatus.needsRepetition =>
      'Ask the student to practice and re-record.',
    _ReviewStatus.rejected => 'Provide clear guidance in your feedback below.',
    null => 'Choose an evaluation to continue.',
  };

  Future<void> _submit() async {
    if (_status == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select an evaluation before submitting.'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await auth.dio.patch(
        '/api/lms/verse-submissions/${_s['id']}/review',
        data: {
          'status': _status!.apiValue,
          'teacherNote': _noteCtrl.text.trim().isEmpty
              ? null
              : _noteCtrl.text.trim(),
          'teacherScore': _score.round(),
        },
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

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final pageBg = context.backgroundColor;
    final onCard = context.textPrimary;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final primary = context.primaryColor;
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.12);
    final initial = _studentName.isNotEmpty
        ? _studentName[0].toUpperCase()
        : '?';
    final submittedAt = _s['createdAt']?.toString();
    final dt = submittedAt != null ? DateTime.tryParse(submittedAt) : null;
    final dateStr = dt != null
        ? '${dt.toLocal().day}/${dt.toLocal().month}/${dt.toLocal().year} at '
              '${dt.toLocal().hour.toString().padLeft(2, '0')}:'
              '${dt.toLocal().minute.toString().padLeft(2, '0')}'
        : '';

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
          'Review Recording',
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
            // ── Student info card ──
            _CardBox(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: primarySoft,
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: primary,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _studentName,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: onCard,
                          ),
                        ),
                        if (_courseTitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _courseTitle,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: onCard.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          _lessonTitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: onCard.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3F2FD),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: Color(0xFF1565C0),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Pending',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1565C0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Submission info ──
            _CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color:
                              (_isArabicLetter
                                      ? const Color(0xFF6B4D3A)
                                      : const Color(0xFF6A1B9A))
                                  .withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isArabicLetter
                              ? Icons.sort_by_alpha_rounded
                              : Icons.menu_book_rounded,
                          size: 20,
                          color: _isArabicLetter
                              ? const Color(0xFF6B4D3A)
                              : const Color(0xFF6A1B9A),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _displayTitle,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: onCard,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_arabicChar != null) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5EDE4),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(
                              0xFF6B4D3A,
                            ).withValues(alpha: 0.2),
                            width: 2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _arabicChar!,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Amiri',
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (dateStr.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: onCard.withValues(alpha: 0.45),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Submitted $dateStr',
                          style: TextStyle(
                            fontSize: 12,
                            color: onCard.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Audio player ──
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
            _CardBox(
              child: _audioLoading
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : !_audioReady && _audioUrl.isNotEmpty
                  ? Text(
                      'Recording could not be loaded.',
                      style: TextStyle(color: onCard.withValues(alpha: 0.6)),
                    )
                  : _audioUrl.isEmpty
                  ? Text(
                      'No recording available.',
                      style: TextStyle(color: onCard.withValues(alpha: 0.6)),
                    )
                  : StreamBuilder<PlayerState>(
                      stream: _player.playerStateStream,
                      builder: (context, snap) {
                        final playing = snap.data?.playing ?? false;
                        return Column(
                          children: [
                            Row(
                              children: [
                                Material(
                                  color: primary.withValues(alpha: 0.15),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () async {
                                      if (playing) {
                                        await _player.pause();
                                      } else {
                                        if (_player.processingState ==
                                            ProcessingState.completed) {
                                          await _player.seek(Duration.zero);
                                        }
                                        await _player.play();
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Icon(
                                        playing
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: primary,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: StreamBuilder<Duration>(
                                    stream: _player.positionStream,
                                    initialData: Duration.zero,
                                    builder: (context, posSnap) {
                                      final pos = posSnap.data ?? Duration.zero;
                                      final dur =
                                          _player.duration ?? Duration.zero;
                                      final totalMs = dur.inMilliseconds > 0
                                          ? dur.inMilliseconds
                                          : 1;
                                      final frac = pos.inMilliseconds / totalMs;
                                      String fmt(Duration x) {
                                        final m = x.inMinutes;
                                        final s = x.inSeconds % 60;
                                        return '$m:${s.toString().padLeft(2, '0')}';
                                      }

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            playing
                                                ? 'Playing…'
                                                : 'Tap to play student\'s recording',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: onCard,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: frac.clamp(0.0, 1.0),
                                              minHeight: 6,
                                              backgroundColor: primary
                                                  .withValues(alpha: 0.12),
                                              color: primary.withValues(
                                                alpha: 0.65,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${fmt(pos)} / ${fmt(dur)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: onCard.withValues(
                                                alpha: 0.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
            ),
            const SizedBox(height: 20),

            // ── Evaluation ──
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
                for (final e in _ReviewStatus.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Material(
                        color: _status == e
                            ? e.accentColor(primary).withValues(alpha: 0.12)
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => setState(() => _status = e),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _status == e
                                    ? e.accentColor(primary)
                                    : border,
                                width: _status == e ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  e.icon,
                                  color: _status == e
                                      ? e.accentColor(primary)
                                      : onCard.withValues(alpha: 0.45),
                                  size: 24,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  e.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _status == e
                                        ? e.accentColor(primary)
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
              _statusHint(),
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: _status != null
                    ? _status!.accentColor(primary).withValues(alpha: 0.9)
                    : onCard.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 20),

            // ── Score slider ──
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

            // ── Feedback ──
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
              controller: _noteCtrl,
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

            // ── Submit button ──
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
                        'Submit Review',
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

class _CardBox extends StatelessWidget {
  const _CardBox({required this.child});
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
