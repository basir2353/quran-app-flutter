import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/announcements_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Categories available for filtering. Must match backend values.
const _kCategories = [
  {'value': 'all', 'label': 'All'},
  {'value': 'general', 'label': 'General'},
  {'value': 'promotion', 'label': 'Promotion'},
  {'value': 'updates', 'label': 'Updates'},
  {'value': 'maintenance', 'label': 'Maintenance'},
  {'value': 'alerts', 'label': 'Alerts'},
];

class AnnouncementsListScreen extends ConsumerStatefulWidget {
  const AnnouncementsListScreen({super.key});

  @override
  ConsumerState<AnnouncementsListScreen> createState() =>
      _AnnouncementsListScreenState();
}

class _AnnouncementsListScreenState
    extends ConsumerState<AnnouncementsListScreen>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  String _selectedCategory = 'all';
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Clear stale search/category so API matches visible "All" + empty search.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _searchController.clear();
      setState(() => _selectedCategory = 'all');
      resetAnnouncementListFilters(ref);
      ref.invalidate(filteredAnnouncementsProvider);
    });
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) ref.invalidate(filteredAnnouncementsProvider);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(filteredAnnouncementsProvider);
    }
  }

  void _onSearchChanged(String value) {
    final trimmed = value.trim();
    ref
        .read(announcementsFilterProvider.notifier)
        .update(
          (s) => s.copyWith(
            search: trimmed.isEmpty ? null : trimmed,
            clearSearch: trimmed.isEmpty,
          ),
        );
  }

  void _onCategoryChanged(String category) {
    setState(() => _selectedCategory = category);
    final isAll = category == 'all';
    ref
        .read(announcementsFilterProvider.notifier)
        .update(
          (s) => s.copyWith(
            category: isAll ? null : category,
            clearCategory: isAll,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final announcementsAsync = ref.watch(filteredAnnouncementsProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Announcements'),
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search announcements…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.goldFaint),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.goldFaint),
                ),
              ),
            ),
          ),

          // Category chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _kCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _kCategories[index];
                final isSelected = _selectedCategory == cat['value'];
                return ChoiceChip(
                  label: Text(cat['label']!),
                  selected: isSelected,
                  onSelected: (_) => _onCategoryChanged(cat['value']!),
                  labelStyle: textTheme.labelSmall?.copyWith(
                    color: isSelected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                  selectedColor: colorScheme.primary,
                  backgroundColor: AppColors.bgSurface,
                  side: BorderSide.none,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 0,
                  ),
                  visualDensity: VisualDensity.compact,
                );
              },
            ),
          ),

          // List
          Expanded(
            child: announcementsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.campaign_outlined,
                      size: 48,
                      color: colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load announcements',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () =>
                          ref.invalidate(filteredAnnouncementsProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (announcements) {
                if (announcements.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.campaign_outlined,
                            size: 56,
                            color: colorScheme.onSurfaceVariant.withOpacity(
                              0.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No announcements',
                            style: textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Check back later for updates.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant.withOpacity(
                                0.7,
                              ),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(filteredAnnouncementsProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: announcements.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = announcements[index];
                      return _AnnouncementCard(
                        announcement: item,
                        onTap: () =>
                            context.push('/announcements/${item['id']}'),
                      );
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

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement, required this.onTap});

  final Map<String, dynamic> announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final isUnread = announcement['isRead'] != true;
    final isPinned = announcement['isPinned'] == true;
    final title = announcement['title'] as String? ?? '';
    final summary = announcement['summary'] as String? ?? '';
    final body = announcement['body'] as String? ?? '';
    final category = announcement['category'] as String? ?? 'general';
    final publishedAt = announcement['publishedAt'] as String?;
    final images =
        (announcement['images'] as List?)?.map((e) => e as String).toList() ??
        [];
    final thumbnailUrl = images.isNotEmpty ? images.first : null;
    final displayText = summary.isNotEmpty ? summary : body;

    String formattedDate = '';
    if (publishedAt != null) {
      final dt = DateTime.tryParse(publishedAt);
      if (dt != null) formattedDate = DateFormat('d MMM yyyy').format(dt);
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isUnread
              ? AppColors.bgSubtle.withOpacity(0.15)
              : AppColors.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: isUnread
              ? Border.all(
                  color: colorScheme.primary.withOpacity(0.25),
                  width: 1.5,
                )
              : Border.all(color: AppColors.goldFaint.withOpacity(0.4)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail
            if (thumbnailUrl != null)
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                ),
                child: CachedNetworkImage(
                  imageUrl: thumbnailUrl,
                  width: 90,
                  height: 90,
                  fit: BoxFit.cover,
                  placeholder: (_, __) =>
                      _CategoryPlaceholder(category: category),
                  errorWidget: (_, __, ___) =>
                      _CategoryPlaceholder(category: category),
                ),
              )
            else
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                ),
                child: SizedBox(
                  width: 90,
                  height: 90,
                  child: _CategoryPlaceholder(category: category),
                ),
              ),

            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isPinned) ...[
                          Icon(
                            Icons.push_pin_rounded,
                            size: 13,
                            color: colorScheme.primary.withOpacity(0.7),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (displayText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        displayText,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.65),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _CategoryChip(category: category),
                        const Spacer(),
                        if (formattedDate.isNotEmpty)
                          Text(
                            formattedDate,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPlaceholder extends StatelessWidget {
  const _CategoryPlaceholder({required this.category});
  final String category;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (icon, color) = _categoryIconColor(category, colorScheme);
    return Container(
      color: color.withOpacity(0.12),
      child: Center(child: Icon(icon, color: color, size: 28)),
    );
  }

  (IconData, Color) _categoryIconColor(String cat, ColorScheme cs) {
    switch (cat) {
      case 'promotion':
        return (Icons.local_offer_rounded, cs.tertiary);
      case 'updates':
        return (Icons.update_rounded, cs.primary);
      case 'maintenance':
        return (Icons.build_rounded, AppColors.softGold);
      case 'alerts':
        return (Icons.warning_amber_rounded, Colors.red);
      default:
        return (Icons.campaign_rounded, cs.secondary);
    }
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});
  final String category;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final (label, bgColor, textColor) = _style(category, colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 10,
        ),
      ),
    );
  }

  (String, Color, Color) _style(String cat, ColorScheme cs) {
    switch (cat) {
      case 'promotion':
        return ('Promotion', cs.tertiaryContainer, cs.onTertiaryContainer);
      case 'updates':
        return ('Updates', AppColors.bgSubtle, AppColors.goldPrimary);
      case 'maintenance':
        return ('Maintenance', AppColors.softGoldFaint, AppColors.warning);
      case 'alerts':
        return ('Alerts', Colors.red.shade100, Colors.red.shade800);
      default:
        return ('General', cs.secondaryContainer, cs.onSecondaryContainer);
    }
  }
}
