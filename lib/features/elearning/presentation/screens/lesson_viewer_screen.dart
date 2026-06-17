import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:chewie/chewie.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:quran_app/core/network/api_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/core/network/auth_api_config.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';
import '../providers/lms_providers.dart';

/// Quiz card actions: latest score from API + Take quiz / Review answers / Retake.
Widget _buildQuizLessonFooter(
  BuildContext context,
  WidgetRef ref, {
  required void Function({required bool openLatestResults}) pushQuiz,
  required Map<String, dynamic>? quiz,
  required bool canTakeQuiz,
  required String lid,
  required String enrollmentId,
}) {
  if (!canTakeQuiz) return const SizedBox.shrink();

  final qid = quiz?['id']?.toString() ?? '';
  if (quiz == null || qid.isEmpty) {
    return Column(
      children: [
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => pushQuiz(openLatestResults: false),
            icon: const Icon(Icons.play_circle_outline, size: 18),
            label: const Text('Take Quiz'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF27AE60),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  final eid = enrollmentId.trim();
  final async = ref.watch(
    quizAttemptsProvider((quizId: qid, enrollmentId: eid)),
  );

  return async.when(
    loading: () => const Padding(
      padding: EdgeInsets.only(top: 18),
      child: LinearProgressIndicator(minHeight: 2, color: Color(0xFF27AE60)),
    ),
    error: (_, _) => Column(
      children: [
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => pushQuiz(openLatestResults: false),
            icon: const Icon(Icons.play_circle_outline, size: 18),
            label: const Text('Take Quiz'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF27AE60),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    ),
    data: (attempts) {
      if (attempts.isEmpty) {
        return Column(
          children: [
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => pushQuiz(openLatestResults: false),
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('Take Quiz'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27AE60),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        );
      }

      final latest = attempts.first;
      final score = (latest['score'] as num?)?.toInt() ?? 0;
      final passed = latest['passed'] == true;
      final maxA = (quiz['maxAttempts'] as num?)?.toInt() ?? 3;
      final used = attempts.length;
      final left = (maxA - used).clamp(0, maxA);
      final canRetake = left > 0;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF27AE60).withValues(alpha: 0.28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      passed
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      size: 22,
                      color: passed
                          ? const Color(0xFF27AE60)
                          : const Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Your result: $score% · ${passed ? 'Passed' : 'Not passed'}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$used of $maxA attempt${maxA == 1 ? '' : 's'} used'
                  '${canRetake ? ' · $left left' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => pushQuiz(openLatestResults: true),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Review answers'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF166534),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (canRetake) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => pushQuiz(openLatestResults: false),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retake'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF27AE60),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    },
  );
}

class LessonViewerScreen extends ConsumerStatefulWidget {
  const LessonViewerScreen({
    super.key,
    required this.enrollmentId,
    required this.lessonId,
  });
  final String enrollmentId;
  final String lessonId;

  @override
  ConsumerState<LessonViewerScreen> createState() => _LessonViewerScreenState();
}

class _LessonViewerScreenState extends ConsumerState<LessonViewerScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enrollmentAsync = ref.watch(
      enrollmentDetailProvider(widget.enrollmentId),
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Lesson',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: enrollmentAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 56,
                color: AppColors.primary.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 12),
              Text(e.toString(), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => ref.invalidate(
                  enrollmentDetailProvider(widget.enrollmentId),
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        data: (enrollment) {
          final course = enrollment['course'] as Map<String, dynamic>? ?? {};
          final lessonsRaw = (course['lessons'] as List?)
              ?.cast<Map<String, dynamic>>()
              .toList();
          final lessons = lessonsRaw != null
              ? (List<Map<String, dynamic>>.from(lessonsRaw)..sort(
                  (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
                    (b['order'] as num?)?.toInt() ?? 0,
                  ),
                ))
              : null;
          final lesson = lessons?.firstWhereOrNull(
            (l) => l['id']?.toString() == widget.lessonId,
          );
          if (lesson == null) {
            return Center(
              child: Text(
                'Lesson not found.',
                style: TextStyle(color: context.textSecondary),
              ),
            );
          }

          final completedIds = List<String>.from(
            (enrollment['completedLessonIds'] as List?) ?? [],
          );
          final currentIdx = lessons?.indexWhere(
            (l) => l['id']?.toString() == widget.lessonId,
          );
          final prevLesson = currentIdx != null && currentIdx > 0
              ? lessons![currentIdx - 1]
              : null;
          final nextLessonItem =
              currentIdx != null &&
                  lessons != null &&
                  currentIdx < lessons.length - 1
              ? lessons[currentIdx + 1]
              : null;

          final courseId =
              enrollment['courseId']?.toString() ??
              course['id']?.toString() ??
              '';

          return _LessonContent(
            enrollmentId: widget.enrollmentId,
            courseId: courseId,
            lesson: lesson,
            completedIds: completedIds,
            lessonIndex: currentIdx ?? 0,
            totalLessons: lessons?.length ?? 0,
            prevLesson: prevLesson,
            nextLesson: nextLessonItem,
            onComplete: () {
              ref.invalidate(enrollmentDetailProvider(widget.enrollmentId));
              ref.invalidate(myEnrollmentsProvider);
            },
            audioPlayer: _audioPlayer,
          );
        },
      ),
    );
  }
}

// ─── Lesson Content ──────────────────────────────────────────────────────────

class _LessonContent extends ConsumerStatefulWidget {
  const _LessonContent({
    required this.enrollmentId,
    required this.courseId,
    required this.lesson,
    required this.completedIds,
    required this.lessonIndex,
    required this.totalLessons,
    this.prevLesson,
    this.nextLesson,
    required this.onComplete,
    required this.audioPlayer,
  });
  final String enrollmentId;
  final String courseId;
  final Map<String, dynamic> lesson;
  final List<String> completedIds;
  final int lessonIndex;
  final int totalLessons;
  final Map<String, dynamic>? prevLesson;
  final Map<String, dynamic>? nextLesson;
  final VoidCallback onComplete;
  final AudioPlayer audioPlayer;

  @override
  ConsumerState<_LessonContent> createState() => _LessonContentState();
}

class _LessonContentState extends ConsumerState<_LessonContent> {
  bool _markingComplete = false;

  bool get _isCompleted =>
      widget.completedIds.contains(widget.lesson['id']?.toString());

  Future<void> _markComplete() async {
    if (_isCompleted || _markingComplete) return;
    setState(() => _markingComplete = true);

    // Call service directly to avoid autoDispose race condition
    try {
      final service = ref.read(lmsServiceProvider);
      final updatedEnrollment = await service.completeLesson(
        enrollmentId: widget.enrollmentId,
        lessonId: widget.lesson['id']?.toString() ?? '',
      );
      if (!mounted) return;
      setState(() => _markingComplete = false);

      // Invalidate providers to refresh progress + course exams lock on course page
      ref.invalidate(enrollmentDetailProvider(widget.enrollmentId));
      ref.invalidate(myEnrollmentsProvider);
      if (widget.courseId.isNotEmpty) {
        ref.invalidate(courseDetailProvider(widget.courseId));
      }

      // Check if course is now 100% complete
      final newProgress = (updatedEnrollment['progress'] as num?)?.toInt() ?? 0;
      final status = updatedEnrollment['status']?.toString() ?? '';

      if (newProgress >= 100 || status == 'completed') {
        // Refresh certificates
        ref.invalidate(myCertificatesProvider);
        if (mounted) {
          _showCongratulationsDialog();
        }
      } else {
        widget.onComplete();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lesson complete! Progress: $newProgress%'),
            backgroundColor: const Color(0xFF27AE60),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _markingComplete = false);
      final msg = e.toString().replaceAll('Exception:', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _showCongratulationsDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFD4AC0D).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                size: 40,
                color: Color(0xFFD4AC0D),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Congratulations!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'You have completed this course! Your certificate is now available in the Certificates tab.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                widget.onComplete();
                ref.invalidate(myCertificatesProvider);
                // Navigate to E-Learning Certificates tab so the new certificate is visible
                context.go('/e-learning?tab=certificates');
              },
              icon: const Icon(Icons.workspace_premium_rounded),
              label: const Text(
                'View Certificate',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onComplete();
              context.pop();
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _navigateToLesson(Map<String, dynamic> lesson) {
    final lessonId = lesson['id']?.toString() ?? '';
    context.pushReplacement(
      '/e-learning/enrollment/${widget.enrollmentId}/lesson/$lessonId',
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.lesson['type']?.toString() ?? 'video';
    final title = widget.lesson['title']?.toString() ?? 'Lesson';
    final rawContentUrl = widget.lesson['contentUrl']?.toString();
    final contentUrl = resolveImageUrl(rawContentUrl) ?? rawContentUrl;
    final duration = widget.lesson['duration']?.toString();

    final isQuranType = const {
      'quran_verses',
      'quran_audio',
      'quran_content',
      'memorization',
    }.contains(type);
    final (typeColor, typeIcon) = switch (type) {
      'pdf' => (const Color(0xFFE74C3C), Icons.picture_as_pdf_outlined),
      'audio' => (const Color(0xFF9B59B6), Icons.headphones_rounded),
      'image' => (const Color(0xFF16A085), Icons.image_outlined),
      'quiz' => (const Color(0xFF27AE60), Icons.quiz_outlined),
      'text' => (const Color(0xFF6B4D3A), Icons.article_outlined),
      'quran_verses' ||
      'quran_content' => (const Color(0xFF1B5E20), Icons.menu_book_rounded),
      'quran_audio' => (const Color(0xFF4A148C), Icons.headphones_rounded),
      'memorization' => (const Color(0xFFE65100), Icons.psychology_rounded),
      _ => (const Color(0xFF2980B9), Icons.play_circle_outline_rounded),
    };

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Lesson position
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(typeIcon, size: 14, color: typeColor),
                      const SizedBox(width: 6),
                      Text(
                        'Lesson ${widget.lessonIndex + 1} of ${widget.totalLessons}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: typeColor,
                        ),
                      ),
                      if (duration != null && duration.isNotEmpty) ...[
                        Text(
                          '  •  ',
                          style: TextStyle(fontSize: 12, color: typeColor),
                        ),
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: typeColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          duration,
                          style: TextStyle(fontSize: 12, color: typeColor),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Title
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 24),

                // Content by type
                if (isQuranType)
                  _QuranLessonContent(
                    contentUrl: rawContentUrl,
                    lessonType: type,
                    audioPlayer: widget.audioPlayer,
                    lessonId: widget.lesson['id']?.toString() ?? '',
                  )
                else
                  switch (type) {
                    'video' => _VideoContent(url: contentUrl),
                    'pdf' => _PdfContent(url: contentUrl, fileNameHint: title),
                    'audio' => _AudioContent(
                      url: contentUrl,
                      audioPlayer: widget.audioPlayer,
                    ),
                    'image' => _ImageContent(url: contentUrl),
                    'quiz' => _QuizContent(
                      lessonId: widget.lesson['id']?.toString(),
                      enrollmentId: widget.enrollmentId,
                      lessonTitle: title,
                    ),
                    'text' => _TextLessonContent(
                      body: widget.lesson['description']?.toString() ?? '',
                    ),
                    _ => _GenericContent(
                      label: 'Open content',
                      url: contentUrl,
                    ),
                  },

                const SizedBox(height: 28),

                // Mark complete / completed
                if (!_isCompleted)
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _markingComplete ? null : _markComplete,
                      icon: _markingComplete
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        _markingComplete ? 'Updating...' : 'Mark as Complete',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF27AE60).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF27AE60).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF27AE60),
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Completed',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF27AE60),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Navigation bar (prev / next)
        _LessonNavBar(
          prevLesson: widget.prevLesson,
          nextLesson: widget.nextLesson,
          onPrev: widget.prevLesson != null
              ? () => _navigateToLesson(widget.prevLesson!)
              : null,
          onNext: widget.nextLesson != null
              ? () => _navigateToLesson(widget.nextLesson!)
              : null,
        ),
      ],
    );
  }
}

