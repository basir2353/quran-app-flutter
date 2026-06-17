import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/features/campaign/presentation/providers/campaign_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Progress green for campaign cards (matches campaign checkout).
const _kProgressGreen = AppColors.goldPrimary;

/// Campaigns in the selected category. Same flow as Donation: category → list (this) → checkout.
class CampaignListScreen extends ConsumerWidget {
  const CampaignListScreen({
    super.key,
    required this.categoryId,
    required this.categorySlug,
    required this.categoryName,
  });

  final String categoryId;
  final String categorySlug;
  final String categoryName;

  static String _formatCurrency(num? value) {
    if (value == null) return '—';
    return formatAppMoney(value.toDouble(), kAppDefaultCurrency);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaignsAsync = ref.watch(
      publishedCampaignsByCategoryProvider(categorySlug),
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: Text(categoryName),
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
          if (campaigns.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.campaign_rounded,
                      size: 64,
                      color: context.primaryColor.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No campaigns in this category yet.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      label: const Text('Back to categories'),
                    ),
                  ],
                ),
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PremiumFlowHeader(
                  title: categoryName,
                  subtitle: 'Choose a campaign to view details and donate.',
                  icon: Icons.campaign_outlined,
                ),
                const SizedBox(height: 24),
                ...campaigns.map((c) {
                  final title = c['title'] as String? ?? 'Campaign';
                  final shortDesc = c['shortDescription'] as String? ?? '';
                  final goal = (c['goalAmount'] as num?)?.toDouble();
                  final raised = (c['raisedAmount'] as num?)?.toDouble();
                  final mainImage = c['mainImage'] as String? ?? '';
                  final hasProgress =
                      raised != null && goal != null && goal > 0;
                  final progress = hasProgress
                      ? (raised! / goal).clamp(0.0, 1.0)
                      : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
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
                        borderRadius: BorderRadius.circular(22),
                        child: Ink(
                          decoration: premiumCardDecoration(
                            color: context.surfaceColor,
                            radius: 22,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(22),
                                ),
                                child: SizedBox(
                                  height: 160,
                                  width: double.infinity,
                                  child: mainImage.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: mainImage,
                                          fit: BoxFit.cover,
                                          placeholder: (_, __) => Container(
                                            color: AppColors.bgSubtle,
                                            child: Icon(
                                              Icons.campaign_rounded,
                                              color: context.primaryColor,
                                              size: 48,
                                            ),
                                          ),
                                          errorWidget: (_, __, ___) =>
                                              Container(
                                                color: AppColors.bgSubtle,
                                                child: Icon(
                                                  Icons.campaign_rounded,
                                                  color: context.primaryColor,
                                                  size: 48,
                                                ),
                                              ),
                                        )
                                      : Container(
                                          color: AppColors.bgSubtle,
                                          child: Icon(
                                            Icons.campaign_rounded,
                                            color: context.primaryColor,
                                            size: 48,
                                          ),
                                        ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: context.textPrimary,
                                          ),
                                    ),
                                    if (shortDesc.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        shortDesc,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: context.textSecondary,
                                              height: 1.35,
                                            ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 8,
                                        backgroundColor: _kProgressGreen
                                            .withValues(alpha: 0.12),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                              _kProgressGreen,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _formatCurrency(
                                            raised != null ? raised : null,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: _kProgressGreen,
                                          ),
                                        ),
                                        Text(
                                          'Raised of ${_formatCurrency(goal)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: context.textSecondary,
                                              ),
                                        ),
                                      ],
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
                }),
              ],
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
                  'Could not load campaigns. Please try again.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  label: const Text('Back to categories'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
