import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/theme/app_colors.dart';

class QuranLearningAssessmentMethodScreen extends StatefulWidget {
  const QuranLearningAssessmentMethodScreen({super.key});

  @override
  State<QuranLearningAssessmentMethodScreen> createState() =>
      _QuranLearningAssessmentMethodScreenState();
}

class _QuranLearningAssessmentMethodScreenState
    extends State<QuranLearningAssessmentMethodScreen> {
  void _onMethodTap(String id) {
    if (id == 'live') {
      context.push('/quran-learning/live-session-booking');
      return;
    }
    context.go('/quran-learning/student-dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).brightness == Brightness.dark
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            children: [
              Text(
                'How would you like to be assessed?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Choose your preferred method for ongoing teacher evaluation',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: context.textSecondary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView(
                  children: [
                    _methodCard(
                      onTap: () => _onMethodTap('live'),
                      icon: Icons.videocam_outlined,
                      iconColor: const Color(0xFF2563EB),
                      bg: const Color(0xFFEEF4FF),
                      title: 'Live Teacher Session',
                      subtitle:
                          'Schedule a live one-on-one session with your teacher for real-time recitation assessment and instant feedback.',
                      borderColor: border,
                    ),
                    const SizedBox(height: 14),
                    _methodCard(
                      onTap: () => _onMethodTap('voice'),
                      icon: Icons.mic_none_rounded,
                      iconColor: const Color(0xFF059669),
                      bg: const Color(0xFFE9FCF5),
                      title: 'Voice Recording',
                      subtitle:
                          'Record your recitation at your own pace and submit it for your teacher to review and provide detailed feedback.',
                      borderColor: border,
                    ),
                    const SizedBox(height: 14),
                    _methodCard(
                      onTap: () => _onMethodTap('form'),
                      icon: Icons.calendar_today_outlined,
                      iconColor: const Color(0xFF9333EA),
                      bg: const Color(0xFFF6EDFF),
                      title: 'Teacher Evaluation Form',
                      subtitle:
                          'Your teacher will assess your level through a structured evaluation form based on your coursework and participation.',
                      borderColor: border,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Tap an option above to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: context.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _methodCard({
    required VoidCallback onTap,
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required String title,
    required String subtitle,
    required Color borderColor,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.surfaceDark
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark
                    ? 0.2
                    : 0.06,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
