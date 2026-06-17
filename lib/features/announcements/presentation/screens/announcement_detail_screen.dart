import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../providers/announcements_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';

class AnnouncementDetailScreen extends ConsumerStatefulWidget {
  const AnnouncementDetailScreen({super.key, required this.announcementId});

  final String announcementId;

  @override
  ConsumerState<AnnouncementDetailScreen> createState() =>
      _AnnouncementDetailScreenState();
}

class _AnnouncementDetailScreenState
    extends ConsumerState<AnnouncementDetailScreen> {
  bool _markedRead = false;

  @override
  void initState() {
    super.initState();
    // Mark as read after first frame so we have the context
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  Future<void> _markRead() async {
    if (_markedRead) return;
    _markedRead = true;
    try {
      await ref
          .read(announcementsServiceProvider)
          .markAsRead(widget.announcementId);
    } catch (_) {
      // Non-critical — ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(
      announcementDetailProvider(widget.announcementId),
    );
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ResponsiveMaxWidth(
        child: detailAsync.when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(
          appBar: AppBar(title: const Text('Announcement')),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: colorScheme.error),
                const SizedBox(height: 12),
                const Text('Failed to load announcement.'),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => ref.invalidate(
                    announcementDetailProvider(widget.announcementId),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (announcement) =>
            _AnnouncementDetailContent(announcement: announcement),
        ),
      ),
    );
  }
}

class _AnnouncementDetailContent extends StatefulWidget {
  const _AnnouncementDetailContent({required this.announcement});

  final Map<String, dynamic> announcement;

  @override
  State<_AnnouncementDetailContent> createState() =>
      _AnnouncementDetailContentState();
}

class _AnnouncementDetailContentState
    extends State<_AnnouncementDetailContent> {
  int _currentImageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final announcement = widget.announcement;
    final title = announcement['title'] as String? ?? '';
    final summary = announcement['summary'] as String? ?? '';
    final body = announcement['body'] as String? ?? '';
    final category = announcement['category'] as String? ?? 'general';
    final isPinned = announcement['isPinned'] == true;
    final publishedAt = announcement['publishedAt'] as String?;
    final images =
        (announcement['images'] as List?)?.map((e) => e as String).toList() ??
        [];

    String formattedDate = '';
    if (publishedAt != null) {
      final dt = DateTime.tryParse(publishedAt);
      if (dt != null) {
        formattedDate = DateFormat('d MMMM yyyy, h:mm a').format(dt.toLocal());
      }
    }

    return CustomScrollView(
      slivers: [
        // Collapsible app bar with optional hero image
        SliverAppBar(
          expandedHeight: images.isNotEmpty ? 240 : 0,
          pinned: true,
          backgroundColor: Colors.transparent,
          foregroundColor: colorScheme.onSurface,
          flexibleSpace: images.isNotEmpty
              ? FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        itemCount: images.length,
                        onPageChanged: (i) =>
                            setState(() => _currentImageIndex = i),
                        itemBuilder: (context, index) {
                          return CachedNetworkImage(
                            imageUrl: images[index],
                            fit: BoxFit.cover,
                            placeholder: (_, __) =>
                                Container(color: AppColors.bgSubtle),
                            errorWidget: (_, __, ___) => Container(
                              color: AppColors.bgSubtle,
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                color: AppColors.goldPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                      // Page indicator dots
                      if (images.length > 1)
                        Positioned(
                          bottom: 12,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              images.length,
                              (i) => AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                width: i == _currentImageIndex ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == _currentImageIndex
                                      ? Colors.white
                                      : Colors.white.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : null,
        ),

        // Content
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category chip + pinned badge
                Row(
                  children: [
                    _CategoryChip(category: category),
                    if (isPinned) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgSubtle,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.push_pin_rounded,
                              size: 12,
                              color: AppColors.goldPrimary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Pinned',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.goldPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 16),

                // Title
                Text(
                  title,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),

                if (formattedDate.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        formattedDate,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 20),
                Divider(color: AppColors.goldFaint.withOpacity(0.5)),
                const SizedBox(height: 20),

                // Summary (highlighted if present)
                if (summary.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      summary,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontStyle: FontStyle.italic,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Full description
                if (body.isNotEmpty)
                  Text(
                    body,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurface.withOpacity(0.87),
                      height: 1.7,
                    ),
                  ),

                // Images gallery (thumbnails if more than 1 image)
                if (images.length > 1) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Images',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 80,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: images[index],
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});
  final String category;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final (label, icon, bgColor, textColor) = _style(category, colorScheme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  (String, IconData, Color, Color) _style(String cat, ColorScheme cs) {
    switch (cat) {
      case 'promotion':
        return (
          'Promotion',
          Icons.local_offer_rounded,
          cs.tertiaryContainer,
          cs.onTertiaryContainer,
        );
      case 'updates':
        return (
          'Updates',
          Icons.update_rounded,
          AppColors.bgSubtle,
          AppColors.goldPrimary,
        );
      case 'maintenance':
        return (
          'Maintenance',
          Icons.build_rounded,
          AppColors.softGoldFaint,
          AppColors.warning,
        );
      case 'alerts':
        return (
          'Alerts',
          Icons.warning_amber_rounded,
          Colors.red.shade100,
          Colors.red.shade800,
        );
      default:
        return (
          'General',
          Icons.campaign_rounded,
          cs.secondaryContainer,
          cs.onSecondaryContainer,
        );
    }
  }
}
