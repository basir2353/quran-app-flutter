import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/app_button.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = context.responsive;

    final bismillahWidth = r.adaptiveWidth(mobile: r.wp(55), tablet: 280);
    final quranImageWidth = r.adaptiveWidth(mobile: r.wp(70), tablet: 320);
    final horizontalPadding = r.adaptiveWidth(mobile: 32, tablet: 48);
    final titleFontSize = r.adaptiveValue(small: 30, medium: 34, large: 38);
    final subtitleFontSize = r.adaptiveValue(small: 13, medium: 14, large: 16);
    final buttonFontSize = r.adaptiveValue(small: 16, medium: 18, large: 18);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AssetPaths.onboardingClearBg),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: r.safeHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(height: r.hp(6)),
                    Image.asset(
                      AssetPaths.bismillah,
                      width: bismillahWidth,
                      fit: BoxFit.contain,
                    ),
                    SizedBox(height: r.hp(1)),
                    Image.asset(
                      AssetPaths.quranImage,
                      width: quranImageWidth,
                      fit: BoxFit.contain,
                    ),
                    SizedBox(height: r.hp(3)),
                    Text(
                      'Al-Quran',
                      style: TextStyle(
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimaryLight,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: r.hp(1.5)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: r.wp(2)),
                      child: Text(
                        'Read, listen, and explore the Holy Quran with translations, audio recitations, and prayer times. Your complete Islamic companion.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: subtitleFontSize,
                          color: AppColors.textSecondaryLight.withValues(
                            alpha: 0.8,
                          ),
                          height: 1.6,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    SizedBox(height: r.hp(4)),
                    PrimaryButton(
                      text: 'Get Started',
                      width: r.adaptiveWidth(
                        mobile: double.infinity,
                        tablet: 280,
                      ),
                      fontSize: buttonFontSize,
                      onPressed: () async {
                        await ref
                            .read(onboardingCompletedProvider.notifier)
                            .completeOnboarding();
                        if (context.mounted) {
                          context.go('/');
                        }
                      },
                    ),
                    SizedBox(height: r.hp(12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
