import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_entrance_exam_panel.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_grid_background.dart';

/// Full-screen placement exam (same content as **Your learning path**; kept for deep links).
class QuranLearningEntranceExamScreen extends ConsumerStatefulWidget {
  const QuranLearningEntranceExamScreen({super.key});

  @override
  ConsumerState<QuranLearningEntranceExamScreen> createState() =>
      _QuranLearningEntranceExamScreenState();
}

class _QuranLearningEntranceExamScreenState
    extends ConsumerState<QuranLearningEntranceExamScreen> {
  bool _mayLeave = false;

  void _goDashboard() {
    if (!mounted) return;
    context.go('/quran-learning/student-dashboard');
  }

  void _onDismissBlocked() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Complete the placement exam to continue.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = context.backgroundColor;
    final gridColor = (isDark ? Colors.white : AppColors.textPrimaryLight)
        .withValues(alpha: isDark ? 0.06 : 0.12);

    return PopScope(
      canPop: _mayLeave,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_mayLeave) _onDismissBlocked();
      },
      child: Scaffold(
        backgroundColor: pageBg,
        body: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: QuranLearningGridPainter(color: gridColor),
              ),
            ),
            SafeArea(
              child: QuranLearningEntranceExamPanel(
                showTopClose: true,
                onTopClose: _goDashboard,
                onFinished: _goDashboard,
                onMayLeaveChanged: (v) => setState(() => _mayLeave = v),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
