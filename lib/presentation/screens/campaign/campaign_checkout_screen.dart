import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/features/campaign/presentation/providers/campaign_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';
import 'package:share_plus/share_plus.dart';

const Color _kProgressGreen = AppColors.goldPrimary;

/// Checkout screen for main Campaign (from /api/campaigns). Same flow as Donation: details + Donate → Payment.
/// Fetches full campaign detail (including faq) on open; shows summary data immediately while loading.
class CampaignCheckoutScreen extends ConsumerWidget {
  const CampaignCheckoutScreen({
    super.key,
    required this.campaign,
    this.selectedCategoryId,
    this.selectedCategoryName,
  });

  final Map<String, dynamic> campaign;

  /// Category chosen (from category → list flow) for fund allocation.
  final String? selectedCategoryId;
  final String? selectedCategoryName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = campaign['id'] as String? ?? '';

    // Fetch the full campaign detail (has faq, detailedDescription, isActive from portal, etc.)
    final detailAsync = ref.watch(campaignDetailProvider(id));

    // Merge: use full detail when loaded, otherwise fall back to the summary passed in.
    final data = detailAsync.maybeWhen(data: (d) => d, orElse: () => campaign);

    final title =
        data['title'] as String? ?? campaign['title'] as String? ?? 'Campaign';
    final shortDesc =
        data['shortDescription'] as String? ??
        campaign['shortDescription'] as String? ??
        '';
    final detailedDesc = data['detailedDescription'] as String? ?? '';
    final description = detailedDesc.isNotEmpty
        ? detailedDesc
        : shortDesc.isNotEmpty
        ? shortDesc
        : 'Support this cause with your donation. Every contribution helps.';
    final mainImage =
        data['mainImage'] as String? ?? campaign['mainImage'] as String? ?? '';
    final goalAmount =
        (data['goalAmount'] as num? ?? campaign['goalAmount'] as num?)
            ?.toDouble();
    final raisedAmount =
        (data['raisedAmount'] as num? ?? campaign['raisedAmount'] as num?)
            ?.toDouble();
    final donorCount =
        (data['donorCount'] as int?) ?? (campaign['donorCount'] as int?);
    final hasProgress =
        raisedAmount != null && goalAmount != null && goalAmount > 0;
    final progress = hasProgress
        ? (raisedAmount! / goalAmount!).clamp(0.0, 1.0)
        : 0.0;

    final endDateRaw =
        data['endDate'] as String? ?? campaign['endDate'] as String?;
    final endDate = _parseDate(endDateRaw);

    // FAQ only comes from the full detail response
    final faqItems = detailAsync.maybeWhen(
      data: (d) => _parseFaq(d['faq']),
      orElse: () => <_FaqEntry>[],
    );

    // Gallery images from the full detail response
    final galleryImages = detailAsync.maybeWhen(
      data: (d) => _parseGallery(d['galleryImages']),
      orElse: () => <String>[],
    );