// ─── Lesson Nav Bar ──────────────────────────────────────────────────────────

class _LessonNavBar extends StatelessWidget {
  const _LessonNavBar({
    this.prevLesson,
    this.nextLesson,
    this.onPrev,
    this.onNext,
  });
  final Map<String, dynamic>? prevLesson;
  final Map<String, dynamic>? nextLesson;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(
          top: BorderSide(color: AppColors.primary.withValues(alpha: 0.1)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (onPrev != null)
              Expanded(
                child: TextButton.icon(
                  onPressed: onPrev,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(
                    prevLesson?['title']?.toString() ?? 'Previous',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                  ),
                ),
              )
            else
              const Spacer(),
            if (onNext != null)
              Expanded(
                child: TextButton(
                  onPressed: onNext,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Text(
                          nextLesson?['title']?.toString() ?? 'Next',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              )
            else
              const Spacer(),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CONTENT WIDGETS
// ═══════════════════════════════════════════════════════════════════════════════

class _VideoContent extends StatefulWidget {
  const _VideoContent({this.url});
  final String? url;

  @override
  State<_VideoContent> createState() => _VideoContentState();
}

class _VideoContentState extends State<_VideoContent> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final raw = widget.url;
    if (raw == null || raw.isEmpty) return;
    final resolved = resolveImageUrl(raw) ?? raw;
    final uri = Uri.tryParse(resolved);
    if (uri == null) {
      if (mounted) setState(() => _error = 'Invalid video URL');
      return;
    }
    try {
      final v = VideoPlayerController.networkUrl(uri);
      await v.initialize();
      if (!mounted) {
        await v.dispose();
        return;
      }
      final ar = v.value.aspectRatio;
      _video = v;
      _chewie = ChewieController(
        videoPlayerController: v,
        autoPlay: false,
        looping: false,
        aspectRatio: ar > 0 ? ar : 16 / 9,
        showControls: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: const Color(0xFF2980B9),
          handleColor: const Color(0xFF2980B9),
          backgroundColor: AppColors.goldFaint,
          bufferedColor: AppColors.textHint,
        ),
        errorBuilder: (_, m) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(m, textAlign: TextAlign.center),
        ),
      );
      setState(() {
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.url == null || widget.url!.isEmpty) {
      return const _Placeholder(
        icon: Icons.play_circle_outline_rounded,
        message: 'No video link provided.',
      );
    }
    if (_error != null) {
      return _Placeholder(icon: Icons.error_outline_rounded, message: _error!);
    }
    if (_loading || _chewie == null) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF2980B9).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF2980B9).withValues(alpha: 0.15),
          ),
        ),
        child: const CircularProgressIndicator(color: Color(0xFF2980B9)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(
            color: const Color(0xFF2980B9).withValues(alpha: 0.2),
          ),
        ),
        child: AspectRatio(
          aspectRatio: (_video != null && _video!.value.aspectRatio > 0)
              ? _video!.value.aspectRatio
              : 16 / 9,
          child: Chewie(controller: _chewie!),
        ),
      ),
    );
  }
}

