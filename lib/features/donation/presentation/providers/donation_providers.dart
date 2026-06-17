import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/donation_service.dart';

export '../../data/donation_service.dart' show SadaqaRecipientsPublicData;

final donationServiceProvider = Provider<DonationService>((ref) {
  final auth = ref.watch(authServiceProvider);
  return DonationService(auth);
});

final donationOrganizationsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
      final service = ref.watch(donationServiceProvider);
      return service.getOrganizations();
    });

/// Organizations filtered by category (for donation flow step 2).
final donationOrganizationsByCategoryProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      category,
    ) async {
      final service = ref.watch(donationServiceProvider);
      return service.getOrganizations(category: category);
    });

/// Featured organizations (for Favorite categories section on donation screen). Fetched from backend/portal.
final donationFeaturedOrganizationsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
      final service = ref.watch(donationServiceProvider);
      return service.getFeaturedOrganizations();
    });

/// Donation campaigns for an organization (user selects one, then donates).
final donationCampaignsForOrganizationProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      organizationId,
    ) async {
      final service = ref.watch(donationServiceProvider);
      return service.getDonationCampaigns(organizationId);
    });

/// Featured donation campaigns (starred in portal). Shown in the bottom carousel on donation screen.
final donationFeaturedCampaignsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
      final service = ref.watch(donationServiceProvider);
      return service.getFeaturedDonationCampaigns();
    });

/// All donation campaigns from the portal (Create Donation Campaign). Used in Campaign tab.
final donationAllCampaignsProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) async {
    final service = ref.watch(donationServiceProvider);
    return service.getAllDonationCampaigns();
  },
);

/// Single organization/campaign details (for campaign-style checkout page).
final donationOrganizationProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((
      ref,
      organizationId,
    ) async {
      final service = ref.watch(donationServiceProvider);
      return service.getOrganization(organizationId);
    });

final donationCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(donationServiceProvider);
  return service.getCategories();
});

final donationCarouselsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(donationServiceProvider);
  return service.getCarousels();
});

final donationPaymentMethodsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
      final service = ref.watch(donationServiceProvider);
      return service.getPaymentMethods();
    });

/// Active beneficiaries from Community Admin → Sadaqa → Recipients (shown on Sadaqa give screen).
final sadaqaRecipientsPublicProvider =
    FutureProvider<SadaqaRecipientsPublicData>((ref) async {
      final service = ref.watch(donationServiceProvider);
      return service.getSadaqaRecipientsPublic();
    });

/// Donations made by the currently logged-in user.
/// Falls back to empty when user identity is unavailable.
final myDonationsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(donationServiceProvider);
  final user = await ref.watch(authUserProvider.future);
  final email = user?['email']?.toString().trim().toLowerCase() ?? '';
  final id = user?['id']?.toString().trim() ?? '';
  final rows = await service.getDonations(
    search: email.isNotEmpty ? email : null,
  );
  return rows.where((d) {
    final donorEmail = d['donorEmail']?.toString().trim().toLowerCase() ?? '';
    final donorId = d['donorId']?.toString().trim() ?? '';
    if (email.isNotEmpty && donorEmail == email) return true;
    if (id.isNotEmpty && donorId == id) return true;
    return false;
  }).toList();
});

/// Sadaqa-only donations for the logged-in user (app standalone Sadaqa / beneficiary flow).
final mySadaqaDonationsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final service = ref.watch(donationServiceProvider);
  final user = await ref.watch(authUserProvider.future);
  final email = user?['email']?.toString().trim().toLowerCase() ?? '';
  final id = user?['id']?.toString().trim() ?? '';
  final rows = await service.getDonations(
    search: email.isNotEmpty ? email : null,
    sadaqaOnly: true,
  );
  return rows.where((d) {
    final donorEmail = d['donorEmail']?.toString().trim().toLowerCase() ?? '';
    final donorId = d['donorId']?.toString().trim() ?? '';
    if (email.isNotEmpty && donorEmail == email) return true;
    if (id.isNotEmpty && donorId == id) return true;
    return false;
  }).toList();
});

/// Captures choices from [SadaqaGiveScreen]; consumed when [DonationPaymentScreen] opens.
class SadaqaGiftDraft {
  const SadaqaGiftDraft({
    required this.amount,
    required this.recurring,
    this.recurringFrequency,
    this.distributionMethod,
    this.amountPerDay,
    this.numberOfDays,
    this.selectedRecipients = const [],

    /// Same order as [selectedRecipients]. When length matches and >1, sent as metadata for split.
    this.recipientAmounts,
  });

  final double amount;
  final bool recurring;

  /// `daily` | `weekly` | `monthly`
  final String? recurringFrequency;

  /// `instant` | `dailySpread` | `weeklySpread`
  final String? distributionMethod;
  final double? amountPerDay;
  final int? numberOfDays;

  /// Portal beneficiaries chosen on the Sadaqa People screen (empty = optional / none).
  final List<Map<String, dynamic>> selectedRecipients;

  /// Per-recipient amounts for multi-beneficiary one-time checkout; must sum to [amount].
  final List<double>? recipientAmounts;

  List<String> get recipientIds => selectedRecipients
      .map((r) => r['id']?.toString())
      .whereType<String>()
      .where((id) => id.isNotEmpty)
      .toList();

  String get displayRecipientLabel {
    if (selectedRecipients.isEmpty) return '';
    if (selectedRecipients.length == 1) {
      return (selectedRecipients.first['name'] as String?)?.trim() ??
          'Beneficiary';
    }
    final names = selectedRecipients
        .map((r) => (r['name'] as String?)?.trim())
        .whereType<String>()
        .where((n) => n.isNotEmpty)
        .take(3)
        .toList();
    final head = names.join(', ');
    if (selectedRecipients.length <= 3) return head;
    return '$head (+${selectedRecipients.length - 3} more)';
  }

  /// Category · cause · line — from first selected row (payment banner detail).
  String get primaryRecipientDetailLine {
    if (selectedRecipients.isEmpty) return '';
    final r = selectedRecipients.first;
    final cat = (r['categoryName'] as String?)?.trim() ?? '';
    final cause = (r['linkedCause'] as String?)?.trim() ?? '';
    final loc = (r['location'] as String?)?.trim() ?? '';
    final parts = <String>[];
    if (cat.isNotEmpty) parts.add(cat);
    if (cause.isNotEmpty) parts.add(cause);
    if (loc.isNotEmpty) parts.add(loc);
    return parts.join(' · ');
  }
}

final sadaqaGiftDraftProvider = StateProvider<SadaqaGiftDraft?>((ref) => null);

/// Beneficiaries toggled on the Sadaqa People screen; payment is split equally when several are chosen (one-time).
final sadaqaSelectedRecipientsProvider =
    StateProvider<List<Map<String, dynamic>>>((ref) => []);
