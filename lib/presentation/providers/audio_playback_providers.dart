import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/services/audio_download_service.dart';
import 'package:quran_app/core/services/audio_player_service.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';

// ==================== AUDIO SERVICE PROVIDER ====================

/// Global audio player service instance
final audioPlayerServiceProvider = Provider<AudioPlayerService>((ref) {
  return AudioPlayerService();
});

// ==================== PLAYBACK STATE PROVIDERS ====================

/// Stream of player state (playing, paused, loading, etc.)
final playerStateProvider = StreamProvider<PlayerState>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return service.playerStateStream;
});

/// Stream of current position
final audioPositionProvider = StreamProvider<Duration>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return service.positionStream;
});

/// Stream of total duration
final audioDurationProvider = StreamProvider<Duration?>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return service.durationStream;
});

/// Stream of playback speed
final audioSpeedProvider = StreamProvider<double>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return service.speedStream;
});

/// Stream of loop mode (off, one, all)
final audioLoopModeProvider = StreamProvider<LoopMode>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return service.loopModeStream;
});

/// Current surah being played - reactive state
final currentPlayingSurahIdProvider = StateProvider<int?>((ref) => null);

// ==================== SELECTED RECITER ====================

/// Default reciter ID (Mishary Rashid Alafasy = 7)
const int defaultReciterId = 7;

/// Selected reciter for audio playback
final selectedAudioReciterProvider = StateProvider<int>(
  (ref) => defaultReciterId,
);

/// Selected reciter details
final selectedReciterProvider = FutureProvider<ReciterApiModel?>((ref) async {
  final reciters = await ref.watch(recitersProvider.future);
  final selectedId = ref.watch(selectedAudioReciterProvider);

  try {
    return reciters.firstWhere((r) => r.id == selectedId);
  } catch (_) {
    // Return first reciter if selected not found
    return reciters.isNotEmpty ? reciters.first : null;
  }
});

// ==================== CHAPTER AUDIO ====================

/// Fetch audio for a specific surah with selected reciter
final surahAudioProvider = FutureProvider.family<ChapterAudioApiModel?, int>((
  ref,
  surahId,
) async {
  final reciterId = ref.watch(selectedAudioReciterProvider);
  final repository = ref.watch(quranRepositoryProvider);

  final result = await repository.getChapterAudio(
    reciterId,
    surahId,
    segments: true,
  );
  return result.fold((failure) => null, (audio) => audio);
});

/// Direct audio URL provider using public CDN (fallback when backend is not available)
/// Uses cdn.islamic.network which provides free full surah Quran audio
final directAudioUrlProvider = Provider.family<String?, int>((ref, surahId) {
  final reciterId = ref.watch(selectedAudioReciterProvider);

  // Map of reciter IDs to their edition names on cdn.islamic.network
  // Format: https://cdn.islamic.network/quran/audio-surah/128/ar.alafasy/1.mp3
  // Only reciters with a known CDN surah-audio edition are listed here;
  // all others rely solely on the quran.com chapter_recitations API.
  final reciterEditions = {
    1: 'ar.abdulbasitmujawwad', // AbdulBaset AbdulSamad (Mujawwad)
    2: 'ar.abdulbasitmurattal', // AbdulBaset AbdulSamad (Murattal)
    3: 'ar.abdurrahmaansudais', // Abdur-Rahman as-Sudais
    4: 'ar.shaatree', // Abu Bakr al-Shatri
    5: 'ar.hanirifai', // Hani ar-Rifai
    6: 'ar.husary', // Mahmoud Khalil Al-Husary (Murattal)
    7: 'ar.alafasy', // Mishari Rashid al-Afasy (default)
    8: 'ar.minshawimujawwad', // Mohamed Siddiq al-Minshawi (Mujawwad)
    9: 'ar.minshawi', // Mohamed Siddiq al-Minshawi (Murattal)
    10: 'ar.saoodshuraym', // Sa'ud ash-Shuraym
    // 11: Tablawi – no known CDN surah-audio edition
    12: 'ar.husarymujawwad', // Mahmoud Khalil Al-Husary (Muallim)
    // Extended reciters with known CDN surah-audio editions
    19: 'ar.ahmedajamy', // Ahmad bin Ali Al-Ajamy
    22: 'ar.muhammadayyoub', // Muhammad Ayyoub
    52: 'ar.mahermuaiqly', // Maher Al-Muaiqly
    103: 'ar.ibrahimakhbar', // Ibrahim Al-Akhdar
    163: 'ar.abdullahbasfar', // Abdullah Basfar
    167: 'ar.hudhaify', // Ali Hudhaify
  };

  final edition = reciterEditions[reciterId];
  if (edition == null) {
    debugPrint(
      '[audio] No CDN fallback edition mapped for reciter $reciterId. '
      'Skipping fallback to avoid reciter mismatch.',
    );
    return null;
  }

  // Full surah audio URL from Islamic Network CDN
  return 'https://cdn.islamic.network/quran/audio-surah/128/$edition/$surahId.mp3';
});