    final isActive = (data['isActive'] as bool?) ?? true;
    final isFaqLoading = detailAsync.isLoading;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Campaign'),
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
            onPressed: () {
              Share.share(
                'Support "$title". Donate now and make a difference.',
                subject: title,
              );
            },
            tooltip: 'Share',
          ),
        ],
      ),
      // Fixed donate button at the bottom (hidden when campaign inactive)
      bottomNavigationBar: isActive
          ? _DonateBar(
              onDonate: () {
                context.push(
                  '/donation/payment',
                  extra: {
                    'organizationId': '',
                    'organizationName': title,
                    'category': selectedCategoryName ?? '',
                    'campaignId': id,
                    'campaignCategoryId': selectedCategoryId,
                    'campaignCategoryName': selectedCategoryName,
                  },
                );
              },
              primaryColor: context.primaryColor,
            )
          : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isActive)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: Colors.amber.shade800,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This campaign has ended. Thank you for your support.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.amber.shade900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _CampaignHero(
              imageUrl: mainImage,
              title: title,
              surfaceColor: context.surfaceColor,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  _ProgressCard(
                    progress: progress,
                    goalAmount: goalAmount,
                    amountRaised: raisedAmount,
                    donorCount: donorCount,
                    endDate: endDate,
                    textPrimary: context.textPrimary,
                    textSecondary: context.textSecondary,
                  ),
                  const SizedBox(height: 16),
                  _AboutCard(
                    description: description,
                    textPrimary: context.textPrimary,
                    textSecondary: context.textSecondary,
                    surfaceColor: context.surfaceColor,
                  ),
                  // Gallery images (before FAQ)
                  if (galleryImages.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _GallerySection(
                      images: galleryImages,
                      surfaceColor: context.surfaceColor,
                      primaryColor: context.primaryColor,
                      textPrimary: context.textPrimary,
                    ),
                  ],

                  // FAQ: show shimmer while loading, then real items, hide if empty
                  if (isFaqLoading) ...[
                    const SizedBox(height: 16),
                    _FaqLoadingShimmer(surfaceColor: context.surfaceColor),
                  ] else if (faqItems.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _FaqCard(
                      items: faqItems,
                      textPrimary: context.textPrimary,
                      textSecondary: context.textSecondary,
                      surfaceColor: context.surfaceColor,
                      primaryColor: context.primaryColor,
                    ),
                  ],
                  if (selectedCategoryName != null &&
                      selectedCategoryName!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.folder_rounded,
                          size: 20,
                          color: context.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Funds allocated to: $selectedCategoryName',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: context.textSecondary),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  static List<String> _parseGallery(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<String>().where((u) => u.isNotEmpty).toList();
    }
    return [];
  }

  static List<_FaqEntry> _parseFaq(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map(
            (e) => _FaqEntry(
              question: (e['question'] as String?) ?? '',
              answer: (e['answer'] as String?) ?? '',
            ),
          )
          .where((e) => e.question.isNotEmpty)
          .toList();
    }
    return [];
  }
}

// ---------------------------------------------------------------------------
// Fixed bottom donate bar
// ---------------------------------------------------------------------------

class _DonateBar extends StatelessWidget {
  const _DonateBar({required this.onDonate, required this.primaryColor});

