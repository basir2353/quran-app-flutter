import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/audio_download_providers.dart';
import 'package:quran_app/core/services/audio_player_service.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

class AudioPlayerScreen extends ConsumerStatefulWidget {
  final int? surahId;

  const AudioPlayerScreen({super.key, this.surahId});

  @override
  ConsumerState<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends ConsumerState<AudioPlayerScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  bool _isShuffle = false;
  double _currentSpeed = 1.0;
  bool _isLoading = false;
  int? _currentSurahId;

  @override
  void initState() {
    super.initState();
    _currentSurahId = widget.surahId ?? 1;
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final surahAsync = ref.watch(surahProvider(_currentSurahId ?? 1));
    final selectedReciterAsync = ref.watch(selectedReciterProvider);
    final playerStateAsync = ref.watch(playerStateProvider);

    // Update animation based on playing state
    playerStateAsync.whenData((state) {
      if (state.playing) {
        _animationController.repeat();
      } else {
        _animationController.stop();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: surahAsync.when(
          data: (surah) => Column(
            children: [
              _buildHeader(context, surah, r),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      SizedBox(height: r.hp(3)),
                      _buildAlbumArt(surah, selectedReciterAsync, r),
                      SizedBox(height: r.hp(4)),
                      _buildSurahInfo(surah, r),
                      SizedBox(height: r.hp(3)),
                      _buildProgressBar(r),
                      SizedBox(height: r.hp(3)),
                      _buildPlaybackControls(surah, r),
                      SizedBox(height: r.hp(3)),
                      _buildReciterSelector(selectedReciterAsync, r),
                      SizedBox(height: r.hp(3)),
                    ],
                  ),
                ),
              ),
              _buildBottomActions(r),
            ],
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (error, _) =>
              Center(child: Text('Error loading surah: $error')),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Surah surah, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.dividerLight),
              ),
              child: const Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.textSecondaryLight,
                size: 24,
              ),
            ),
          ),
          Column(
            children: [
              Text(
                'Now Playing',
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: AppColors.textSecondaryLight,
                ),
              ),
              Text(
                surah.nameEnglish,
                style: TextStyle(
                  fontSize: r.sp(16),
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
          GestureDetector(
            onTap: () => _showPlaylistSheet(context, r),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.dividerLight),
              ),
              child: const Icon(
                Icons.queue_music,
                color: AppColors.textSecondaryLight,
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumArt(
    Surah surah,
    AsyncValue selectedReciterAsync,
    Responsive r,
  ) {
    final playerStateAsync = ref.watch(playerStateProvider);
    final isPlaying = playerStateAsync.valueOrNull?.playing ?? false;

    return Container(
      width: r.wp(70),
      height: r.wp(70),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.primaryLight,
                    AppColors.primary.withValues(alpha: 0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 60,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      surah.nameArabic,
                      style: TextStyle(
                        fontSize: r.sp(32),
                        fontWeight: FontWeight.bold,
                        fontFamily: AppTextStyles.resolveArabicFontFamily(
                          ref.watch(arabicFontProvider),
                        ),
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isPlaying)
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    20,
                    (index) => AnimatedContainer(
                      duration: Duration(milliseconds: 200 + (index * 50)),
                      width: 4,
                      height: 10 + (index % 4) * 10.0,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahInfo(Surah surah, Responsive r) {
    return Column(
      children: [
        Text(
          surah.nameEnglish,
          style: TextStyle(
            fontSize: r.sp(24),
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimaryLight,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${surah.nameEnglishTranslation ?? ''} • ${surah.ayahCount} Ayahs',
          style: TextStyle(
            fontSize: r.sp(14),
            color: AppColors.textSecondaryLight,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar(Responsive r) {
    final positionAsync = ref.watch(audioPositionProvider);
    final durationAsync = ref.watch(audioDurationProvider);
    final audioController = ref.read(audioPlaybackControllerProvider);

    return positionAsync.when(
      data: (position) {
        final duration = durationAsync.valueOrNull ?? Duration.zero;
        final progress = duration.inMilliseconds > 0
            ? position.inMilliseconds / duration.inMilliseconds
            : 0.0;

        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: AppColors.primary,
                inactiveTrackColor: AppColors.dividerLight,
                thumbColor: AppColors.primary,
                overlayColor: AppColors.primary.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: progress.clamp(0.0, 1.0),
                onChanged: (value) {
                  if (duration.inMilliseconds > 0) {
                    final newPosition = Duration(
                      milliseconds: (value * duration.inMilliseconds).round(),
                    );
                    audioController.seek(newPosition);
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(position),
                    style: TextStyle(
                      fontSize: r.sp(12),
                      color: AppColors.textSecondaryLight,
                    ),
                  ),
                  Text(
                    _formatDuration(duration),
                    style: TextStyle(
                      fontSize: r.sp(12),
                      color: AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => _buildEmptyProgressBar(r),
      error: (_, _) => _buildEmptyProgressBar(r),
    );
  }

  Widget _buildEmptyProgressBar(Responsive r) {
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: AppColors.primary,
            inactiveTrackColor: AppColors.dividerLight,
            thumbColor: AppColors.primary,
            overlayColor: AppColors.primary.withValues(alpha: 0.2),
          ),
          child: Slider(value: 0, onChanged: (_) {}),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '00:00',
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: AppColors.textSecondaryLight,
                ),
              ),
              Text(
                '00:00',
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaybackControls(Surah surah, Responsive r) {
    final playerStateAsync = ref.watch(playerStateProvider);
    final audioService = ref.watch(audioPlayerServiceProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isThisSurahLoaded = audioService.isSurahLoaded(surah.id);
    final isPlaying = playerStateAsync.when(
      data: (state) => state.playing && isThisSurahLoaded,
      loading: () => false,
      error: (_, _) => false,
    );
    final isBuffering = playerStateAsync.when(
      data: (state) =>
          state.processingState == ProcessingState.buffering &&
          isThisSurahLoaded,
      loading: () => false,
      error: (_, _) => false,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          onPressed: () {
            setState(() {
              _isShuffle = !_isShuffle;
            });
          },
          icon: Icon(
            Icons.shuffle,
            color: _isShuffle
                ? AppColors.primary
                : AppColors.textSecondaryLight,
            size: 24,
          ),
        ),
        IconButton(
          onPressed: _currentSurahId != null && _currentSurahId! > 1
              ? () => _changeSurah(_currentSurahId! - 1)
              : null,
          icon: Icon(
            Icons.skip_previous_rounded,
            color: _currentSurahId != null && _currentSurahId! > 1
                ? AppColors.textPrimaryLight
                : AppColors.textSecondaryLight,
            size: 40,
          ),
        ),
        GestureDetector(
          onTap: _isLoading ? null : () => _handlePlayPause(surah.id),
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [AppColors.goldPrimary, AppColors.goldDeep]
                    : const [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.28)
                      : AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: _isLoading || isBuffering
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
          ),
        ),
        IconButton(
          onPressed: _currentSurahId != null && _currentSurahId! < 114
              ? () => _changeSurah(_currentSurahId! + 1)
              : null,
          icon: Icon(
            Icons.skip_next_rounded,
            color: _currentSurahId != null && _currentSurahId! < 114
                ? AppColors.textPrimaryLight
                : AppColors.textSecondaryLight,
            size: 40,
          ),
        ),
        Consumer(
          builder: (context, ref, _) {
            final loopModeAsync = ref.watch(audioLoopModeProvider);
            final loopMode = loopModeAsync.valueOrNull ?? LoopMode.off;
            final isOn = loopMode != LoopMode.off;
            return IconButton(
              onPressed: () async {
                final nextMode = switch (loopMode) {
                  LoopMode.off => AudioRepeatMode.one,
                  LoopMode.one => AudioRepeatMode.all,
                  LoopMode.all => AudioRepeatMode.off,
                };
                await ref
                    .read(audioPlaybackControllerProvider)
                    .setLoopMode(nextMode);
              },
              icon: Icon(
                loopMode == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                color: isOn ? AppColors.primary : AppColors.textSecondaryLight,
                size: 24,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildReciterSelector(AsyncValue selectedReciterAsync, Responsive r) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.dividerLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reciter',
                style: TextStyle(
                  fontSize: r.sp(14),
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryLight,
                ),
              ),
              GestureDetector(
                onTap: () => _showReciterSheet(context, r),
                child: Text(
                  'Change',
                  style: TextStyle(
                    fontSize: r.sp(12),
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          selectedReciterAsync.when(
            data: (reciter) => Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primaryLight, width: 2),
                    color: AppColors.primary.withValues(alpha: 0.1),
                  ),
                  child: const Icon(
                    Icons.person,
                    color: AppColors.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reciter?.reciterName ?? 'Select Reciter',
                        style: TextStyle(
                          fontSize: r.sp(14),
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimaryLight,
                        ),
                      ),
                      if (reciter?.style != null)
                        Text(
                          reciter!.style!,
                          style: TextStyle(
                            fontSize: r.sp(12),
                            color: AppColors.textSecondaryLight,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Text('Error loading reciter'),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(Responsive r) {
    final reciterId = ref.watch(selectedAudioReciterProvider);
    final surahId = _currentSurahId ?? 1;
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final downloadState = ref.watch(currentSurahDownloadProvider(surahId));
    final isDownloadedAsync = ref.watch(isSurahDownloadedSyncProvider(surahId));

    // Check if this surah is actively downloading
    final isActivelyDownloading =
        activeDownloads.containsKey(surahId) &&
        !activeDownloads[surahId]!.isCompleted;
    final activeProgress = activeDownloads[surahId]?.progress ?? 0.0;

    // Check if downloaded from FutureProvider (more reliable than StateNotifier initial check)
    final isDownloaded =
        isDownloadedAsync.valueOrNull ?? downloadState.isDownloaded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.backgroundLight,
        border: Border(top: BorderSide(color: AppColors.dividerLight)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildActionButton(
            icon: Icons.favorite_border,
            label: 'Favorite',
            onTap: () {},
          ),
          _buildActionButton(
            icon: Icons.speed,
            label: '${_currentSpeed}x',
            onTap: () => _showSpeedSheet(context, r),
          ),
          _buildDownloadButton(
            downloadState,
            reciterId,
            r,
            isActivelyDownloading: isActivelyDownloading,
            activeProgress: activeProgress,
            isDownloaded: isDownloaded,
          ),
          _buildActionButton(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadButton(
    DownloadState downloadState,
    int reciterId,
    Responsive r, {
    bool isActivelyDownloading = false,
    double activeProgress = 0.0,
    bool isDownloaded = false,
  }) {
    final surahId = _currentSurahId ?? 1;

    if (isActivelyDownloading || downloadState.isDownloading) {
      // Show progress indicator while downloading
      final progress = isActivelyDownloading
          ? activeProgress
          : downloadState.progress;
      return GestureDetector(
        onTap: () {
          // Cancel download on tap
          if (isActivelyDownloading) {
            ref.read(activeDownloadsProvider.notifier).cancelDownload(surahId);
          } else {
            ref
                .read(currentSurahDownloadProvider(surahId).notifier)
                .cancelDownload();
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 2,
                    color: AppColors.primary,
                    backgroundColor: AppColors.dividerLight,
                  ),
                  Icon(Icons.close, color: AppColors.primary, size: 12),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${(progress * 100).toInt()}%',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    } else if (isDownloaded || downloadState.isDownloaded) {
      // Show downloaded state with option to delete
      return GestureDetector(
        onTap: () => _showDeleteDownloadDialog(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.download_done, color: AppColors.primary, size: 24),
            const SizedBox(height: 4),
            Text(
              'Downloaded',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    } else {
      // Show download button
      return _buildActionButton(
        icon: Icons.download_outlined,
        label: 'Download',
        onTap: () => _startDownload(reciterId),
      );
    }
  }

  Future<void> _startDownload(int reciterId) async {
    final surahId = _currentSurahId ?? 1;

    // Get surah name first
    final surahAsync = ref.read(surahProvider(surahId));
    final surahName = surahAsync.valueOrNull?.nameEnglish ?? 'Surah $surahId';

    // Get the audio URL
    final audioUrlAsync = ref.read(
      audioUrlProvider((surahId: surahId, reciterId: reciterId)),
    );

    audioUrlAsync.whenData((audioUrl) async {
      if (audioUrl != null) {
        // Use activeDownloadsProvider for shared state across screens
        await ref
            .read(activeDownloadsProvider.notifier)
            .startDownload(
              surahId: surahId,
              reciterId: reciterId,
              surahName: surahName,
              audioUrl: audioUrl,
            );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not get audio URL for download'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    });

    // If audioUrlAsync is still loading, show a message
    if (audioUrlAsync is AsyncLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Loading audio URL...'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _showDeleteDownloadDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Download?'),
        content: const Text(
          'This will remove the downloaded audio file. You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref
                  .read(
                    currentSurahDownloadProvider(_currentSurahId ?? 1).notifier,
                  )
                  .deleteDownload();
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Download removed')));
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.textSecondaryLight, size: 24),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePlayPause(int surahId) async {
    final controller = ref.read(audioPlaybackControllerProvider);
    final audioService = ref.read(audioPlayerServiceProvider);

    // Check if this surah is already loaded - no loading indicator needed for play/pause toggle
    final isAlreadyLoaded = audioService.isSurahLoaded(surahId);

    // Check if file is downloaded (local) - no loading needed for local files
    final reciterId = ref.read(selectedAudioReciterProvider);
    final downloadService = ref.read(audioDownloadServiceProvider);
    final isDownloaded = await downloadService.isDownloaded(surahId, reciterId);

    // Only show loader for network streaming of a new surah
    final needsLoader = !isAlreadyLoaded && !isDownloaded;

    if (needsLoader) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      await controller.togglePlayPause(surahId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to play audio: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted && needsLoader) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _changeSurah(int surahId) {
    setState(() {
      _currentSurahId = surahId;
    });
    // Stop current audio when changing surah
    ref.read(audioPlaybackControllerProvider).stop();
  }

  void _showReciterSheet(BuildContext context, Responsive r) {
    final recitersAsync = ref.read(recitersProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.dividerLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Select Reciter',
              style: TextStyle(
                fontSize: r.sp(18),
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: recitersAsync.when(
                data: (reciters) => ListView.builder(
                  itemCount: reciters.length,
                  itemBuilder: (context, index) {
                    final reciter = reciters[index];
                    final isSelected =
                        ref.watch(selectedAudioReciterProvider) == reciter.id;

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.1)
                              : Colors.grey[200],
                        ),
                        child: Icon(
                          Icons.person,
                          color: isSelected
                              ? AppColors.primary
                              : Colors.grey[600],
                        ),
                      ),
                      title: Text(
                        reciter.reciterName,
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                      subtitle: reciter.style != null
                          ? Text(
                              reciter.style!,
                              style: const TextStyle(
                                color: AppColors.textSecondaryLight,
                              ),
                            )
                          : null,
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        ref.read(selectedAudioReciterProvider.notifier).state =
                            reciter.id;
                        // Stop current audio when changing reciter
                        ref.read(audioPlaybackControllerProvider).stop();
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 16),
                      Text('Failed to load reciters: $error'),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(recitersProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPlaylistSheet(BuildContext context, Responsive r) {
    final surahsAsync = ref.read(surahsProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.dividerLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'All Surahs',
              style: TextStyle(
                fontSize: r.sp(18),
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: surahsAsync.when(
                data: (surahs) => ListView.builder(
                  itemCount: surahs.length,
                  itemBuilder: (context, index) {
                    final surah = surahs[index];
                    final isPlaying = _currentSurahId == surah.id;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 45,
                        height: 45,
                        decoration: BoxDecoration(
                          color: isPlaying
                              ? AppColors.primary
                              : AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: isPlaying
                              ? const Icon(Icons.equalizer, color: Colors.white)
                              : Text(
                                  '${surah.id}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                        ),
                      ),
                      title: Text(
                        surah.nameEnglish,
                        style: TextStyle(
                          fontWeight: isPlaying
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isPlaying
                              ? AppColors.primary
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                      subtitle: Text(
                        '${surah.nameArabic} • ${surah.ayahCount} Ayahs',
                        style: const TextStyle(
                          color: AppColors.textSecondaryLight,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _changeSurah(surah.id);
                        _handlePlayPause(surah.id);
                      },
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text('Error: $error')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSpeedSheet(BuildContext context, Responsive r) {
    final speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final audioController = ref.read(audioPlaybackControllerProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.dividerLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Playback Speed',
              style: TextStyle(
                fontSize: r.sp(18),
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: speeds.map((speed) {
                final isSelected = speed == _currentSpeed;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _currentSpeed = speed;
                    });
                    audioController.setSpeed(speed);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.backgroundLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.dividerLight,
                      ),
                    ),
                    child: Text(
                      '${speed}x',
                      style: TextStyle(
                        fontSize: r.sp(14),
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (duration.inHours > 0) {
      final hours = duration.inHours.toString();
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}
