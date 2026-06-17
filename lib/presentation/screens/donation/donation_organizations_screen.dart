import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Accent green for progress/amounts to match reference design
const Color _progressGreen = AppColors.goldPrimary;

/// Step 2: Select organization within the chosen category. Data from backend.
/// Design: header, search bar, list of cards with image, title, description, progress bar, amounts.
class DonationOrganizationsScreen extends ConsumerStatefulWidget {
  const DonationOrganizationsScreen({super.key, required this.category});

  final String category;

  @override
  ConsumerState<DonationOrganizationsScreen> createState() =>
      _DonationOrganizationsScreenState();
}

class _DonationOrganizationsScreenState
    extends ConsumerState<DonationOrganizationsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orgsAsync = ref.watch(
      donationOrganizationsByCategoryProvider(widget.category),
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Select organization'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: orgsAsync.when(
        data: (organizations) {
          final activeOrgs = organizations
              .where(
                (o) =>
                    o['isActive'] == true && o['approvalStatus'] == 'approved',
              )
              .toList();

          final filtered = _searchQuery.isEmpty
              ? activeOrgs
              : activeOrgs.where((o) {
                  final name = (o['name'] as String? ?? '').toLowerCase();
                  final desc = (o['description'] as String? ?? '')
                      .toLowerCase();
                  final q = _searchQuery.toLowerCase();
                  return name.contains(q) || desc.contains(q);
                }).toList();

          if (activeOrgs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.volunteer_activism_rounded,
                      size: 48,
                      color: context.primaryColor.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No organizations found for "${widget.category}".',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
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

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PremiumFlowHeader(
                      title: widget.category,
                      subtitle: 'Choose a verified partner to support.',
                      icon: Icons.verified_user_outlined,
                    ),
                    const SizedBox(height: 16),
                    _SearchBar(
                      controller: _searchController,
                      hint: 'Search organizations',
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      backgroundColor: context.surfaceColor,
                      textColor: context.textPrimary,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final org = filtered[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _OrganizationCard(
                        organization: org,
                        onTap: () {
                          final id = org['id'] as String? ?? '';
                          final name = org['name'] as String? ?? 'Unknown';
                          final cat = org['category'] as String? ?? '';
                          context.push(
                            '/donation/campaigns',
                            extra: {
                              'organizationId': id,
                              'organizationName': name,
                              'category': cat,
                              'organization': org,
                            },
                          );
                        },
                        surfaceColor: context.surfaceColor,
                        textPrimary: context.textPrimary,
                        textSecondary: context.textSecondary,
                      ),
                    );
                  },
                ),
              ),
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
                Text('Error: $err', textAlign: TextAlign.center),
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

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.backgroundColor,
    required this.textColor,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: textColor.withValues(alpha: 0.5)),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: textColor.withValues(alpha: 0.6),
        ),
        filled: true,
        fillColor: backgroundColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.goldFaint),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.goldFaint),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _progressGreen, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      style: TextStyle(color: textColor, fontSize: 16),
    );
  }
}

class _OrganizationCard extends StatelessWidget {
  const _OrganizationCard({
    required this.organization,
    required this.onTap,
    required this.surfaceColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  final Map<String, dynamic> organization;
  final VoidCallback onTap;
  final Color surfaceColor;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final name = organization['name'] as String? ?? 'Unknown';
    final description =
        organization['description'] as String? ??
        organization['summary'] as String? ??
        '';
    final imageUrl =
        organization['imageUrl'] as String? ??
        organization['image'] as String? ??
        '';
    final amountRaised = (organization['amountRaised'] as num?)?.toDouble();
    final goalAmount = (organization['goalAmount'] as num?)?.toDouble();
    final hasProgress =
        amountRaised != null && goalAmount != null && goalAmount > 0;
    final progress = hasProgress
        ? (amountRaised / goalAmount).clamp(0.0, 1.0)
        : 0.0;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: premiumCardDecoration(color: surfaceColor, radius: 22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 160,
                  width: double.infinity,
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: AppColors.bgSubtle,
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          errorWidget: (context, url, error) =>
                              _PlaceholderImage(),
                        )
                      : const _PlaceholderImage(),
                ),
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
                            backgroundColor: Colors.grey.shade300,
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
                              _formatAmount(amountRaised!),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: _progressGreen,
                              ),
                            ),
                            Text(
                              'Raised of ${_formatAmount(goalAmount!)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: onTap,
                          icon: const Icon(
                            Icons.volunteer_activism_rounded,
                            size: 20,
                          ),
                          label: const Text('Donation'),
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
}

class _PlaceholderImage extends StatelessWidget {
  const _PlaceholderImage();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      color: AppColors.bgSubtle,
      child: Center(
        child: Icon(
          Icons.volunteer_activism_rounded,
          size: 48,
          color: AppColors.goldPrimary.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
