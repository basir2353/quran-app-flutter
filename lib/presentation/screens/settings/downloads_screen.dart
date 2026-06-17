import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/providers/audio_download_providers.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reciterId = ref.watch(selectedAudioReciterProvider);
    final downloadedSurahsAsync = ref.watch(
      downloadedSurahsProvider(reciterId),
    );
    final totalSizeAsync = ref.watch(totalDownloadedSizeProvider);
    final surahsAsync = ref.watch(surahsProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Downloaded Audio',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          downloadedSurahsAsync.when(
            data: (surahs) => surahs.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.delete_sweep,
                      color: context.textSecondary,
                    ),
                    onPressed: () => _showDeleteAllDialog(context, ref),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (e, s) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Storage info card
          _buildStorageInfoCard(context, totalSizeAsync),
          const SizedBox(height: 16),
          // Active downloads section
          _buildActiveDownloadsSection(context, ref),
          // Downloaded surahs list
          Expanded(
            child: downloadedSurahsAsync.when(
              data: (downloadedSurahIds) {
                if (downloadedSurahIds.isEmpty) {
                  // Check if there are active downloads
                  final activeDownloads = ref.watch(activeDownloadsProvider);
                  if (activeDownloads.isEmpty) {
                    return _buildEmptyState(context);
                  }
                  return const SizedBox.shrink();
                }
                return surahsAsync.when(
                  data: (allSurahs) {
                    final downloadedSurahs = allSurahs
                        .where((s) => downloadedSurahIds.contains(s.id))
                        .toList();
                    return _buildDownloadsList(
                      context,
                      ref,
                      downloadedSurahs,
                      reciterId,
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                  error: (e, _) => Center(child: Text('Error: $e')),
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorageInfoCard(
    BuildContext context,
    AsyncValue<int> totalSizeAsync,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [AppColors.goldPrimary, AppColors.goldDeep]
              : const [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.24)
                : AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.folder_open, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Storage Used',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 4),
                totalSizeAsync.when(
                  data: (size) => Text(
                    _formatFileSize(size),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  loading: () => const Text(
                    'Calculating...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  error: (e, s) => const Text(
                    '0 MB',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.storage, color: Colors.white54, size: 40),
        ],
      ),
    );
  }

  Widget _buildActiveDownloadsSection(BuildContext context, WidgetRef ref) {
    final activeDownloads = ref.watch(activeDownloadsProvider);

    if (activeDownloads.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Downloading',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...activeDownloads.values.map(
          (download) => _buildActiveDownloadItem(context, ref, download),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Completed Downloads',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildActiveDownloadItem(
    BuildContext context,
    WidgetRef ref,
    ActiveDownloadInfo download,
  ) {
    final progressPercent = (download.progress * 100).toInt();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: SizedBox(
          width: 50,
          height: 50,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: download.progress,
                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                color: AppColors.primary,
                strokeWidth: 3,
              ),
              Text(
                '$progressPercent%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        title: Text(
          download.surahName,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        subtitle: download.error != null
            ? Text(
                'Error: ${download.error}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              )
            : download.isCompleted
            ? const Text(
                'Download complete',
                style: TextStyle(color: AppColors.primary, fontSize: 12),
              )
            : Text(
                'Downloading... $progressPercent%',
                style: TextStyle(color: context.textSecondary, fontSize: 12),
              ),
        trailing: download.isCompleted
            ? const Icon(Icons.check_circle, color: AppColors.primary, size: 28)
            : IconButton(
                icon: Icon(Icons.close, color: context.textSecondary),
                onPressed: () {
                  ref
                      .read(activeDownloadsProvider.notifier)
                      .cancelDownload(download.surahId);
                },
              ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.download_outlined,
                size: 48,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Downloads Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Download surahs from the audio player\nto listen offline',
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context.push('/audio'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.headphones, color: Colors.white),
              label: const Text(
                'Go to Audio Player',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadsList(
    BuildContext context,
    WidgetRef ref,
    List downloadedSurahs,
    int reciterId,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: downloadedSurahs.length,
      itemBuilder: (context, index) {
        final surah = downloadedSurahs[index];
        return _buildDownloadItem(context, ref, surah, reciterId);
      },
    );
  }

  Widget _buildDownloadItem(
    BuildContext context,
    WidgetRef ref,
    dynamic surah,
    int reciterId,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.dividerColor),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.1),
                AppColors.primaryLight.withValues(alpha: 0.1),
              ],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              '${surah.id}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
                fontSize: 16,
              ),
            ),
          ),
        ),
        title: Text(
          surah.nameEnglish,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        subtitle: Text(
          '${surah.nameArabic} • ${surah.ayahCount} Ayahs',
          style: TextStyle(color: context.textSecondary, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Play button
            IconButton(
              icon: const Icon(
                Icons.play_circle_filled,
                color: AppColors.primary,
                size: 32,
              ),
              onPressed: () {
                // Play this surah
                ref.read(audioPlaybackControllerProvider).playSurah(surah.id);
                context.push('/audio/${surah.id}');
              },
            ),
            // Delete button
            IconButton(
              icon: Icon(Icons.delete_outline, color: context.textSecondary),
              onPressed: () =>
                  _showDeleteDialog(context, ref, surah, reciterId),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    dynamic surah,
    int reciterId,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Download?'),
        content: Text(
          'Remove "${surah.nameEnglish}" from downloads? You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref
                  .read(
                    surahDownloadProvider((
                      surahId: surah.id,
                      reciterId: reciterId,
                    )).notifier,
                  )
                  .deleteDownload();
              ref.invalidate(downloadedSurahsProvider(reciterId));
              ref.invalidate(totalDownloadedSizeProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${surah.nameEnglish} removed')),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAllDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete All Downloads?'),
        content: const Text(
          'This will remove all downloaded audio files. You can download them again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final downloadService = ref.read(audioDownloadServiceProvider);
              await downloadService.deleteAllDownloads();
              final reciterId = ref.read(selectedAudioReciterProvider);
              ref.invalidate(downloadedSurahsProvider(reciterId));
              ref.invalidate(totalDownloadedSizeProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('All downloads removed')),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
