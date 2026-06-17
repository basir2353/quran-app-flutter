import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/culuma_provider.dart';
import 'culuma_detail_screen.dart';

/// Screen showing all Culumas the student has purchased.
class MyCulumasScreen extends ConsumerWidget {
  const MyCulumasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final culumasAsync = ref.watch(myCulumasProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        title: Text(
          'My Culumas',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: culumasAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: context.textSecondary),
              const SizedBox(height: 8),
              Text(
                e.toString(),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.textSecondary),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(myCulumasProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (culumas) {
          if (culumas.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.library_books_outlined,
                      size: 64,
                      color: context.textSecondary.withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Culumas purchased yet',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Browse the Culuma catalog to find Islamic learning resources.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Browse Culumas'),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myCulumasProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: culumas.length,
              itemBuilder: (ctx, i) => _MyCulumaCard(culuma: culumas[i]),
            ),
          );
        },
      ),
    );
  }
}

// ─── Card for a purchased culuma ──────────────────────────────────────────────

class _MyCulumaCard extends StatelessWidget {
  const _MyCulumaCard({required this.culuma});
  final CulumaModel culuma;

  IconData get _contentIcon {
    switch (culuma.contentType) {
      case 'video':
        return Icons.play_circle_outline;
      case 'audio':
        return Icons.headphones_outlined;
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      default:
        return Icons.article_outlined;
    }
  }

  String get _progressLabel {
    if (culuma.progress == null) return '';
    if (culuma.progress!.isComplete) return 'Completed';
    if (culuma.durationSecs > 0 && culuma.progress!.positionSecs > 0) {
      final pct = (culuma.progress!.positionSecs / culuma.durationSecs * 100)
          .clamp(0, 100)
          .toInt();
      return '$pct% watched';
    }
    return 'Not started';
  }

  double get _progressValue {
    if (culuma.progress == null) return 0;
    if (culuma.progress!.isComplete) return 1;
    if (culuma.durationSecs > 0) {
      return (culuma.progress!.positionSecs / culuma.durationSecs).clamp(0, 1);
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CulumaDetailScreen(culumaId: culuma.id),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: context.textPrimary.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Thumbnail
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                  ),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: culuma.thumbnailUrl != null
                        ? Image.network(
                            resolveCulumaMediaUrl(culuma.thumbnailUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, _) => _FallbackThumb(
                              icon: _contentIcon,
                              context: context,
                            ),
                          )
                        : _FallbackThumb(icon: _contentIcon, context: context),
                  ),
                ),

                // Info
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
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
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              _contentIcon,
                              size: 12,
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
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Completed badge
                if (culuma.progress?.isComplete == true)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Color(0xFF2E7D32),
                            size: 12,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Done',
                            style: TextStyle(
                              color: Color(0xFF2E7D32),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Arrow
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(
                    Icons.chevron_right,
                    color: context.textSecondary,
                    size: 18,
                  ),
                ),
              ],
            ),

            // Progress bar (for video/audio with known duration)
            if (culuma.durationSecs > 0) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(80, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _progressValue,
                        backgroundColor: context.dividerColor.withValues(
                          alpha: 0.25,
                        ),
                        valueColor: AlwaysStoppedAnimation(
                          culuma.progress?.isComplete == true
                              ? const Color(0xFF2E7D32)
                              : context.primaryColor,
                        ),
                        minHeight: 4,
                      ),
                    ),
                    if (_progressLabel.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          _progressLabel,
                          style: TextStyle(
                            color: context.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FallbackThumb extends StatelessWidget {
  const _FallbackThumb({required this.icon, required this.context});
  final IconData icon;
  final BuildContext context;

  @override
  Widget build(BuildContext ctx) {
    return Container(
      color: context.primaryColor.withValues(alpha: 0.08),
      child: Center(child: Icon(icon, color: context.primaryColor, size: 26)),
    );
  }
}
