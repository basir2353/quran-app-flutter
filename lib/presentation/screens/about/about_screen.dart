import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/branding/app_branding.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = context.responsive;
    final arabicFont = AppTextStyles.resolveArabicFontFamily(
      ref.watch(arabicFontProvider),
    );
    final mobileLogoUrl = ref.watch(appBrandingProvider).maybeWhen(
          data: (b) => b.resolvedMobileLogoUrl,
          orElse: () => null,
        );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, r),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildAppInfo(context, r, arabicFont, mobileLogoUrl),
                    SizedBox(height: r.hp(3)),
                    _buildFeaturesList(context, r),
                    SizedBox(height: r.hp(3)),
                    _buildDeveloperSection(context, r),
                    SizedBox(height: r.hp(3)),
                    _buildLinksSection(context, r),
                    SizedBox(height: r.hp(3)),
                    _buildAcknowledgements(context, r, arabicFont),
                    SizedBox(height: r.hp(3)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Text(
            'About',
            style: TextStyle(
              fontSize: r.sp(20),
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildAppInfo(
    BuildContext context,
    Responsive r,
    String arabicFont,
    String? mobileLogoUrl,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [AppColors.goldPrimary, AppColors.goldDeep]
                    : const [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.24)
                      : AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: mobileLogoUrl != null && mobileLogoUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: mobileLogoUrl,
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                      fadeInDuration: Duration.zero,
                      errorWidget: (context, url, _) => Image.asset(
                        AssetPaths.logo,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.menu_book,
                            color: Colors.white,
                            size: 50,
                          );
                        },
                      ),
                    )
                  : Image.asset(
                      AssetPaths.logo,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.menu_book,
                          color: Colors.white,
                          size: 50,
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Quran App',
            style: TextStyle(
              fontSize: r.sp(24),
              fontWeight: FontWeight.bold,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            style: TextStyle(fontSize: r.sp(14), color: context.textSecondary),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'القرآن الكريم',
              style: TextStyle(
                fontSize: r.sp(20),
                fontFamily: arabicFont,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'A beautiful and comprehensive Quran application designed to help you read, listen, and understand the Holy Quran with ease.',
            style: TextStyle(
              fontSize: r.sp(14),
              color: context.textSecondary,
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesList(BuildContext context, Responsive r) {
    final features = [
      {
        'icon': Icons.menu_book,
        'title': 'Read',
        'desc': 'All 114 Surahs with Arabic text',
      },
      {
        'icon': Icons.headphones,
        'title': 'Listen',
        'desc': 'Audio recitation by famous Qaris',
      },
      {
        'icon': Icons.translate,
        'title': 'Translate',
        'desc': 'Multiple language translations',
      },
      {
        'icon': Icons.bookmark,
        'title': 'Bookmark',
        'desc': 'Save favorite verses',
      },
      {
        'icon': Icons.search,
        'title': 'Search',
        'desc': 'Find any verse quickly',
      },
      {
        'icon': Icons.dark_mode,
        'title': 'Themes',
        'desc': 'Light and dark mode support',
      },
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Features',
            style: TextStyle(
              fontSize: r.sp(16),
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.8,
            ),
            itemCount: features.length,
            itemBuilder: (ctx, index) {
              final feature = features[index];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ctx.backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        feature['icon'] as IconData,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            feature['title'] as String,
                            style: TextStyle(
                              fontSize: r.sp(13),
                              fontWeight: FontWeight.w600,
                              color: ctx.textPrimary,
                            ),
                          ),
                          Text(
                            feature['desc'] as String,
                            style: TextStyle(
                              fontSize: r.sp(10),
                              color: ctx.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDeveloperSection(BuildContext context, Responsive r) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Developer',
            style: TextStyle(
              fontSize: r.sp(16),
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    'ZK',
                    style: TextStyle(
                      fontSize: r.sp(20),
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Zain Khalid',
                      style: TextStyle(
                        fontSize: r.sp(16),
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      'Flutter Developer',
                      style: TextStyle(
                        fontSize: r.sp(13),
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLinksSection(BuildContext context, Responsive r) {
    final links = [
      {'icon': Icons.star, 'title': 'Rate App', 'onTap': () {}},
      {'icon': Icons.share, 'title': 'Share App', 'onTap': () {}},
      {'icon': Icons.privacy_tip, 'title': 'Privacy Policy', 'onTap': () {}},
      {'icon': Icons.description, 'title': 'Terms of Service', 'onTap': () {}},
      {'icon': Icons.email, 'title': 'Contact Us', 'onTap': () {}},
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        children: links.asMap().entries.map((entry) {
          final index = entry.key;
          final link = entry.value;
          return Column(
            children: [
              ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    link['icon'] as IconData,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                title: Text(
                  link['title'] as String,
                  style: TextStyle(
                    fontSize: r.sp(14),
                    fontWeight: FontWeight.w500,
                    color: context.textPrimary,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.textSecondary,
                ),
                onTap: link['onTap'] as VoidCallback,
              ),
              if (index < links.length - 1)
                Divider(height: 1, color: context.dividerColor, indent: 70),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAcknowledgements(
    BuildContext context,
    Responsive r,
    String arabicFont,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acknowledgements',
            style: TextStyle(
              fontSize: r.sp(16),
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Quran text sourced from Tanzil.net. Audio recitations from various Islamic audio libraries. May Allah reward all who contributed to making the Quran accessible to everyone.',
            style: TextStyle(
              fontSize: r.sp(13),
              color: context.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.1),
                  AppColors.primaryLight.withValues(alpha: 0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  'جَزَاكُمُ اللهُ خَيْرًا',
                  style: TextStyle(
                    fontSize: r.sp(22),
                    fontFamily: arabicFont,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'May Allah reward you with goodness',
                  style: TextStyle(
                    fontSize: r.sp(12),
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
