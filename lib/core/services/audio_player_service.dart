import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

enum AudioRepeatMode { off, one, all }

class AudioPlayerService {
  static final AudioPlayerService _instance = AudioPlayerService._internal();
  factory AudioPlayerService() => _instance;
  AudioPlayerService._internal();

  final AudioPlayer _player = AudioPlayer();

  // Current state
  int? _currentSurahId;
  int? _currentReciterId;
  String? _currentAudioUrl;

  // Getters
  AudioPlayer get player => _player;
  int? get currentSurahId => _currentSurahId;
  int? get currentReciterId => _currentReciterId;
  String? get currentAudioUrl => _currentAudioUrl;

  // Streams
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<double> get speedStream => _player.speedStream;
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;

  // Current values
  LoopMode get loopMode => _player.loopMode;
  bool get isPlaying => _player.playing;
  Duration? get duration => _player.duration;
  Duration get position => _player.position;
  double get speed => _player.speed;
  ProcessingState get processingState => _player.processingState;

  /// Load and play audio from URL
  Future<void> playAudio({
    required String audioUrl,
    required int surahId,
    required int reciterId,
  }) async {
    try {
      // If same audio is already loaded, just play/pause
      if (_currentAudioUrl == audioUrl) {
        if (_player.playing) {
          await pause();
        } else {
          await play();
        }
        return;
      }

      // Stop current audio if different
      await stop();

      _currentAudioUrl = audioUrl;
      _currentSurahId = surahId;
      _currentReciterId = reciterId;

      debugPrint('[AudioPlayerService] Loading audio: $audioUrl');

      // Handle local file paths
      if (audioUrl.startsWith('/')) {
        // Local file path - use setFilePath
        await _player.setFilePath(audioUrl);
      } else if (audioUrl.startsWith('file://')) {
        // File URL - use setFilePath with path extracted
        await _player.setFilePath(audioUrl.replaceFirst('file://', ''));
      } else {
        // Remote URL
        await _player.setUrl(audioUrl);
      }

      // Start playback but don't wait for the entire surah to finish.
      // The returned Future from play() completes when playback stops,
      // so awaiting it here would block callers for the full duration.
      _player.play();
      debugPrint(
        '[AudioPlayerService] Started playing surah $surahId with reciter $reciterId',
      );
    } catch (e) {
      debugPrint('[AudioPlayerService] Error playing audio: $e');
      rethrow;
    }
  }

  /// Play current audio
  Future<void> play() async {
    try {
      await _player.play();
    } catch (e) {
      debugPrint('[AudioPlayerService] Error playing: $e');
      rethrow;
    }
  }

  /// Pause current audio
  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (e) {
      debugPrint('[AudioPlayerService] Error pausing: $e');
      rethrow;
    }
  }

  /// Stop and reset
  Future<void> stop() async {
    try {
      await _player.stop();
      _currentAudioUrl = null;
      _currentSurahId = null;
      _currentReciterId = null;
    } catch (e) {
      debugPrint('[AudioPlayerService] Error stopping: $e');
      rethrow;
    }
  }

  /// Seek to position
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } catch (e) {
      debugPrint('[AudioPlayerService] Error seeking: $e');
      rethrow;
    }
  }

  /// Set playback speed
  Future<void> setSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
    } catch (e) {
      debugPrint('[AudioPlayerService] Error setting speed: $e');
      rethrow;
    }
  }

  /// Set loop mode
  Future<void> setLoopMode(AudioRepeatMode mode) async {
    try {
      switch (mode) {
        case AudioRepeatMode.off:
          await _player.setLoopMode(LoopMode.off);
          break;
        case AudioRepeatMode.one:
          await _player.setLoopMode(LoopMode.one);
          break;
        case AudioRepeatMode.all:
          await _player.setLoopMode(LoopMode.all);
          break;
      }
    } catch (e) {
      debugPrint('[AudioPlayerService] Error setting loop mode: $e');
      rethrow;
    }
  }

  /// Check if specific surah is currently playing
  bool isPlayingSurah(int surahId) {
    return _currentSurahId == surahId && _player.playing;
  }

  /// Check if specific surah is loaded (playing or paused)
  bool isSurahLoaded(int surahId) {
    return _currentSurahId == surahId;
  }

  /// Dispose player
  Future<void> dispose() async {
    await _player.dispose();
  }
}
