import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/services/audio_download_service.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';

/// Provider for the audio download service
final audioDownloadServiceProvider = Provider<AudioDownloadService>((ref) {
  return AudioDownloadService.instance;
});

/// Download state for a surah
class DownloadState {
  final bool isDownloaded;
  final bool isDownloading;
  final double progress;
  final String? error;

  const DownloadState({
    this.isDownloaded = false,
    this.isDownloading = false,
    this.progress = 0.0,
    this.error,
  });

  DownloadState copyWith({
    bool? isDownloaded,
    bool? isDownloading,
    double? progress,
    String? error,
  }) {
    return DownloadState(
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isDownloading: isDownloading ?? this.isDownloading,
      progress: progress ?? this.progress,
      error: error,
    );
  }
}

/// Notifier for managing download state of a specific surah
class SurahDownloadNotifier extends StateNotifier<DownloadState> {
  final AudioDownloadService _downloadService;
  final int surahId;
  final int reciterId;
  final Ref ref;

  SurahDownloadNotifier({
    required this.surahId,
    required this.reciterId,
    required AudioDownloadService downloadService,
    required this.ref,
  }) : _downloadService = downloadService,
       super(const DownloadState()) {
    _checkDownloadStatus();
  }

  Future<void> _checkDownloadStatus() async {
    final isDownloaded = await _downloadService.isDownloaded(
      surahId,
      reciterId,
    );
    state = state.copyWith(isDownloaded: isDownloaded);
  }

  Future<void> startDownload(String audioUrl) async {
    if (state.isDownloading || state.isDownloaded) return;

    state = state.copyWith(isDownloading: true, progress: 0.0, error: null);

    try {
      await _downloadService.downloadAudio(
        surahId: surahId,
        reciterId: reciterId,
        audioUrl: audioUrl,
        onProgress: (progress) {
          state = state.copyWith(progress: progress);
        },
      );

      state = state.copyWith(
        isDownloading: false,
        isDownloaded: true,
        progress: 1.0,
      );

      // Invalidate the downloaded surahs list
      ref.invalidate(downloadedSurahsProvider(reciterId));
    } catch (e) {
      state = state.copyWith(
        isDownloading: false,
        error: e.toString(),
        progress: 0.0,
      );
    }
  }

  void cancelDownload() {
    _downloadService.cancelDownload(surahId);
    state = state.copyWith(isDownloading: false, progress: 0.0);
  }

  Future<void> deleteDownload() async {
    final deleted = await _downloadService.deleteAudio(surahId, reciterId);
    if (deleted) {
      state = state.copyWith(isDownloaded: false);
      // Invalidate the downloaded surahs list
      ref.invalidate(downloadedSurahsProvider(reciterId));
    }
  }
}

/// Provider family for surah download state
/// Key is a record of (surahId, reciterId)
final surahDownloadProvider =
    StateNotifierProvider.family<
      SurahDownloadNotifier,
      DownloadState,
      ({int surahId, int reciterId})
    >((ref, params) {
      final downloadService = ref.watch(audioDownloadServiceProvider);
      return SurahDownloadNotifier(
        surahId: params.surahId,
        reciterId: params.reciterId,
        downloadService: downloadService,
        ref: ref,
      );
    });

/// Provider for current surah download state (uses selected reciter)
final currentSurahDownloadProvider =
    StateNotifierProvider.family<SurahDownloadNotifier, DownloadState, int>((
      ref,
      surahId,
    ) {
      final reciterId = ref.watch(selectedAudioReciterProvider);
      final downloadService = ref.watch(audioDownloadServiceProvider);
      return SurahDownloadNotifier(
        surahId: surahId,
        reciterId: reciterId,
        downloadService: downloadService,
        ref: ref,
      );
    });

/// Provider to synchronously check if a surah is downloaded (cached check)
final isSurahDownloadedSyncProvider = FutureProvider.family<bool, int>((
  ref,
  surahId,
) async {
  final reciterId = ref.watch(selectedAudioReciterProvider);
  final downloadService = ref.watch(audioDownloadServiceProvider);
  return downloadService.isDownloaded(surahId, reciterId);
});

/// Provider for list of downloaded surahs for a reciter
final downloadedSurahsProvider = FutureProvider.family<List<int>, int>((
  ref,
  reciterId,
) async {
  final downloadService = ref.watch(audioDownloadServiceProvider);
  return downloadService.getDownloadedSurahs(reciterId);
});

