import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

const Color _progressGreen = AppColors.goldPrimary;

/// Step 2b: After selecting an organization, show its donation campaigns.
/// User selects a campaign (or "Donate to org" if none), then goes to checkout → payment.
class DonationCampaignsScreen extends ConsumerWidget {
  const DonationCampaignsScreen({
    super.key,
    required this.organizationId,
    required this.organizationName,
    required this.category,
    this.organization,
  });

  final String organizationId;
  final String organizationName;
  final String category;
  final Map<String, dynamic>? organization;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaignsAsync = ref.watch(
      donationCampaignsForOrganizationProvider(organizationId),
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Select campaign'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: campaignsAsync.when(
        data: (campaigns) {
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              PremiumFlowHeader(
                title: organizationName,
                subtitle:
                    'Choose a campaign to support, or give generally to the organization.',
                icon: Icons.campaign_outlined,
              ),
              const SizedBox(height: 20),
              if (campaigns.isEmpty) ...[
                _DonateToOrgCard(
                  organizationName: organizationName,
                  category: category,
                  organization: organization,
                  organizationId: organizationId,
                  surfaceColor: context.surfaceColor,
                  textPrimary: context.textPrimary,
                  textSecondary: context.textSecondary,
                ),
              ] else ...[
                ...campaigns.map(
                  (campaign) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _CampaignCard(
                      campaign: campaign,
                      organizationId: organizationId,
                      organizationName: organizationName,
                      category: category,
                      organization: organization,
                      surfaceColor: context.surfaceColor,
                      textPrimary: context.textPrimary,
                      textSecondary: context.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: _progressGreen),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Could not load campaigns: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('Back'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.campaign,
    required this.organizationId,
    required this.organizationName,
    required this.category,
    required this.organization,
    required this.surfaceColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  final Map<String, dynamic> campaign;
  final String organizationId;
  final String organizationName;
  final String category;
  final Map<String, dynamic>? organization;
  final Color surfaceColor;
  final Color textPrimary;
  final Color textSecondary;

  static String _formatAmount(num? n) {
    if (n == null) return formatAppMoney(0, kAppDefaultCurrency);
    return formatAppMoney(n.toDouble(), kAppDefaultCurrency);
  }

  @override
  Widget build(BuildContext context) {
    final name = campaign['name'] as String? ?? 'Campaign';
    final description = campaign['description'] as String? ?? '';
    final imageUrl = campaign['imageUrl'] as String? ?? '';
    final totalRaised = (campaign['totalRaised'] as num?)?.toDouble();
    final goalAmount = (campaign['goalAmount'] as num?)?.toDouble();
    final hasProgress =
        totalRaised != null && goalAmount != null && goalAmount > 0;
    final progress = hasProgress
        ? (totalRaised / goalAmount!).clamp(0.0, 1.0)
        : 0.0;
    final campaignId = campaign['id'] as String? ?? '';

    final displayOrg = organization != null
        ? Map<String, dynamic>.from(organization!)
        : <String, dynamic>{
            'id': organizationId,
            'name': organizationName,
            'category': category,
            'imageUrl': campaign['imageUrl'],
            'description': campaign['description'],
            'amountRaised': totalRaised,
            'goalAmount': goalAmount,
          };
    displayOrg['campaignId'] = campaignId;
    displayOrg['campaignName'] = name;
    displayOrg['campaign'] = campaign;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () {
          context.push(
            '/donation/checkout',
            extra: {
              'organizationId': organizationId,
              'organizationName': name,
              'category': category,
              'organization': displayOrg,
              'campaignId': campaignId,
              'campaignName': name,
              'campaign': campaign,
            },
          );
        },
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: premiumCardDecoration(color: surfaceColor, radius: 22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (imageUrl.isNotEmpty)
                  SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: AppColors.bgSubtle,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (_, __, ___) => _PlaceholderImage(),
                    ),
                  )
                else
                  SizedBox(height: 100, child: _PlaceholderImage()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: textPrimary,
                        ),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: textSecondary.withValues(alpha: 0.9),
                            height: 1.35,
                          ),
                        ),
                      ],
                      if (hasProgress) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: AppColors.goldPrimary.withValues(
                              alpha: 0.12,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              _progressGreen,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatAmount(totalRaised),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: _progressGreen,
                              ),
                            ),
                            Text(
                              'Raised of ${_formatAmount(goalAmount)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            context.push(
                              '/donation/checkout',
                              extra: {
                                'organizationId': organizationId,
                                'organizationName': name,
                                'category': category,
                                'organization': displayOrg,
                                'campaignId': campaignId,
                                'campaignName': name,
                                'campaign': campaign,
                              },
                            );
                          },
                          icon: const Icon(
                            Icons.volunteer_activism_rounded,
                            size: 20,
                          ),
                          label: const Text('Donate'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _progressGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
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
    );
  }
}

class _DonateToOrgCard extends StatelessWidget {
  const _DonateToOrgCard({
    required this.organizationName,
    required this.category,
    required this.organization,
    required this.organizationId,
    required this.surfaceColor,
    required this.textPrimary,
    required this.textSecondary,
    this.subtitle,
  });

  final String organizationName;
  final String category;
  final Map<String, dynamic>? organization;
  final String organizationId;
  final Color surfaceColor;
  final Color textPrimary;
  final Color textSecondary;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () {
          context.push(
            '/donation/checkout',
            extra: {
              'organizationId': organizationId,
              'organizationName': organizationName,
              'category': category,
              'organization': organization,
            },
          );
        },
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: premiumCardDecoration(color: surfaceColor, radius: 22),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Donate to $organizationName',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 14,
                      color: textSecondary.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      context.push(
                        '/donation/checkout',
                        extra: {
                          'organizationId': organizationId,
                          'organizationName': organizationName,
                          'category': category,
                          'organization': organization,
                        },
                      );
                    },
                    icon: const Icon(
                      Icons.volunteer_activism_rounded,
                      size: 20,
                    ),
                    label: const Text('Donate'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _progressGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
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

class _PlaceholderImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgSubtle,
      child: Icon(
        Icons.volunteer_activism_rounded,
        size: 48,
        color: AppColors.goldPrimary.withValues(alpha: 0.5),
      ),
    );
  }
}
