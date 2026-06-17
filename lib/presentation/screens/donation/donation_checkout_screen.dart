import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Fundraising campaign page: details only (hero, progress, about). Donate Now goes to payment section.
/// When user selected a campaign, [campaignId], [campaignName], [campaign] are set.
class DonationCheckoutScreen extends ConsumerWidget {
  const DonationCheckoutScreen({
    super.key,
    required this.organizationId,
    required this.organizationName,
    required this.category,
    this.organization,
    this.campaignId,
    this.campaignName,
    this.campaign,
  });

  final String organizationId;
  final String organizationName;
  final String category;

  /// Optional full organization/campaign map (from list or API) for hero, progress, about.
  final Map<String, dynamic>? organization;

  /// When user selected a donation campaign, link the donation to it.
  final String? campaignId;
  final String? campaignName;
  final Map<String, dynamic>? campaign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgAsync = ref.watch(donationOrganizationProvider(organizationId));
    return _DonationCheckoutContent(
      organizationId: organizationId,
      organizationName: organizationName,
      category: category,
      organization: orgAsync.valueOrNull ?? organization,
      campaignId: campaignId,
      campaignName: campaignName,
      campaign: campaign,
    );
  }
}

const Color _progressGreen = AppColors.goldPrimary;

class _DonationCheckoutContent extends StatelessWidget {
  const _DonationCheckoutContent({
    required this.organizationId,
    required this.organizationName,
    required this.category,
    this.organization,
    this.campaignId,
    this.campaignName,
    this.campaign,
  });

  final String organizationId;
  final String organizationName;
  final String category;
  final Map<String, dynamic>? organization;
  final String? campaignId;
  final String? campaignName;
  final Map<String, dynamic>? campaign;

  void _shareCampaign(BuildContext context) {
    final title = organizationName;
    final cat = category.isNotEmpty ? category : 'Fundraising';
    Share.share(
      'Support "$title" ($cat). Donate now and make a difference.',
      subject: title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final org = organization;
    final camp = campaign;
    final imageUrl = camp != null
        ? (camp['imageUrl'] as String? ?? '')
        : (org != null
              ? (org['imageUrl'] as String? ??
                    org['mainImage'] as String? ??
                    '')
              : '');
    final description = camp != null
        ? (camp['description'] as String? ?? '')
        : (org != null
              ? (org['detailedDescription'] as String? ??
                    org['description'] as String? ??
                    org['shortDescription'] as String? ??
                    '')
              : '');
    final amountRaised = camp != null
        ? (camp['totalRaised'] as num?)?.toDouble()
        : (org != null
              ? (org['amountRaised'] as num? ?? org['raisedAmount'] as num?)
                    ?.toDouble()
              : null);
    final goalAmount = camp != null
        ? (camp['goalAmount'] as num?)?.toDouble()
        : (org != null ? (org['goalAmount'] as num?)?.toDouble() : null);
    final donorCount = org != null
        ? (org['donorCount'] as int? ?? org['donorsCount'] as int?)
        : null;
    final hasProgress =
        amountRaised != null && goalAmount != null && goalAmount > 0;
    final progress = hasProgress
        ? (amountRaised! / goalAmount!).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Organization'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _shareCampaign(context),
            tooltip: 'Share',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero: banner image, category chip, title
            _CampaignHero(
              imageUrl: imageUrl,
              category: category,
              title: organizationName,
              surfaceColor: context.surfaceColor,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  // Fundraising Progress card
                  _ProgressCard(
                    progress: progress,
                    goalAmount: goalAmount,
                    amountRaised: amountRaised,
                    donorCount: donorCount,
                    textPrimary: context.textPrimary,
                    textSecondary: context.textSecondary,
                  ),
                  const SizedBox(height: 16),
                  // About This Cause card
                  _AboutCard(
                    description: description.isNotEmpty
                        ? description
                        : 'Support this cause with your donation. Every contribution helps.',
                    textPrimary: context.textPrimary,
                    textSecondary: context.textSecondary,
                    surfaceColor: context.surfaceColor,
                  ),
                  const SizedBox(height: 24),
                  // Donations → goes to payment section
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () {
                        context.push(
                          '/donation/payment',
                          extra: {
                            'organizationId': organizationId,
                            'organizationName': organizationName,
                            'category': category,
                            if (campaignId != null && campaignId!.isNotEmpty)
                              'organizationCampaignId': campaignId,
                          },
                        );
                      },
                      icon: const Icon(Icons.favorite_border_rounded, size: 22),
                      label: const Text(
                        'Donations',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: context.primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignHero extends StatelessWidget {
  const _CampaignHero({
    required this.imageUrl,
    required this.category,
    required this.title,
    required this.surfaceColor,
  });

  final String imageUrl;
  final String category;
  final String title;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          alignment: Alignment.bottomLeft,
          children: [
            SizedBox(
              height: 218,
              width: double.infinity,
              child: imageUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => _placeholder(surfaceColor),
                      errorWidget: (_, __, ___) => _placeholder(surfaceColor),
                    )
                  : _placeholder(surfaceColor),
            ),
            Container(
              height: 218,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    AppColors.goldDeep.withValues(alpha: 0.78),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (category.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        category,
                        style: const TextStyle(
                          color: AppColors.goldPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  if (category.isNotEmpty) const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      height: 1.08,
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

  Widget _placeholder(Color surfaceColor) {
    return Container(
      color: AppColors.bgSubtle,
      child: Center(
        child: Icon(
          Icons.volunteer_activism_rounded,
          size: 56,
          color: Colors.grey.shade400,
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.progress,
    required this.goalAmount,
    required this.amountRaised,
    required this.donorCount,
    required this.textPrimary,
    required this.textSecondary,
  });

  final double progress;
  final double? goalAmount;
  final double? amountRaised;
  final int? donorCount;
  final Color textPrimary;
  final Color textSecondary;

  static String _formatAmount(double value) {
    final int v = value.round();
    if (v >= 1000) {
      final s = v.toString();
      final buf = StringBuffer('Br ');
      for (int i = 0; i < s.length; i++) {
        if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
        buf.write(s[i]);
      }
      return buf.toString();
    }
    return formatAppMoney(v.toDouble(), kAppDefaultCurrency);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: premiumCardDecoration(color: context.surfaceColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Fundraising Progress',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                ),
              ),
              Text(
                goalAmount != null && goalAmount! > 0
                    ? _formatAmount(goalAmount!)
                    : '—',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _progressGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: _progressGreen.withValues(alpha: 0.12),
              valueColor: const AlwaysStoppedAnimation<Color>(_progressGreen),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Metric(
                icon: Icons.account_balance_wallet_rounded,
                value: amountRaised != null
                    ? _formatAmount(amountRaised!)
                    : '—',
                label: 'Raised',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              _Metric(
                icon: Icons.people_rounded,
                value: donorCount != null ? '$donorCount' : '—',
                label: 'Donors',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.value,
    required this.label,
    required this.textPrimary,
    required this.textSecondary,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 24, color: textSecondary),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: textSecondary)),
      ],
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({
    required this.description,
    required this.textPrimary,
    required this.textSecondary,
    required this.surfaceColor,
  });

  final String description;
  final Color textPrimary;
  final Color textSecondary;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: premiumCardDecoration(color: surfaceColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'About This Cause',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: TextStyle(fontSize: 14, height: 1.45, color: textSecondary),
          ),
        ],
      ),
    );
  }
}