/// Provider for total downloaded size
final totalDownloadedSizeProvider = FutureProvider<int>((ref) async {
  final downloadService = ref.watch(audioDownloadServiceProvider);
  return downloadService.getTotalDownloadedSize();
});

/// Provider to check if a specific surah is downloaded
final isSurahDownloadedProvider =
    FutureProvider.family<bool, ({int surahId, int reciterId})>((
      ref,
      params,
    ) async {
      final downloadService = ref.watch(audioDownloadServiceProvider);
      return downloadService.isDownloaded(params.surahId, params.reciterId);
    });

/// Provider to get local audio path if downloaded
final localAudioPathProvider =
    FutureProvider.family<String?, ({int surahId, int reciterId})>((
      ref,
      params,
    ) async {
      final downloadService = ref.watch(audioDownloadServiceProvider);
      return downloadService.getLocalAudioPath(
        params.surahId,
        params.reciterId,
      );
    });

/// Active download info
class ActiveDownloadInfo {
  final int surahId;
  final int reciterId;
  final String surahName;
  final double progress;
  final bool isCompleted;
  final String? error;

  const ActiveDownloadInfo({
    required this.surahId,
    required this.reciterId,
    required this.surahName,
    this.progress = 0.0,
    this.isCompleted = false,
    this.error,
  });

  ActiveDownloadInfo copyWith({
    int? surahId,
    int? reciterId,
    String? surahName,
    double? progress,
    bool? isCompleted,
    String? error,
  }) {
    return ActiveDownloadInfo(
      surahId: surahId ?? this.surahId,
      reciterId: reciterId ?? this.reciterId,
      surahName: surahName ?? this.surahName,
      progress: progress ?? this.progress,
      isCompleted: isCompleted ?? this.isCompleted,
      error: error,
    );
  }
}

/// Notifier for managing all active downloads
class ActiveDownloadsNotifier
    extends StateNotifier<Map<int, ActiveDownloadInfo>> {
  final AudioDownloadService _downloadService;
  final Ref ref;

  ActiveDownloadsNotifier({
    required AudioDownloadService downloadService,
    required this.ref,
  }) : _downloadService = downloadService,
       super({});

  Future<void> startDownload({
    required int surahId,
    required int reciterId,
    required String surahName,
    required String audioUrl,
  }) async {
    // Add to active downloads
    state = {
      ...state,
      surahId: ActiveDownloadInfo(
        surahId: surahId,
        reciterId: reciterId,
        surahName: surahName,
        progress: 0.0,
      ),
    };

    try {
      await _downloadService.downloadAudio(
        surahId: surahId,
        reciterId: reciterId,
        audioUrl: audioUrl,
        onProgress: (progress) {
          if (state.containsKey(surahId)) {
            state = {
              ...state,
              surahId: state[surahId]!.copyWith(progress: progress),
            };
          }
        },
      );

      // Mark as completed
      if (state.containsKey(surahId)) {
        state = {
          ...state,
          surahId: state[surahId]!.copyWith(progress: 1.0, isCompleted: true),
        };
      }

      // Invalidate related providers
      ref.invalidate(downloadedSurahsProvider(reciterId));
      ref.invalidate(totalDownloadedSizeProvider);

      // Remove from active downloads after a short delay
      Future.delayed(const Duration(seconds: 2), () {
        removeDownload(surahId);
      });
    } catch (e) {
      if (state.containsKey(surahId)) {
        state = {
          ...state,
          surahId: state[surahId]!.copyWith(error: e.toString()),
        };
      }
    }
  }

  void cancelDownload(int surahId) {
    _downloadService.cancelDownload(surahId);
    removeDownload(surahId);
  }

  void removeDownload(int surahId) {
    final newState = Map<int, ActiveDownloadInfo>.from(state);
    newState.remove(surahId);
    state = newState;
  }

  bool isDownloading(int surahId) {
    return state.containsKey(surahId) && !state[surahId]!.isCompleted;
  }

  double? getProgress(int surahId) {
    return state[surahId]?.progress;
  }
}

/// Provider for active downloads manager
final activeDownloadsProvider =
    StateNotifierProvider<
      ActiveDownloadsNotifier,
      Map<int, ActiveDownloadInfo>
    >((ref) {
      final downloadService = ref.watch(audioDownloadServiceProvider);
      return ActiveDownloadsNotifier(
        downloadService: downloadService,
        ref: ref,
      );
    });