/// Audio URL provider that checks local downloads first, then API, then CDN
/// Takes a record of surahId and reciterId
final audioUrlProvider =
    FutureProvider.family<String?, ({int surahId, int reciterId})>((
      ref,
      params,
    ) async {
      final surahId = params.surahId;
      final reciterId = params.reciterId;

      // First check if we have a local download
      final downloadService = AudioDownloadService.instance;
      final localPath = await downloadService.getLocalAudioPath(
        surahId,
        reciterId,
      );
      if (localPath != null) {
        // Return file:// URL for local files (required by just_audio)
        return 'file://$localPath';
      }

      // Then try to get from API
      final apiAudio = await ref.watch(surahAudioProvider(surahId).future);

      if (apiAudio != null && apiAudio.audioUrl.isNotEmpty) {
        return apiAudio.audioUrl;
      }

      // Fallback to direct CDN URL
      final fallbackUrl = ref.read(directAudioUrlProvider(surahId));
      if (fallbackUrl == null) {
        return null;
      }
      return fallbackUrl;
    });

/// Simplified audio URL provider that uses selected reciter
final simpleAudioUrlProvider = FutureProvider.family<String?, int>((
  ref,
  surahId,
) async {
  final reciterId = ref.watch(selectedAudioReciterProvider);
  return ref.watch(
    audioUrlProvider((surahId: surahId, reciterId: reciterId)).future,
  );
});

// ==================== AUDIO PLAYBACK ACTIONS ====================

/// Controller for audio playback actions
class AudioPlaybackController {
  final Ref _ref;

  AudioPlaybackController(this._ref);

  AudioPlayerService get _service => _ref.read(audioPlayerServiceProvider);

  /// Play/pause toggle for a surah
  Future<void> togglePlayPause(int surahId) async {
    final currentSurahId = _ref.read(currentPlayingSurahIdProvider);
    if (currentSurahId == surahId) {
      // Same surah - toggle play/pause
      if (_service.isPlaying) {
        await _service.pause();
      } else {
        await _service.play();
      }
    } else {
      // Different surah - load and play
      await playSurah(surahId);
    }
  }

  /// Play a specific surah
  Future<void> playSurah(int surahId) async {
    final reciterId = _ref.read(selectedAudioReciterProvider);
    final previousSurahId = _ref.read(currentPlayingSurahIdProvider);

    // Use audioUrlProvider which checks local first, then API, then CDN
    final audioUrl = await _ref.read(
      audioUrlProvider((surahId: surahId, reciterId: reciterId)).future,
    );
    if (audioUrl == null || audioUrl.isEmpty) {
      throw Exception('Audio not available for this surah');
    }

    // Update the current playing surah state early so UI can render controls
    // even while the player is still buffering/loading.
    _ref.read(currentPlayingSurahIdProvider.notifier).state = surahId;

    try {
      await _service.playAudio(
        audioUrl: audioUrl,
        surahId: surahId,
        reciterId: reciterId,
      );
    } catch (_) {
      // Revert state if we failed to load/play.
      _ref.read(currentPlayingSurahIdProvider.notifier).state = previousSurahId;
      rethrow;
    }
  }

  /// Pause current audio
  Future<void> pause() async {
    await _service.pause();
  }

  /// Stop current audio
  Future<void> stop() async {
    await _service.stop();
    // Clear the current playing surah state
    _ref.read(currentPlayingSurahIdProvider.notifier).state = null;
  }

  /// Seek to position
  Future<void> seek(Duration position) async {
    await _service.seek(position);
  }

  /// Set playback speed
  Future<void> setSpeed(double speed) async {
    await _service.setSpeed(speed);
  }

  /// Set loop mode (off, one, all)
  Future<void> setLoopMode(AudioRepeatMode mode) async {
    await _service.setLoopMode(mode);
  }

  /// Check if surah is playing
  bool isPlayingSurah(int surahId) {
    final currentSurahId = _ref.read(currentPlayingSurahIdProvider);
    return currentSurahId == surahId && _service.isPlaying;
  }

  /// Check if surah is loaded
  bool isSurahLoaded(int surahId) {
    final currentSurahId = _ref.read(currentPlayingSurahIdProvider);
    return currentSurahId == surahId;
  }
}

/// Provider for audio playback controller
final audioPlaybackControllerProvider = Provider<AudioPlaybackController>((
  ref,
) {
  return AudioPlaybackController(ref);
});