class _PdfContent extends ConsumerStatefulWidget {
  const _PdfContent({this.url, this.fileNameHint});
  final String? url;

  /// Used for the saved file name (e.g. lesson title).
  final String? fileNameHint;

  @override
  ConsumerState<_PdfContent> createState() => _PdfContentState();
}

class _PdfContentState extends ConsumerState<_PdfContent> {
  PdfControllerPinch? _pdf;
  Uint8List? _bytes;
  String? _error;
  bool _loading = true;
  bool _saveBusy = false;

  @override
  void initState() {
    super.initState();
    _loadPdf();
  }

  String _safePdfBaseName() {
    final hint = widget.fileNameHint?.trim();
    if (hint != null && hint.isNotEmpty) {
      var s = hint.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      s = s.replaceAll(RegExp(r'\s+'), '_');
      if (s.length > 60) s = s.substring(0, 60);
      if (s.isNotEmpty) return s;
    }
    return 'lesson_pdf_${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<void> _loadPdf() async {
    final raw = widget.url;
    if (raw == null || raw.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final resolved = resolveImageUrl(raw) ?? raw;
    try {
      final service = ref.read(lmsServiceProvider);
      final bytes = await service.fetchPdfBytes(resolved);
      if (bytes.isEmpty) {
        throw Exception('Empty PDF response');
      }
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _pdf = PdfControllerPinch(document: PdfDocument.openData(bytes));
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  Future<void> _savePdfInApp() async {
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty) return;
    setState(() => _saveBusy = true);
    try {
      final root = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(root.path, 'lesson_pdfs'));
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }
      final base = _safePdfBaseName();
      var fileName = '$base.pdf';
      var outPath = p.join(folder.path, fileName);
      var n = 0;
      while (await File(outPath).exists()) {
        n++;
        fileName = '${base}_$n.pdf';
        outPath = p.join(folder.path, fileName);
      }
      final file = File(outPath);
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF saved in the app as “$fileName”.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save PDF: ${e.toString().replaceAll('Exception:', '').trim()}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saveBusy = false);
    }
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.url == null || widget.url!.isEmpty) {
      return const _Placeholder(
        icon: Icons.picture_as_pdf_outlined,
        message: 'No PDF link provided.',
      );
    }
    if (_error != null) {
      return _Placeholder(icon: Icons.error_outline_rounded, message: _error!);
    }
    if (_loading || _pdf == null) {
      return Container(
        height: 280,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFE74C3C).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFE74C3C).withValues(alpha: 0.15),
          ),
        ),
        child: const CircularProgressIndicator(color: Color(0xFFE74C3C)),
      );
    }
    final h = min(560.0, MediaQuery.sizeOf(context).height * 0.62);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: const Color(0xFFE74C3C).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: (_saveBusy || _bytes == null) ? null : _savePdfInApp,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.download_rounded,
                    color: Color(0xFFE74C3C),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Download PDF',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Saves a copy in this app (offline folder)',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_saveBusy)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFE74C3C),
                      ),
                    )
                  else
                    Icon(
                      Icons.folder_rounded,
                      color: Color(0xFFE74C3C).withValues(alpha: 0.85),
                      size: 22,
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFFE74C3C).withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFE74C3C).withValues(alpha: 0.15),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: PdfViewPinch(
              controller: _pdf!,
              scrollDirection: Axis.vertical,
            ),
          ),
        ),
      ],
    );
  }
}

