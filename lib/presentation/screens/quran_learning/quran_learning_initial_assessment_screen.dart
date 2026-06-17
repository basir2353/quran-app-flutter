import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';

class QuranLearningInitialAssessmentScreen extends StatelessWidget {
  const QuranLearningInitialAssessmentScreen({
    super.key,
    this.courseTitle = 'your course',
  });

  final String courseTitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.primaryColor;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.goldFaint;
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Initial Assessment'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.star_border_rounded,
                    color: primary,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  "Let's find your starting point",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 38 > 40 ? 40 : 40,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  "You selected $courseTitle. We'll ask you a few quick questions to determine your current level and assign the right teacher.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26 > 17 ? 17 : 17,
                    height: 1.4,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () =>
                        context.go('/quran-learning/entrance-exam'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Start Exam',
                      style: TextStyle(
                        fontSize: 24 > 18 ? 18 : 18,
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
