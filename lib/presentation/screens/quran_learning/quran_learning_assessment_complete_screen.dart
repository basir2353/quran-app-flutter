import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Shown after the placement exam is submitted. [teacherName] may be filled from the submit
/// response; if not (e.g. level rule had no teacher but the course has an instructor), we fetch
/// [GET /api/quran-learning/student/assigned-teacher] so the UI matches live-session booking.
class QuranLearningAssessmentCompleteScreen extends ConsumerStatefulWidget {
  const QuranLearningAssessmentCompleteScreen({
    super.key,
    required this.scorePercent,
    required this.correct,
    required this.total,
    this.levelName,
    this.levelDescription,
    this.teacherName,
    this.teacherSubtitle,
  });

  final int scorePercent;
  final int correct;
  final int total;
  final String? levelName;
  final String? levelDescription;
  final String? teacherName;
  final String? teacherSubtitle;

  @override
  ConsumerState<QuranLearningAssessmentCompleteScreen> createState() =>
      _QuranLearningAssessmentCompleteScreenState();
}

class _QuranLearningAssessmentCompleteScreenState
    extends ConsumerState<QuranLearningAssessmentCompleteScreen> {
  String? _teacherName;
  String? _teacherSubtitle;
  bool _teacherLoading = false;
  bool _teacherFetchAttempted = false;

  String get _levelTitle {
    if (widget.scorePercent >= 80) return 'Level 4: Advanced';
    if (widget.scorePercent >= 60) return 'Level 3: Intermediate';
    if (widget.scorePercent >= 35) return 'Level 2: Beginner';
    return 'Level 1: Complete Beginner';
  }

  String get _levelSubtitle {
    if (widget.scorePercent >= 80)
      return "You'll focus on advanced tajweed and fluency.";
    if (widget.scorePercent >= 60)
      return "You'll strengthen reading and memorization skills.";
    if (widget.scorePercent >= 35)
      return "You'll improve recitation and foundational rules.";
    return "We'll start from the very basics of Arabic letters.";
  }

  bool get _needsTeacherLookup {
    final n = (_teacherName ?? widget.teacherName)?.trim() ?? '';
    return n.isEmpty;
  }

  @override
  void initState() {
    super.initState();
    _teacherName = widget.teacherName?.trim().isNotEmpty == true
        ? widget.teacherName!.trim()
        : null;
    _teacherSubtitle = widget.teacherSubtitle?.trim().isNotEmpty == true
        ? widget.teacherSubtitle!.trim()
        : null;
    if (_needsTeacherLookup) {
      _teacherLoading = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadAssignedTeacherFromApi(),
      );
    }
  }

  Future<void> _loadAssignedTeacherFromApi() async {
    if (_teacherFetchAttempted || !mounted) return;
    _teacherFetchAttempted = true;
    setState(() => _teacherLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final t = await fetchQuranStudentAssignedTeacher(auth.dio);
      if (!mounted) return;
      final name = t?['name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        final spec = t!['specialty']?.toString().trim();
        setState(() {
          _teacherName = name;
          if (spec != null && spec.isNotEmpty) {
            _teacherSubtitle = spec;
          }
          _teacherLoading = false;
        });
        return;
      }
    } catch (_) {
      // Keep placeholder; admin may not have linked a teacher yet.
    }
    if (mounted) setState(() => _teacherLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.goldFaint;
    final primary = context.primaryColor;

    final displayName = (_teacherName?.trim().isNotEmpty ?? false)
        ? _teacherName!.trim()
        : 'Teacher will be assigned soon';
    final displaySubtitle = (_teacherSubtitle?.trim().isNotEmpty ?? false)
        ? _teacherSubtitle!.trim()
        : 'Assigned from admin panel';

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Initial Assessment'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: primary,
                      size: 38,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Assessment Complete!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'You scored ${widget.correct}/${widget.total}. Based on your assessment, we\'ve prepared your learning path.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primary.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'YOUR LEVEL',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        (widget.levelName != null &&
                                widget.levelName!.trim().isNotEmpty)
                            ? widget.levelName!.trim()
                            : _levelTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (widget.levelDescription != null &&
                                widget.levelDescription!.trim().isNotEmpty)
                            ? widget.levelDescription!.trim()
                            : _levelSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Your Assigned Teacher',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 24,
                        child: Icon(Icons.person_rounded),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_teacherLoading && _needsTeacherLookup)
                              Row(
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Loading teacher…',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                displayName,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimary,
                                ),
                              ),
                            if (!(_teacherLoading && _needsTeacherLookup)) ...[
                              const SizedBox(height: 4),
                              Text(
                                displaySubtitle,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () =>
                        context.go('/quran-learning/culuma-selection'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Choose Culumas',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