class _ImageContent extends StatelessWidget {
  const _ImageContent({this.url});
  final String? url;

  void _openFullscreen(BuildContext context, String imageUrl) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          body: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Center(
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Unable to load image.',
                    style: TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return const _Placeholder(
        icon: Icons.image_not_supported_outlined,
        message: 'No image link provided.',
      );
    }
    final resolved = resolveImageUrl(url!) ?? url!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16A085).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF16A085).withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => _openFullscreen(context, resolved),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 3.5,
                child: Image.network(
                  resolved,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const _Placeholder(
                    icon: Icons.broken_image_outlined,
                    message: 'Unable to load image preview.',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Pinch to zoom • tap for full screen',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuizContent extends ConsumerWidget {
  const _QuizContent({this.lessonId, this.enrollmentId, this.lessonTitle});
  final String? lessonId;
  final String? enrollmentId;
  final String? lessonTitle;

  static Widget _chip(BuildContext context, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF27AE60).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF27AE60)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  void _pushQuiz(BuildContext context, {required bool openLatestResults}) {
    if (lessonId == null || enrollmentId == null) return;
    final lid = lessonId!.trim();
    final eid = enrollmentId!.trim();
    context.push(
      '/e-learning/enrollment/$eid/lesson/$lid/quiz',
      extra: {
        'lessonTitle': lessonTitle ?? 'Quiz',
        if (openLatestResults) 'openLatestResults': true,
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lid = lessonId?.trim() ?? '';
    final canTakeQuiz =
        lid.isNotEmpty &&
        enrollmentId != null &&
        enrollmentId!.trim().isNotEmpty;

    final decoration = BoxDecoration(
      color: const Color(0xFF27AE60).withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF27AE60).withValues(alpha: 0.2)),
    );

    if (lid.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: decoration,
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF27AE60).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.quiz_rounded,
                size: 32,
                color: Color(0xFF27AE60),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              lessonTitle ?? 'Quiz',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Complete the quiz, then mark this lesson as complete.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.textSecondary,
                height: 1.4,
              ),
            ),
            _buildQuizLessonFooter(
              context,
              ref,
              pushQuiz: ({required openLatestResults}) =>
                  _pushQuiz(context, openLatestResults: openLatestResults),
              quiz: null,
              canTakeQuiz: canTakeQuiz,
              lid: lid,
              enrollmentId: enrollmentId?.trim() ?? '',
            ),
          ],
        ),
      );
    }

    final asyncQuiz = ref.watch(quizForLessonProvider(lid));

    return asyncQuiz.when(
      loading: () => Container(
        padding: const EdgeInsets.all(28),
        decoration: decoration,
        child: Column(
          children: [
            const SizedBox(height: 8),
            const CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF27AE60),
            ),
            const SizedBox(height: 18),
            Text(
              'Loading quiz details…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.textSecondary),
            ),
          ],
        ),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(24),
        decoration: decoration,
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.warning),
            const SizedBox(height: 12),
            Text(
              'Could not load quiz details',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              e.toString().replaceAll('Exception:', '').trim(),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => ref.invalidate(quizForLessonProvider(lid)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
            _buildQuizLessonFooter(
              context,
              ref,
              pushQuiz: ({required openLatestResults}) =>
                  _pushQuiz(context, openLatestResults: openLatestResults),
              quiz: null,
              canTakeQuiz: canTakeQuiz,
              lid: lid,
              enrollmentId: enrollmentId?.trim() ?? '',
            ),
          ],
        ),
      ),
      data: (quiz) {
        final displayTitle =
            (quiz != null &&
                quiz['title']?.toString().trim().isNotEmpty == true)
            ? quiz!['title']!.toString().trim()
            : (lessonTitle?.trim().isNotEmpty == true
                  ? lessonTitle!.trim()
                  : 'Quiz');
        final desc = quiz != null
            ? quiz['description']?.toString().trim()
            : null;
        final hasDesc = desc != null && desc.isNotEmpty;
        final qList = quiz != null ? (quiz['questions'] as List?) : null;
        final n = qList?.length ?? 0;
        final pass = quiz != null ? quiz['passingScore'] : null;
        final tl = quiz != null ? quiz['timeLimit'] : null;
        final maxA = quiz != null ? quiz['maxAttempts'] : null;
        final shuffle = quiz != null && quiz['shuffleQuestions'] == true;

        return Container(
          padding: const EdgeInsets.all(24),
          decoration: decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFF27AE60).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.quiz_rounded,
                      size: 28,
                      color: Color(0xFF27AE60),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayTitle,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                            height: 1.25,
                          ),
                        ),
                        if (quiz == null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'No online quiz is linked to this lesson yet. Your instructor can add one in the admin portal.',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ] else if (n == 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.softGold.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.softGold.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'This quiz has no questions published yet. Pull to refresh after your instructor saves questions.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.brown.shade800,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (hasDesc) ...[
                const SizedBox(height: 14),
                Text(
                  desc!,
                  style: TextStyle(
                    fontSize: 14,
                    color: context.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
              if (quiz != null) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.start,
                  children: [
                    _chip(
                      context,
                      Icons.help_outline_rounded,
                      '$n question${n == 1 ? '' : 's'}',
                    ),
                    if (pass != null)
                      _chip(context, Icons.flag_outlined, 'Pass ${pass}%'),
                    if (tl != null && (tl is num) && tl > 0)
                      _chip(
                        context,
                        Icons.timer_outlined,
                        '${tl.toInt()} min limit',
                      ),
                    if (maxA != null)
                      _chip(
                        context,
                        Icons.repeat_rounded,
                        '$maxA attempts max',
                      ),
                    if (shuffle)
                      _chip(context, Icons.shuffle_rounded, 'Shuffled'),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Complete the quiz, then mark this lesson as complete.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecondary.withValues(alpha: 0.9),
                  height: 1.4,
                ),
              ),
              _buildQuizLessonFooter(
                context,
                ref,
                pushQuiz: ({required openLatestResults}) =>
                    _pushQuiz(context, openLatestResults: openLatestResults),
                quiz: quiz,
                canTakeQuiz: canTakeQuiz,
                lid: lid,
                enrollmentId: enrollmentId?.trim() ?? '',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Portal stores text-lesson body in [description] (not [contentUrl]).
class _TextLessonContent extends StatelessWidget {
  const _TextLessonContent({required this.body});
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = body.trim();
    if (t.isEmpty) {
      return const _Placeholder(
        icon: Icons.notes_outlined,
        message: 'No text content for this lesson yet.',
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
      ),
      child: SelectableText(
        t,
        style: TextStyle(
          fontSize: 16,
          height: 1.55,
          color: context.textPrimary,
        ),
      ),
    );
  }
}

// ─── Quran lesson content (verses, audio, memorization) ──────────────────────

class _QuranLessonContent extends StatefulWidget {
  const _QuranLessonContent({
    required this.contentUrl,
    required this.lessonType,
    required this.audioPlayer,
    required this.lessonId,
  });
  final String? contentUrl;
  final String lessonType;
  final AudioPlayer audioPlayer;
  final String lessonId;

  @override
  State<_QuranLessonContent> createState() => _QuranLessonContentState();
}

class _QuranLessonContentState extends State<_QuranLessonContent> {
  static const _audioCdnBase = 'https://audio.qurancdn.com/';
  static const _versesAudioBase = 'https://verses.quran.com/';
  final _api = ApiService();
  List<VerseApiModel> _verses = [];
  bool _loading = true;
  String? _error;

  // Per-verse submission state
  Map<String, Map<String, dynamic>> _submissions = {};

  // Current ayah cursor (for paging through one at a time)
  int _currentAyahIndex = 0;

  // Recording
  final AudioRecorder _micRecorder = AudioRecorder();
  bool _isRecording = false;
  int _recordElapsedSec = 0;
  Timer? _recordTicker;
  bool _uploadingRecording = false;
  String? _recordingVerseKey;

  // Reference audio
  final AudioPlayer _refAudio = AudioPlayer();
  bool _refAudioPlaying = false;
  StreamSubscription<PlayerState>? _refAudioSub;

  String? _resolveAudioUrl(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http')) return raw;
    if (raw.startsWith('/')) return '$_versesAudioBase$raw';
    return '$_audioCdnBase$raw';
  }

  int _surahNumber = 0;
  String _surahName = '';
  int _startAyah = 1;
  int _endAyah = 0;
  int _reciterId = 7;
  String _reciterName = '';
  String _lessonId = '';

  @override
  void initState() {
    super.initState();
    _parseAndFetch();
  }

  @override
  void dispose() {
    _recordTicker?.cancel();
    if (_isRecording) _micRecorder.stop();
    _micRecorder.dispose();
    _refAudioSub?.cancel();
    _refAudio.dispose();
    widget.audioPlayer.stop();
    super.dispose();
  }

  void _parseAndFetch() {
    _lessonId = widget.lessonId;
    final raw = widget.contentUrl;
    if (raw == null || raw.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'No Quran content configured.';
      });
      return;
    }
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _surahNumber = (data['surahNumber'] as num?)?.toInt() ?? 0;
      _surahName = data['surahName'] as String? ?? '';
      _startAyah = (data['startAyah'] as num?)?.toInt() ?? 1;
      _endAyah = (data['endAyah'] as num?)?.toInt() ?? 0;
      _reciterId = (data['reciterId'] as num?)?.toInt() ?? 7;
      _reciterName = data['reciterName'] as String? ?? '';
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'Invalid lesson data.';
      });
      return;
    }
    if (_surahNumber <= 0) {
      setState(() {
        _loading = false;
        _error = 'No surah selected.';
      });
      return;
    }
    _fetchVerses();
    _loadSubmissions();
  }

  Future<Dio> _authedDio() async {
    final dio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    final token = await AuthStorage().getToken();
    if (token != null && token.isNotEmpty) {
      dio.options.headers['Authorization'] = 'Bearer $token';
    }
    return dio;
  }

  Future<void> _loadSubmissions() async {
    if (_lessonId.isEmpty) return;
    try {
      final dio = await _authedDio();
      final resp = await dio.get(
        '/api/lms/lessons/$_lessonId/verse-submissions',
      );
      final list = resp.data?['submissions'] as List?;
      if (list != null && mounted) {
        final map = <String, Map<String, dynamic>>{};
        for (final s in list) {
          if (s is Map<String, dynamic>)
            map[s['verseKey']?.toString() ?? ''] = s;
        }
        setState(() => _submissions = map);
      }
    } catch (_) {}
  }

  Future<void> _fetchVerses() async {
    try {
      final neededCount = (_endAyah > 0 ? _endAyah : 286) - _startAyah + 1;
      final allVerses = <VerseApiModel>[];
      var page = 1;
      const batchSize = 50;
      while (allVerses.length < neededCount && page <= 20) {
        if (!mounted) return;
        final response = await _api.getVersesByChapter(
          _surahNumber,
          words: true,
          perPage: batchSize,
          page: page,
          translations: '131',
          audio: _reciterId,
        );
        final batch = response.verses
            .where(
              (v) =>
                  v.verseNumber >= _startAyah &&
                  (_endAyah <= 0 || v.verseNumber <= _endAyah),
            )
            .toList();
        allVerses.addAll(batch);
        if (response.verses.length < batchSize) break;
        if (response.verses.last.verseNumber >= (_endAyah > 0 ? _endAyah : 999))
          break;
        page++;
      }
      if (!mounted) return;
      setState(() {
        _verses = allVerses;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load verses: $e';
      });
    }
  }

  // ─── Reference audio ───
  Future<void> _playRefAudio(VerseApiModel verse) async {
    final url = _resolveAudioUrl(verse.audio?.url);
    debugPrint('[RefAudio] raw=${verse.audio?.url}  resolved=$url');
    if (url == null) return;
    if (_refAudioPlaying) {
      await _refAudio.stop();
      if (mounted) setState(() => _refAudioPlaying = false);
      return;
    }
    setState(() => _refAudioPlaying = true);
    try {
      _refAudioSub?.cancel();
      await _refAudio.setUrl(url);
      await _refAudio.seek(Duration.zero);
      await _refAudio.play();
      _refAudioSub = _refAudio.playerStateStream.listen((s) {
        if (s.processingState == ProcessingState.completed && mounted) {
          setState(() => _refAudioPlaying = false);
        }
      });
    } catch (e) {
      debugPrint('[RefAudio] playback error: $e');
      if (mounted) setState(() => _refAudioPlaying = false);
    }
  }

  // ─── Recording ───
  Future<void> _onMicPressed(String verseKey) async {
    if (_uploadingRecording) return;
    if (_isRecording) {
      await _stopAndUpload(verseKey);
      return;
    }
    if (kIsWeb) return;
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required.')),
        );
      return;
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final aacPath = p.join(dir.path, 'vr_$stamp.m4a');
    try {
      await _micRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: aacPath,
      );
    } catch (_) {
      final wavPath = p.join(dir.path, 'vr_${stamp}_fb.wav');
      try {
        await _micRecorder.start(
          const RecordConfig(encoder: AudioEncoder.wav),
          path: wavPath,
        );
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Record failed: $e')));
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _recordElapsedSec = 0;
      _recordingVerseKey = verseKey;
    });
    _recordTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recordElapsedSec++);
    });
  }

  Future<void> _stopAndUpload(String verseKey) async {
    _recordTicker?.cancel();
    setState(() => _isRecording = false);
    String? filePath;
    try {
      filePath = await _micRecorder.stop();
    } catch (_) {
      return;
    }
    if (filePath == null || filePath.isEmpty) return;
    setState(() => _uploadingRecording = true);
    try {
      final dio = await _authedDio();
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          filename: p.basename(filePath),
        ),
        'verseKey': verseKey,
      });
      final response = await dio.post(
        '/api/lms/lessons/$_lessonId/verse-recording',
        data: formData,
      );
      if (mounted) {
        final sub = response.data?['submission'] as Map<String, dynamic>?;
        if (sub != null) {
          setState(() => _submissions[verseKey] = sub);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording submitted for review!')),
        );
      }
      try {
        await File(filePath).delete();
      } catch (_) {}
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    } finally {
      if (mounted)
        setState(() {
          _uploadingRecording = false;
          _recordingVerseKey = null;
        });
    }
  }

  String _transliteration(VerseApiModel v) {
    if (v.words == null || v.words!.isEmpty) return '';
    final parts = <String>[];
    for (final w in v.words!) {
      if (w.charTypeName != 'word') continue;
      final lit = w.transliteration?.text.trim();
      if (lit != null && lit.isNotEmpty) parts.add(lit);
    }
    return parts.join(' ');
  }

  String _translation(VerseApiModel v) {
    return (v.translations?.firstOrNull?.text ?? '')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .trim();
  }

  String _submissionStatus(String verseKey) {
    return _submissions[verseKey]?['status']?.toString() ?? '';
  }

  /// An ayah at index i is unlocked if:
  ///  - i == 0 (first ayah always open), OR
  ///  - the previous ayah (i-1) has status "approved"
  bool _isAyahUnlocked(int index) {
    if (index <= 0) return true;
    final prevVKey = '$_surahNumber:${_verses[index - 1].verseNumber}';
    return _submissionStatus(prevVKey) == 'approved';
  }

  /// Whether the student can record for this verse right now.
  bool _canRecord(String verseKey, int index) {
    if (!_isAyahUnlocked(index)) return false;
    final st = _submissionStatus(verseKey);
    // Can't record if already submitted and waiting for review
    if (st == 'submitted') return false;
    // Can record if: no submission, approved (re-record), needs_repetition, or rejected
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _Placeholder(icon: Icons.error_outline, message: _error!);
    }
    if (_verses.isEmpty) {
      return const _Placeholder(
        icon: Icons.menu_book,
        message: 'No verses found.',
      );
    }

    final verse = _verses[_currentAyahIndex];
    final vKey = '$_surahNumber:${verse.verseNumber}';
    final translit = _transliteration(verse);
    final trans = _translation(verse);
    final subStatus = _submissionStatus(vKey);
    final isRecordingThis = _isRecording && _recordingVerseKey == vKey;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_surahName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$_surahName — Ayah $_startAyah to ${_endAyah > 0 ? _endAyah : _verses.last.verseNumber}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        // Ayah progress dots
        SizedBox(
          height: 40,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(_verses.length, (i) {
                final isActive = i == _currentAyahIndex;
                final vk = '$_surahNumber:${_verses[i].verseNumber}';
                final st = _submissionStatus(vk);
                final unlocked = _isAyahUnlocked(i);
                final dotColor = st == 'approved'
                    ? const Color(0xFF15803D)
                    : st == 'submitted'
                    ? const Color(0xFF1565C0)
                    : st == 'needs_repetition'
                    ? const Color(0xFFE65100)
                    : null;
                return GestureDetector(
                  onTap: unlocked
                      ? () {
                          _refAudio.stop();
                          setState(() {
                            _currentAyahIndex = i;
                            _refAudioPlaying = false;
                          });
                        }
                      : null,
                  child: Container(
                    width: isActive ? 36 : 28,
                    height: isActive ? 36 : 28,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFFF9A825)
                          : !unlocked
                          ? AppColors.goldFaint
                          : dotColor?.withValues(alpha: 0.15) ??
                                const Color(0xFFE8F5E9),
                      shape: BoxShape.circle,
                      border: dotColor != null && !isActive && unlocked
                          ? Border.all(color: dotColor, width: 1.5)
                          : null,
                    ),
                    child: isActive
                        ? Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          )
                        : st == 'approved'
                        ? const Icon(
                            Icons.check,
                            size: 14,
                            color: Color(0xFF15803D),
                          )
                        : !unlocked
                        ? Icon(
                            Icons.lock_outline,
                            size: 12,
                            color: AppColors.textHint,
                          )
                        : st == 'submitted'
                        ? const Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: Color(0xFF1565C0),
                          )
                        : st == 'needs_repetition'
                        ? const Icon(
                            Icons.refresh_rounded,
                            size: 12,
                            color: Color(0xFFE65100),
                          )
                        : Icon(
                            Icons.mic_none_rounded,
                            size: 12,
                            color: AppColors.textHint,
                          ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Main ayah card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header row
              Row(
                children: [
                  Text(
                    'Ayah ${verse.verseNumber}',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (subStatus.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: subStatus == 'approved'
                            ? const Color(0xFFE8F5E9)
                            : subStatus == 'submitted'
                            ? const Color(0xFFE3F2FD)
                            : const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            subStatus == 'approved'
                                ? Icons.check_rounded
                                : subStatus == 'submitted'
                                ? Icons.schedule_rounded
                                : Icons.refresh_rounded,
                            size: 14,
                            color: subStatus == 'approved'
                                ? const Color(0xFF15803D)
                                : subStatus == 'submitted'
                                ? const Color(0xFF1565C0)
                                : const Color(0xFFE65100),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            subStatus == 'approved'
                                ? 'Approved'
                                : subStatus == 'submitted'
                                ? 'Pending Review'
                                : subStatus == 'needs_repetition'
                                ? 'Try Again'
                                : subStatus[0].toUpperCase() +
                                      subStatus.substring(1),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: subStatus == 'approved'
                                  ? const Color(0xFF15803D)
                                  : subStatus == 'submitted'
                                  ? const Color(0xFF1565C0)
                                  : const Color(0xFFE65100),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),

              // Arabic text
              Text(
                verse.textArabic,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontSize: 30,
                  fontFamily: 'Amiri',
                  height: 1.8,
                  color: Color(0xFF1B5E20),
                ),
              ),
              const SizedBox(height: 20),

              // Transliteration
              if (translit.isNotEmpty) ...[
                Text(
                  'TRANSLITERATION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF15803D),
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  translit,
                  style: TextStyle(
                    fontSize: 15,
                    color: context.textPrimary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Translation
              if (trans.isNotEmpty) ...[
                Text(
                  'TRANSLATION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1565C0),
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  trans,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Listen to correct recitation
        if (verse.audio?.url != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _playRefAudio(verse),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _refAudioPlaying
                          ? Colors.red.shade50
                          : const Color(0xFFE8F5E9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _refAudioPlaying
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      color: _refAudioPlaying
                          ? Colors.red
                          : const Color(0xFF15803D),
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Listen to correct recitation',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimary,
                        ),
                      ),
                      if (_reciterName.isNotEmpty)
                        Text(
                          _reciterName,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.volume_up_rounded,
                  color: AppColors.textHint,
                  size: 22,
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),

        // Your Recitation - record / submit / status
        Builder(
          builder: (context) {
            final canRec = _canRecord(vKey, _currentAyahIndex);
            final isLocked = !_isAyahUnlocked(_currentAyahIndex);

            // Locked state
            if (isLocked) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.bgBase,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.goldFaint),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 36,
                      color: AppColors.textHint,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Locked',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHint,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Complete and get approval on the previous ayah to unlock this one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppColors.textHint),
                    ),
                  ],
                ),
              );
            }

            // Submitted — waiting for teacher review
            if (subStatus == 'submitted') {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF90CAF9)),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 36,
                      color: Color(0xFF1565C0),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pending Review',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your recording has been submitted. Wait for your teacher to review it.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }

            // Approved — show success, can move to next
            if (subStatus == 'approved') {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFA5D6A7)),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 36,
                      color: Color(0xFF15803D),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Approved!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Great job! Your recitation has been approved by the teacher.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                    if (_currentAyahIndex < _verses.length - 1) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () {
                          _refAudio.stop();
                          setState(() {
                            _currentAyahIndex++;
                            _refAudioPlaying = false;
                          });
                        },
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: const Text('Next Ayah'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }

            // Needs repetition — show feedback + allow re-record
            final needsRepetition = subStatus == 'needs_repetition';
            final teacherNote =
                _submissions[vKey]?['teacherNote']?.toString() ?? '';

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: needsRepetition
                    ? const Color(0xFFFFF3E0)
                    : const Color(0xFFF1F8E9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: needsRepetition
                      ? const Color(0xFFFFCC80)
                      : const Color(0xFFC8E6C9),
                ),
              ),
              child: Column(
                children: [
                  if (needsRepetition) ...[
                    const Icon(
                      Icons.refresh_rounded,
                      size: 28,
                      color: Color(0xFFE65100),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Try Again',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.warning,
                      ),
                    ),
                    if (teacherNote.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Teacher: $teacherNote',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                  ] else ...[
                    Text(
                      'Your Recitation',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    isRecordingThis
                        ? 'Recording… ${_recordElapsedSec}s — tap to stop'
                        : _uploadingRecording
                        ? 'Uploading recording…'
                        : 'Record yourself reciting this ayah',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: (_uploadingRecording || !canRec)
                        ? null
                        : () => _onMicPressed(vKey),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: isRecordingThis
                            ? Colors.red
                            : const Color(0xFF15803D),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (isRecordingThis
                                        ? Colors.red
                                        : const Color(0xFF15803D))
                                    .withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: _uploadingRecording
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              isRecordingThis
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),

        // Navigation: Previous / Next Ayah
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: _currentAyahIndex > 0
                  ? () {
                      _refAudio.stop();
                      setState(() {
                        _currentAyahIndex--;
                        _refAudioPlaying = false;
                      });
                    }
                  : null,
              icon: const Icon(Icons.chevron_left, size: 20),
              label: const Text('Previous'),
            ),
            TextButton.icon(
              onPressed:
                  _currentAyahIndex < _verses.length - 1 &&
                      _isAyahUnlocked(_currentAyahIndex + 1)
                  ? () {
                      _refAudio.stop();
                      setState(() {
                        _currentAyahIndex++;
                        _refAudioPlaying = false;
                      });
                    }
                  : null,
              icon: Text(
                _currentAyahIndex < _verses.length - 1 &&
                        !_isAyahUnlocked(_currentAyahIndex + 1)
                    ? 'Locked'
                    : 'Next Ayah',
              ),
              label: Icon(
                _currentAyahIndex < _verses.length - 1 &&
                        !_isAyahUnlocked(_currentAyahIndex + 1)
                    ? Icons.lock_outline
                    : Icons.chevron_right,
                size: 20,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── Generic content ────────────────────────────────────────────────────────

class _GenericContent extends StatelessWidget {
  const _GenericContent({required this.label, this.url});
  final String label;
  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return const _Placeholder(
        icon: Icons.link_off_rounded,
        message: 'No content link provided.',
      );
    }
    return _ContentCard(
      icon: Icons.link_rounded,
      iconColor: AppColors.primary,
      title: label,
      subtitle: 'Opens inside the app',
      url: url!,
    );
  }
}

// ─── Audio with seek bar ─────────────────────────────────────────────────────

class _AudioContent extends StatefulWidget {
  const _AudioContent({this.url, required this.audioPlayer});
  final String? url;
  final AudioPlayer audioPlayer;

  @override
  State<_AudioContent> createState() => _AudioContentState();
}

class _AudioContentState extends State<_AudioContent> {
  bool _loading = false;
  String? _error;
  bool _initialized = false;

  Future<void> _loadAndPlay() async {
    if (widget.url == null || widget.url!.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_initialized) {
        await widget.audioPlayer.setUrl(widget.url!);
        _initialized = true;
      }
      await widget.audioPlayer.play();
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  void dispose() {
    widget.audioPlayer.stop();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$m:$s';
    }
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.url == null || widget.url!.isEmpty) {
      return const _Placeholder(
        icon: Icons.headphones_rounded,
        message: 'No audio link provided.',
      );
    }

    return StreamBuilder<PlayerState>(
      stream: widget.audioPlayer.playerStateStream,
      builder: (context, snapshot) {
        final playerState = snapshot.data ?? widget.audioPlayer.playerState;
        final playing = playerState.playing;
        final processing =
            playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering;

        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF9B59B6).withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF9B59B6).withValues(alpha: 0.15),
            ),
          ),
          child: Column(
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(fontSize: 12, color: Colors.red),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              // Play button
              IconButton.filled(
                onPressed: _loading || processing
                    ? null
                    : (playing ? widget.audioPlayer.pause : _loadAndPlay),
                iconSize: 56,
                icon: _loading || processing
                    ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF9B59B6),
                          ),
                        ),
                      )
                    : Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 36,
                        color: Colors.white,
                      ),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF9B59B6),
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),

              // Seek bar
              StreamBuilder<Duration>(
                stream: widget.audioPlayer.positionStream,
                builder: (context, posSnap) {
                  final position = posSnap.data ?? Duration.zero;
                  final total = widget.audioPlayer.duration ?? Duration.zero;
                  final totalMs = total.inMilliseconds;
                  final posMs = min(
                    position.inMilliseconds,
                    totalMs > 0 ? totalMs : 1,
                  );

                  return Column(
                    children: [
                      SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 4,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                          activeTrackColor: const Color(0xFF9B59B6),
                          inactiveTrackColor: const Color(
                            0xFF9B59B6,
                          ).withValues(alpha: 0.2),
                          thumbColor: const Color(0xFF9B59B6),
                        ),
                        child: Slider(
                          value: totalMs > 0 ? posMs / totalMs : 0.0,
                          onChanged: totalMs > 0
                              ? (v) {
                                  widget.audioPlayer.seek(
                                    Duration(
                                      milliseconds: (v * totalMs).round(),
                                    ),
                                  );
                                }
                              : null,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(position),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                            Text(
                              _formatDuration(total),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              // Stop button
              if (playing) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    widget.audioPlayer.stop();
                    setState(() => _initialized = false);
                  },
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: const Text('Stop'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF9B59B6),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SHARED CONTENT WIDGETS
// ═══════════════════════════════════════════════════════════════════════════════

Future<void> _launchUrl(String url) async {
  final resolved = resolveImageUrl(url) ?? url;
  final uri = Uri.tryParse(resolved);
  if (uri == null) return;
  if (!await canLaunchUrl(uri)) return;
  try {
    await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
  } catch (_) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.url,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String url;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _launchUrl(url),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: iconColor.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 28, color: iconColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.open_in_new_rounded,
              size: 20,
              color: iconColor.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 48,
            color: AppColors.primary.withValues(alpha: 0.35),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}
