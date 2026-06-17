import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/culuma_provider.dart';
import 'culuma_detail_screen.dart';

/// Published Culumas created in the admin portal (Add Culuma), same catalog as the app list API.
class CulumaProductsScreen extends ConsumerStatefulWidget {
  const CulumaProductsScreen({
    super.key,
    this.appBarTitle = 'Culuma',
    this.showOnlyOthers = false,
  });

  final String appBarTitle;
  final bool showOnlyOthers;

  @override
  ConsumerState<CulumaProductsScreen> createState() =>
      _CulumaProductsScreenState();
}

class _CulumaProductsScreenState extends ConsumerState<CulumaProductsScreen> {
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applySearch(String v) {
    setState(() => _search = v.trim());
  }

  CulumaFilter get _filter => CulumaFilter(search: _search);

  @override
  Widget build(BuildContext context) {
    final culumasAsync = ref.watch(culumasProvider(_filter));
    final myCulumasAsync = ref.watch(myCulumasProvider);
    final listAsync = widget.showOnlyOthers ? culumasAsync : myCulumasAsync;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: widget.showOnlyOthers
          ? AppBar(
              backgroundColor: context.backgroundColor,
              elevation: 0,
              title: Text(
                widget.appBarTitle,
                style: TextStyle(
                  color: context.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            )
          : null,
      body: Column(
        children: [
          const SizedBox(height: 4),
          _SearchBar(controller: _searchController, onChanged: _applySearch),
          const SizedBox(height: 8),
          Expanded(
            child: listAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _ErrorView(
                message: e.toString(),
                onRetry: () => ref.invalidate(
                  widget.showOnlyOthers
                      ? culumasProvider(_filter)
                      : myCulumasProvider,
                ),
              ),
              data: (culumas) {
                if (culumas.isEmpty) {
                  return _EmptyView(
                    hasFilter: _search.isNotEmpty,
                    onClear: () {
                      setState(() {
                        _search = '';
                        _searchController.clear();
                      });
                    },
                  );
                }
                final visible = widget.showOnlyOthers
                    ? culumas
                          .where(
                            (e) => !e.isPurchased && !e.isLinkedFromQuranCourse,
                          )
                          .toList()
                    : culumas
                          .where(
                            (e) => e.isPurchased || e.isLinkedFromQuranCourse,
                          )
                          .toList();
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(
                    widget.showOnlyOthers
                        ? culumasProvider(_filter)
                        : myCulumasProvider,
                  ),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _SectionTitle(
                        title: widget.showOnlyOthers ? 'Others' : 'My Culuma',
                        subtitle: '${visible.length} item(s)',
                      ),
                      const SizedBox(height: 10),
                      ...visible.map(
                        (culuma) => _CulumaCard(
                          culuma: culuma,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CulumaDetailScreen(culumaId: culuma.id),
                            ),
                          ),
                        ),
                      ),
                      if (!widget.showOnlyOthers) ...[
                        const SizedBox(height: 8),
                        _OthersButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CulumaProductsScreen(
                                appBarTitle: 'Others',
                                showOnlyOthers: true,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'Search Culumas…',
          hintStyle: TextStyle(
            color: context.textSecondary.withValues(alpha: 0.68),
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: context.textSecondary.withValues(alpha: 0.8),
          ),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.textSecondary.withValues(alpha: 0.85),
                  ),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                )
              : null,
          filled: true,
          fillColor: context.surfaceColor.withValues(alpha: 0.9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: context.dividerColor.withValues(alpha: 0.2),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: context.primaryColor.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: context.surfaceColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: context.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Icon(
            Icons.grid_view_rounded,
            size: 16,
            color: context.textSecondary.withValues(alpha: 0.65),
          ),
        ],
      ),
    );
  }
}

class _OthersButton extends StatelessWidget {
  const _OthersButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.grid_view_rounded, size: 18),
        label: const Text('Others'),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: context.primaryColor.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _PriceBadge extends StatelessWidget {
  const _PriceBadge({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CulumaCard extends StatelessWidget {
  const _CulumaCard({required this.culuma, required this.onTap});
  final CulumaModel culuma;
  final VoidCallback onTap;

  IconData get _contentIcon {
    switch (culuma.contentType) {
      case 'video':
        return Icons.play_circle_outlined;
      case 'audio':
        return Icons.headphones_outlined;
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'image':
        return Icons.image_outlined;
      default:
        return Icons.article_outlined;
    }
  }

  String get _priceLabel {
    if (culuma.isPurchased) return 'Purchased';
    if (culuma.isLinkedFromQuranCourse) return 'From your course';
    if (culuma.isFree || culuma.priceAmount == 0) return 'Free';
    return '${culuma.priceAmount.toStringAsFixed(0)} ${culuma.currency}';
  }

  @override
  Widget build(BuildContext context) {
    final thumbUrl = culuma.thumbnailUrl != null
        ? resolveCulumaMediaUrl(culuma.thumbnailUrl)
        : '';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: context.dividerColor.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: context.textPrimary.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(18),
              ),
              child: SizedBox(
                width: 96,
                height: 96,
                child: thumbUrl.isNotEmpty
                    ? Image.network(
                        thumbUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, _) =>
                            _FallbackThumb(icon: _contentIcon),
                      )
                    : _FallbackThumb(icon: _contentIcon),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      culuma.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    if (culuma.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        culuma.description.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.textSecondary,
                          fontSize: 12.5,
                          height: 1.25,
                        ),
                      ),
                    ],
                    if (culuma.category != null &&
                        culuma.category!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        culuma.category!,
                        style: TextStyle(
                          color: context.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          _contentIcon,
                          size: 13,
                          color: context.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          culuma.contentType.toUpperCase(),
                          style: TextStyle(
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        if (culuma.durationSecs > 0) ...[
                          const SizedBox(width: 8),
                          Icon(
                            Icons.timer_outlined,
                            size: 12,
                            color: context.textSecondary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _formatDuration(culuma.durationSecs),
                            style: TextStyle(
                              color: context.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _PriceBadge(
                label: _priceLabel,
                backgroundColor: culuma.isPurchased
                    ? const Color(0xFF2E7D32).withValues(alpha: 0.12)
                    : culuma.isLinkedFromQuranCourse
                    ? context.primaryColor.withValues(alpha: 0.14)
                    : culuma.isFree || culuma.priceAmount == 0
                    ? context.primaryColor.withValues(alpha: 0.1)
                    : context.primaryColor.withValues(alpha: 0.15),
                textColor: culuma.isPurchased
                    ? const Color(0xFF2E7D32)
                    : context.primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m}m ${s}s';
  }
}

class _FallbackThumb extends StatelessWidget {
  const _FallbackThumb({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.primaryColor.withValues(alpha: 0.08),
      child: Center(child: Icon(icon, color: context.primaryColor, size: 28)),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: context.textSecondary),
            const SizedBox(height: 12),
            Text(
              'Failed to load Culumas',
              style: TextStyle(
                color: context.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: TextStyle(color: context.textSecondary, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.hasFilter, required this.onClear});
  final bool hasFilter;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.library_books_outlined,
              size: 56,
              color: context.textSecondary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              hasFilter ? 'No results found' : 'No Culumas available yet',
              style: TextStyle(
                color: context.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            if (hasFilter) ...[
              const SizedBox(height: 8),
              TextButton(onPressed: onClear, child: const Text('Clear search')),
            ],
          ],
        ),
      ),
    );
  }
}
