import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/campaign/presentation/providers/campaign_providers.dart';

/// Campaign tab: categories and featured campaigns with a clear, balanced layout.
class CampaignScreen extends ConsumerStatefulWidget {
  const CampaignScreen({super.key});

  @override
  ConsumerState<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends ConsumerState<CampaignScreen> {
  bool _showAllCategoriesDropdown = false;

  static const int _maxCollapsedCategories = 6;

  BoxDecoration _cardDecoration(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: context.surfaceColor,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isDark
            ? AppColors.dividerDark.withValues(alpha: 0.9)
            : AppColors.goldFaint,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
          blurRadius: 24,
          offset: const Offset(0, 10),
          spreadRadius: -10,
        ),
      ],
    );
  }

  IconData _categoryIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('relief') || n.contains('food') || n.contains('water')) {
      return Icons.volunteer_activism_rounded;
    }
    if (n.contains('education') ||
        n.contains('school') ||
        n.contains('learn')) {
      return Icons.school_rounded;
    }
    if (n.contains('health') || n.contains('medical') || n.contains('clinic')) {
      return Icons.local_hospital_rounded;
    }
    if (n.contains('infra') ||
        n.contains('build') ||
        n.contains('construction')) {
      return Icons.construction_rounded;
    }
    if (n.contains('mosque') || n.contains('masjid')) {
      return Icons.mosque_rounded;
    }
    return Icons.campaign_rounded;
  }

  Widget _categoryImageOrIcon(
    BuildContext context, {
    required String name,
    required String? imageUrl,
  }) {
    final trimmed = imageUrl?.trim() ?? '';
    final hasImage = trimmed.isNotEmpty;
    if (hasImage) {
      return CachedNetworkImage(
        imageUrl: trimmed,
        fit: BoxFit.cover,
        placeholder: (context, _) =>
            _categoryVisualPlaceholder(context, name, loading: true),
        errorWidget: (context, url, error) =>
            _categoryVisualPlaceholder(context, name),
      );
    }
    return _categoryVisualPlaceholder(context, name);
  }

  Widget _categoryVisualPlaceholder(
    BuildContext context,
    String name, {
    bool loading = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            context.primaryColor.withValues(alpha: 0.14),
            context.primaryColor.withValues(alpha: 0.06),
          ],
        ),
      ),
      child: Center(
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.primaryColor.withValues(alpha: 0.6),
                ),
              )
            : Icon(
                _categoryIcon(name),
                size: 32,
                color: context.primaryColor.withValues(alpha: 0.55),
              ),
      ),
    );
  }

  Widget _buildCategoryTile({
    required BuildContext context,
    required String name,
    required String displayName,
    required VoidCallback onTap,
    String? imageUrl,
    required double width,
  }) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: _cardDecoration(context),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: _categoryImageOrIcon(
                        context,
                        name: name,
                        imageUrl: imageUrl,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    displayName,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: context.textPrimary,
                      letterSpacing: -0.1,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoriesHorizontalRow(
    BuildContext context,
    List<Map<String, dynamic>> slice,
    double cardWidth,
  ) {
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(
          horizontal: context.responsive.horizontalPadding,
        ),
        itemCount: slice.length,
        separatorBuilder: (context, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final cat = slice[index];
          final name = (cat['name'] as String? ?? '').trim();
          final displayName = name.isEmpty ? '—' : name;
          final id = cat['id'] as String? ?? '';
          final slug = cat['slug'] as String? ?? '';
          final imageUrl = cat['imageUrl'] as String?;
          return _buildCategoryTile(
            context: context,
            name: name,
            displayName: displayName,
            imageUrl: imageUrl,
            width: cardWidth,
            onTap: () {
              context.push(
                '/campaign/list',
                extra: {
                  'categoryId': id,
                  'categorySlug': slug,
                  'categoryName': name,
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCategoriesSection(List<Map<String, dynamic>> categories) {
    if (categories.isEmpty) return const SizedBox.shrink();

    final hasOverflow = categories.length > _maxCollapsedCategories;
    final firstCount = hasOverflow
        ? _maxCollapsedCategories
        : categories.length;
    final firstSlice = categories.sublist(0, firstCount);
    final restSlice = hasOverflow && _showAllCategoriesDropdown
        ? categories.sublist(_maxCollapsedCategories)
        : const <Map<String, dynamic>>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final hp = context.responsive.horizontalPadding;
        final cardWidth = (maxW - hp * 2 - 24).clamp(108.0, 132.0);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hp),
              child: Row(
                children: [
                  Text(
                    'Categories',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                      letterSpacing: -0.4,
                      fontSize: 17,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${categories.length}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: context.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _categoriesHorizontalRow(context, firstSlice, cardWidth),
            if (restSlice.isNotEmpty) ...[
              const SizedBox(height: 12),
              _categoriesHorizontalRow(context, restSlice, cardWidth),
            ],
            if (hasOverflow) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(
                    () => _showAllCategoriesDropdown =
                        !_showAllCategoriesDropdown,
                  ),
                  icon: Icon(
                    _showAllCategoriesDropdown
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                  ),
                  label: Text(
                    _showAllCategoriesDropdown
                        ? 'Show less'
                        : 'Show all categories',
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: context.primaryColor,
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildFeaturedCampaignsSection(List<Map<String, dynamic>> campaigns) {
    if (campaigns.isEmpty) return const SizedBox.shrink();
    final show = campaigns.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.responsive.horizontalPadding,
          ),
          child: Text(
            'Featured campaigns',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
              letterSpacing: -0.4,
              fontSize: 17,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(
              horizontal: context.responsive.horizontalPadding,
            ),
            itemCount: show.length,
            itemBuilder: (context, index) {
              final c = show[index];
              final title = c['title'] as String? ?? 'Campaign';
              final mainImage = c['mainImage'] as String? ?? '';
              final categoryId = c['categoryId'] as String? ?? '';
              final categoryName = c['category'] as String? ?? title;
              return Padding(
                padding: EdgeInsets.only(
                  right: index == show.length - 1 ? 0 : 14,
                ),
                child: SizedBox(
                  width: 172,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        context.push(
                          '/campaign/checkout',
                          extra: {
                            'campaign': c,
                            'selectedCategoryId': categoryId,
                            'selectedCategoryName': categoryName,
                          },
                        );
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: Ink(
                        decoration: _cardDecoration(context),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (mainImage.isNotEmpty)
                                      CachedNetworkImage(
                                        imageUrl: mainImage,
                                        fit: BoxFit.cover,
                                        placeholder: (context, _) =>
                                            _featuredPlaceholder(context),
                                        errorWidget: (context, url, error) =>
                                            _featuredPlaceholder(context),
                                      )
                                    else
                                      _featuredPlaceholder(context),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: 72,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black.withValues(
                                                alpha: 0.55,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 10,
                                      right: 10,
                                      bottom: 10,
                                      child: Text(
                                        title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          height: 1.2,
                                          color: Colors.white,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black26,
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  10,
                                  12,
                                  12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 12,
                                      color: context.primaryColor.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Donate',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: context.primaryColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _featuredPlaceholder(BuildContext context) {
    return Container(
      color: context.primaryColor.withValues(alpha: 0.08),
      child: Center(
        child: Icon(
          Icons.volunteer_activism_rounded,
          size: 44,
          color: context.primaryColor.withValues(alpha: 0.35),
        ),
      ),
    );
  }

  Widget? _buildCoinsAppBarAction() {
    final tokenAsync = ref.watch(authTokenProvider);
    final userAsync = ref.watch(authUserProvider);
    final token = tokenAsync.valueOrNull;
    final hasToken = token != null && token.isNotEmpty;
    final hasUser = userAsync.valueOrNull != null;
    if (!hasToken && !hasUser) return null;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final coinBalance = userAsync.maybeWhen(
      data: (u) => (u?['coinBalance'] as num?)?.toInt(),
      orElse: () => null,
    );

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/coins'),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: isDark ? AppColors.dividerDark : AppColors.goldFaint,
              ),
              color: isDark ? AppColors.surfaceDark : AppColors.bgSurface,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: AppColors.goldPrimary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.monetization_on_rounded,
                    size: 18,
                    color: AppColors.goldPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  userAsync.isLoading ? '…' : '${coinBalance ?? 0}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldPrimary,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(campaignCategoriesProvider);
    final featuredCampaignsAsync = ref.watch(publishedCampaignsProvider);

    final coinsAction = _buildCoinsAppBarAction();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Campaign'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: context.textPrimary,
        centerTitle: true,
        actions: [if (coinsAction != null) coinsAction],
      ),
      body: categoriesAsync.when(
        data: (categories) {
          if (categories.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.category_rounded,
                      size: 64,
                      color: context.primaryColor.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No categories yet. Add campaign categories in the Community Admin portal (Campaigns → Categories).',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          final hp = context.responsive.horizontalPadding;
          return ResponsiveMaxWidth(
            mode: ResponsiveMaxWidthMode.wide,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Padding(
                    padding: EdgeInsets.fromLTRB(hp, 8, hp, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Support a campaign',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: context.textPrimary,
                                letterSpacing: -0.6,
                                height: 1.15,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Select a category to see campaigns, then choose payment and complete your donation.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: context.textSecondary,
                                height: 1.45,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  _buildCategoriesSection(categories),
                  const SizedBox(height: 36),
                  featuredCampaignsAsync.when(
                    data: (campaigns) =>
                        _buildFeaturedCampaignsSection(campaigns),
                    loading: () => const SizedBox.shrink(),
                    error: (err, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => Center(
          child: CircularProgressIndicator(color: context.primaryColor),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: context.textSecondary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Could not load categories. Please try again.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.textSecondary,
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