  final VoidCallback onDonate;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: onDonate,
            icon: const Icon(Icons.favorite_border_rounded, size: 22),
            label: const Text(
              'Donate',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero image
// ---------------------------------------------------------------------------

class _CampaignHero extends StatelessWidget {
  const _CampaignHero({
    required this.imageUrl,
    required this.title,
    required this.surfaceColor,
  });

  final String imageUrl;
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
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  height: 1.1,
                ),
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
          Icons.campaign_rounded,
          size: 56,
          color: Colors.grey.shade400,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Progress card (with optional end date)
// ---------------------------------------------------------------------------

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.progress,
    required this.goalAmount,
    required this.amountRaised,
    required this.donorCount,
    required this.endDate,
    required this.textPrimary,
    required this.textSecondary,
  });

  final double progress;
  final double? goalAmount;
  final double? amountRaised;
  final int? donorCount;
  final DateTime? endDate;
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
                  fontWeight: FontWeight.bold,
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
                  color: _kProgressGreen,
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
              backgroundColor: _kProgressGreen.withValues(alpha: 0.12),
              valueColor: const AlwaysStoppedAnimation<Color>(_kProgressGreen),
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
          if (endDate != null) ...[
            const SizedBox(height: 16),
            Divider(color: Colors.grey.shade200, height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.event_rounded, size: 16, color: textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Campaign ends: ${DateFormat('d MMM yyyy').format(endDate!)}',
                  style: TextStyle(fontSize: 13, color: textSecondary),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Metric tile
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// About This Cause card
// ---------------------------------------------------------------------------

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
              fontWeight: FontWeight.bold,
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

// ---------------------------------------------------------------------------
// FAQ loading shimmer placeholder
// ---------------------------------------------------------------------------

class _FaqLoadingShimmer extends StatelessWidget {
  const _FaqLoadingShimmer({required this.surfaceColor});
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: premiumCardDecoration(color: surfaceColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 180,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(
            2,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FAQ card
// ---------------------------------------------------------------------------

class _FaqEntry {
  const _FaqEntry({required this.question, required this.answer});
  final String question;
  final String answer;
}

// ─────────────────────────────────────────────────────────────────────────────
// Gallery section
// ─────────────────────────────────────────────────────────────────────────────

class _GallerySection extends StatefulWidget {
  final List<String> images;
  final Color surfaceColor;
  final Color primaryColor;
  final Color textPrimary;

  const _GallerySection({
    required this.images,
    required this.surfaceColor,
    required this.primaryColor,
    required this.textPrimary,
  });

  @override
  State<_GallerySection> createState() => _GallerySectionState();
}

class _GallerySectionState extends State<_GallerySection> {
  late final PageController _pageController;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final single = images.length == 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.goldFaint),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Icon(
                  Icons.photo_library_rounded,
                  size: 20,
                  color: widget.primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  'Gallery',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: widget.textPrimary,
                  ),
                ),
                if (!single) ...[
                  const Spacer(),
                  Text(
                    '${_current + 1} / ${images.length}',
                    style: TextStyle(
                      fontSize: 12,
                      color: widget.textPrimary.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Carousel
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: single
                    ? CachedNetworkImage(
                        imageUrl: images[0],
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            Container(color: Colors.black12),
                        errorWidget: (_, __, ___) => Container(
                          color: Colors.grey.shade200,
                          child: const Icon(
                            Icons.broken_image_rounded,
                            size: 36,
                            color: Colors.grey,
                          ),
                        ),
                      )
                    : PageView.builder(
                        controller: _pageController,
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _current = i),
                        itemBuilder: (context, i) => CachedNetworkImage(
                          imageUrl: images[i],
                          fit: BoxFit.cover,
                          placeholder: (_, __) =>
                              Container(color: Colors.black12),
                          errorWidget: (_, __, ___) => Container(
                            color: Colors.grey.shade200,
                            child: const Icon(
                              Icons.broken_image_rounded,
                              size: 36,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
              ),

              // Dot indicators
              if (!single)
                Positioned(
                  bottom: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(images.length, (i) {
                      final active = i == _current;
                      return GestureDetector(
                        onTap: () => _pageController.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 20 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: active
                                ? widget.primaryColor
                                : Colors.white.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),

              // Left / right arrow buttons
              if (!single) ...[
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _ArrowButton(
                      icon: Icons.chevron_left_rounded,
                      primaryColor: widget.primaryColor,
                      onTap: _current > 0
                          ? () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            )
                          : null,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _ArrowButton(
                      icon: Icons.chevron_right_rounded,
                      primaryColor: widget.primaryColor,
                      onTap: _current < images.length - 1
                          ? () => _pageController.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color primaryColor;

  const _ArrowButton({
    required this.icon,
    required this.primaryColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _FaqCard extends StatefulWidget {
  const _FaqCard({
    required this.items,
    required this.textPrimary,
    required this.textSecondary,
    required this.surfaceColor,
    required this.primaryColor,
  });

  final List<_FaqEntry> items;
  final Color textPrimary;
  final Color textSecondary;
  final Color surfaceColor;
  final Color primaryColor;

  @override
  State<_FaqCard> createState() => _FaqCardState();
}

class _FaqCardState extends State<_FaqCard> {
  late final List<bool> _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = List.filled(widget.items.length, false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              children: [
                Icon(
                  Icons.help_outline_rounded,
                  size: 20,
                  color: widget.primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  'Frequently Asked Questions',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: widget.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.items.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: Colors.grey.shade200),
            itemBuilder: (context, i) {
              final item = widget.items[i];
              return _FaqTile(
                question: item.question,
                answer: item.answer,
                isExpanded: _expanded[i],
                primaryColor: widget.primaryColor,
                textPrimary: widget.textPrimary,
                textSecondary: widget.textSecondary,
                onTap: () => setState(() => _expanded[i] = !_expanded[i]),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.question,
    required this.answer,
    required this.isExpanded,
    required this.primaryColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.onTap,
  });

  final String question;
  final String answer;
  final bool isExpanded;
  final Color primaryColor;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    question,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: isExpanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 8),
              Text(
                answer,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
