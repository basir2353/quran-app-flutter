import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/campaign_service.dart';

final campaignServiceProvider = Provider<CampaignService>((ref) {
  final auth = ref.watch(authServiceProvider);
  return CampaignService(auth);
});

/// Campaign categories for the Campaign tab (from /api/campaigns/categories).
final campaignCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(campaignServiceProvider);
  return service.getCategories();
});

final publishedCampaignsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(campaignServiceProvider);
  return service.getCampaigns();
});

/// Published campaigns filtered by category slug (for "campaigns in this category" screen).
final publishedCampaignsByCategoryProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      categorySlug,
    ) async {
      final service = ref.watch(campaignServiceProvider);
      return service.getCampaigns(categorySlug: categorySlug);
    });

/// Full campaign detail by ID — includes faq, detailedDescription, isActive, and all rich fields.
/// autoDispose so we refetch when user opens the screen (gets latest active/inactive from portal).
final campaignDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, campaignId) async {
      final service = ref.watch(campaignServiceProvider);
      return service.getCampaignById(campaignId);
    });
