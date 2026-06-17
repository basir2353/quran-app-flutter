import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';

bool _isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color _bg(BuildContext c) => _isDark(c) ? AppColors.backgroundDark : AppColors.bgBase;
Color _card(BuildContext c) => _isDark(c) ? AppColors.surfaceDark : AppColors.bgSurface;
const _green = AppColors.goldPrimary;
Color _textPrimary(BuildContext c) => _isDark(c) ? AppColors.textPrimaryDark : AppColors.textPrimary;
Color _textSecondary(BuildContext c) => _isDark(c) ? AppColors.textSecondaryDark : AppColors.textSecondary;
Color _border(BuildContext c) => _isDark(c) ? AppColors.dividerDark : AppColors.goldFaint;

class DonationScreen extends ConsumerStatefulWidget {
  const DonationScreen({super.key});

  @override
  ConsumerState<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends ConsumerState<DonationScreen> {
  bool _showAllCategories = false;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(donationCategoriesProvider);
    final carouselsAsync = ref.watch(donationCarouselsProvider);
    final featuredOrgsAsync = ref.watch(donationFeaturedOrganizationsProvider);
    final featuredCampaignsAsync = ref.watch(donationFeaturedCampaignsProvider);

    return Scaffold(
      backgroundColor: _bg(context),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(child: _buildHeader()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
              sliver: SliverToBoxAdapter(child: _buildHeroCard()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              sliver: SliverToBoxAdapter(child: _buildImpactRow()),
            ),
            SliverToBoxAdapter(
              child: carouselsAsync.when(
                data: _buildCarouselSection,
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 0),
              sliver: SliverToBoxAdapter(
                child: categoriesAsync.when(
                  data: _buildCategoriesSection,
                  loading: () =>
                      const _LoadingCards(title: 'Donation Categories'),
                  error: (error, stackTrace) => _EmptyState(
                    title: 'Categories unavailable',
                    message: 'Please try again in a moment.',
                    onRetry: () => ref.invalidate(donationCategoriesProvider),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: featuredOrgsAsync.when(
                data: _buildFeaturedOrganizations,
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
            SliverToBoxAdapter(
              child: featuredCampaignsAsync.when(
                data: _buildFeaturedCampaigns,
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 130)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Donations',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: _textPrimary(context),
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Give with sincerity and confidence',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary(context),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: _card(context),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: InkWell(
            onTap: () => context.push('/donation/list'),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            splashColor: _green.withValues(alpha: 0.08),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: _border(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.receipt_long_outlined, size: 18, color: _green),
                  const SizedBox(width: 7),
                  Text(
                    'History',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard() {
    return Container(
      height: 210,
      padding: const EdgeInsets.all(22),
      decoration: _softDecoration(
        context,
        radius: 28,
        gradient: _isDark(context)
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF17372A), Color(0xFF1E293B)],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE6F4EA), Color(0xFFCDE8D5)],
              ),
        shadowColor: _isDark(context)
            ? Colors.black.withValues(alpha: 0.22)
            : _green.withValues(alpha: 0.16),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -22,
            bottom: -28,
            child: Icon(
              Icons.volunteer_activism_outlined,
              size: 150,
              color: Colors.white.withValues(alpha: 0.42),
            ),
          ),
          Positioned(
            right: 18,
            top: 6,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.favorite_border_rounded,
                color: _green,
                size: 28,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: const Text(
                  'Secure Giving',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _green,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 230,
                child: Text(
                  'Support causes that matter',
                  style: TextStyle(
                    fontSize: 29,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    color: _textPrimary(context),
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: 250,
                child: Text(
                  'Choose verified organizations and complete donations in a few simple steps.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  color: _isDark(context)
                      ? AppColors.textSecondaryDark
                      : _textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImpactRow() {
    const items = [
      _ImpactItem(Icons.verified_user_outlined, 'Verified', 'partners'),
      _ImpactItem(Icons.lock_outline_rounded, 'Secure', 'checkout'),
      _ImpactItem(Icons.favorite_border_rounded, 'Sadaqah', 'ready'),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Expanded(child: _ImpactCard(item: items[i])),
          if (i != items.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _buildCarouselSection(List<Map<String, dynamic>> carousels) {
    if (carousels.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _SectionHeader(
              title: 'Highlights',
              subtitle: 'Latest donation updates',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 154,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: carousels.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = carousels[index];
                final imageUrl = item['imageUrl']?.toString() ?? '';
                return Container(
                  width: 280,
                  clipBehavior: Clip.antiAlias,
                  decoration: _softDecoration(context, radius: 22),
                  child: _DonationImage(
                    imageUrl: imageUrl,
                    icon: Icons.image_outlined,
                    fit: BoxFit.cover,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesSection(List<Map<String, dynamic>> categories) {
    final visible = categories
        .where(
          (c) => (c['name']?.toString().trim().toLowerCase() ?? '') != 'other',
        )
        .toList();
    final displayItems = _showAllCategories
        ? visible
        : visible.take(6).toList();

    if (visible.isEmpty) {
      return const _EmptyState(
        title: 'No categories yet',
        message: 'Donation categories will appear here.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Donation Categories',
          subtitle: 'Pick where your donation should go',
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: displayItems.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: context.responsive.gridCrossAxisCount,
            childAspectRatio: 1.42,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final item = displayItems[index];
            final name = item['name']?.toString().trim() ?? '';
            final imageUrl = item['imageUrl']?.toString() ?? '';
            return _DonationCategoryCard(
              title: name.isEmpty ? 'Category' : name,
              imageUrl: imageUrl,
              onTap: () => context.push(
                '/donation/organizations',
                extra: {'category': name},
              ),
            );
          },
        ),
        if (visible.length > 6) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _showAllCategories = !_showAllCategories),
              icon: Icon(
                _showAllCategories
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
              label: Text(
                _showAllCategories ? 'Show less' : 'Show all categories',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFeaturedOrganizations(List<Map<String, dynamic>> organizations) {
    if (organizations.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: _SectionHeader(
              title: 'Featured Organizations',
              subtitle: 'Trusted partners accepting donations',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 178,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(right: 16),
              itemCount: organizations.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final org = organizations[index];
                final name = org['name']?.toString() ?? 'Organization';
                final id = org['id']?.toString() ?? '';
                final category = org['category']?.toString() ?? '';
                final imageUrl =
                    org['imageUrl']?.toString() ??
                    org['logo']?.toString() ??
                    '';
                return _OrganizationCard(
                  name: name,
                  category: category,
                  imageUrl: imageUrl,
                  onTap: () => context.push(
                    '/donation/campaigns',
                    extra: {
                      'organizationId': id,
                      'organizationName': name,
                      'category': category,
                      'organization': org,
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedCampaigns(List<Map<String, dynamic>> campaigns) {
    if (campaigns.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: _SectionHeader(
              title: 'Featured Campaigns',
              subtitle: 'Support active campaigns today',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 230,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(right: 16),
              itemCount: campaigns.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final campaign = campaigns[index];
                final name = campaign['name']?.toString() ?? 'Campaign';
                final imageUrl = campaign['imageUrl']?.toString() ?? '';
                final orgId = campaign['organizationId']?.toString() ?? '';
                final orgName = campaign['organizationName']?.toString() ?? '';
                final category =
                    campaign['organizationCategory']?.toString() ?? '';
                final campaignId = campaign['id']?.toString() ?? '';

                return _CampaignCard(
                  name: name,
                  imageUrl: imageUrl,
                  onTap: () => context.push(
                    '/donation/checkout',
                    extra: {
                      'organizationId': orgId,
                      'organizationName': name,
                      'category': category,
                      'organization': <String, dynamic>{
                        'id': orgId,
                        'name': orgName,
                        'category': category,
                        'imageUrl': imageUrl,
                        'amountRaised': campaign['totalRaised'],
                        'goalAmount': campaign['goalAmount'],
                      },
                      'campaignId': campaignId,
                      'campaignName': name,
                      'campaign': campaign,
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: _textPrimary(context),
                  letterSpacing: -0.35,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ImpactItem {
  const _ImpactItem(this.icon, this.title, this.subtitle);

  final IconData icon;
  final String title;
  final String subtitle;
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({required this.item});

  final _ImpactItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _softDecoration(context, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, size: 21, color: _green),
          const SizedBox(height: 10),
          Text(
            item.title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: _textPrimary(context),
            ),
          ),
          Text(
            item.subtitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonationCategoryCard extends StatelessWidget {
  const _DonationCategoryCard({
    required this.title,
    required this.imageUrl,
    required this.onTap,
  });

  final String title;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _PressableCard(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _softDecoration(context, radius: 22),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: imageUrl.isEmpty
                  ? const Icon(
                      Icons.volunteer_activism_outlined,
                      color: _green,
                    )
                  : _DonationImage(
                      imageUrl: imageUrl,
                      icon: Icons.volunteer_activism_outlined,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  color: _textPrimary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrganizationCard extends StatelessWidget {
  const _OrganizationCard({
    required this.name,
    required this.category,
    required this.imageUrl,
    required this.onTap,
  });

  final String name;
  final String category;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _PressableCard(
      onTap: onTap,
      child: Container(
        width: 152,
        padding: const EdgeInsets.all(14),
        decoration: _softDecoration(context, radius: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: imageUrl.isEmpty
                  ? const Icon(
                      Icons.business_outlined,
                      color: _green,
                    )
                  : _DonationImage(
                      imageUrl: imageUrl,
                      icon: Icons.business_outlined,
                    ),
            ),
            const Spacer(),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                height: 1.18,
                fontWeight: FontWeight.w900,
                color: _textPrimary(context),
              ),
            ),
            if (category.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary(context),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.name,
    required this.imageUrl,
    required this.onTap,
  });

  final String name;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _PressableCard(
      onTap: onTap,
      child: Container(
        width: 250,
        clipBehavior: Clip.antiAlias,
        decoration: _softDecoration(context, radius: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _DonationImage(
                imageUrl: imageUrl,
                icon: Icons.campaign_outlined,
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.18,
                        fontWeight: FontWeight.w900,
                        color: _textPrimary(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: _textSecondary(context),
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

class _DonationImage extends StatelessWidget {
  const _DonationImage({
    required this.imageUrl,
    required this.icon,
    this.fit = BoxFit.cover,
  });

  final String imageUrl;
  final IconData icon;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _placeholder();
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      errorWidget: (context, url, error) => _placeholder(),
      placeholder: (context, url) => _placeholder(loading: true),
    );
  }

  Widget _placeholder({bool loading = false}) {
    return Container(
      color: _green.withValues(alpha: 0.08),
      child: Center(
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                icon,
                color: _green.withValues(alpha: 0.72),
              ),
      ),
    );
  }
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title, subtitle: 'Loading donation options'),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: context.responsive.gridCrossAxisCount,
            childAspectRatio: 1.42,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) => Container(
            decoration: _softDecoration(context, radius: 22),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _green.withValues(alpha: 0.65),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.message, this.onRetry});

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _softDecoration(context, radius: 22),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              color: _green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _textPrimary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    color: _isDark(context)
                        ? AppColors.textPrimaryDark.withValues(alpha: 0.82)
                        : _textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          if (onRetry != null)
            IconButton(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              color: _green,
            ),
        ],
      ),
    );
  }
}

class _PressableCard extends StatefulWidget {
  const _PressableCard({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

BoxDecoration _softDecoration(
  BuildContext context, {
  double radius = AppRadius.large,
  Color? color,
  LinearGradient? gradient,
  Color? shadowColor,
}) {
  return BoxDecoration(
    color: gradient == null ? color ?? _card(context) : null,
    gradient: gradient,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: _border(context)),
    boxShadow: [
      BoxShadow(
        color: shadowColor ?? Colors.black.withValues(alpha: 0.055),
        blurRadius: 24,
        offset: const Offset(0, 10),
        spreadRadius: -10,
      ),
    ],
  );
}
