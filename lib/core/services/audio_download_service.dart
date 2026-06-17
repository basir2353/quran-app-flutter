import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Service for downloading and managing Surah audio files
class AudioDownloadService {
  static AudioDownloadService? _instance;
  static AudioDownloadService get instance {
    _instance ??= AudioDownloadService._();
    return _instance!;
  }

  AudioDownloadService._();

  final Dio _dio = Dio();
  final Map<int, CancelToken> _activeDownloads = {};

  /// Get the directory where audio files are stored
  Future<Directory> get _audioDirectory async {
    final appDir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${appDir.path}/audio');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    return audioDir;
  }

  /// Get the file path for a specific surah and reciter
  Future<String> getAudioFilePath(int surahId, int reciterId) async {
    final dir = await _audioDirectory;
    return '${dir.path}/surah_${surahId}_reciter_$reciterId.mp3';
  }

  /// Check if a surah audio is already downloaded
  Future<bool> isDownloaded(int surahId, int reciterId) async {
    final filePath = await getAudioFilePath(surahId, reciterId);
    final file = File(filePath);
    return file.exists();
  }

  /// Get the local file path if downloaded, null otherwise
  /// Also validates that the file is not empty/corrupt
  Future<String?> getLocalAudioPath(int surahId, int reciterId) async {
    final filePath = await getAudioFilePath(surahId, reciterId);
    final file = File(filePath);
    if (await file.exists()) {
      // Check file size - a valid MP3 should be at least a few KB
      final fileSize = await file.length();
      if (fileSize > 1000) {
        return filePath;
      } else {
        // Delete corrupt/empty file
        debugPrint(
          '[AudioDownload] Deleting corrupt file: $filePath (size: $fileSize)',
        );
        await file.delete();
      }
    }
    return null;
  }

  /// Download a surah audio file
  /// Returns the local file path on success
  /// [onProgress] callback receives progress from 0.0 to 1.0
  Future<String> downloadAudio({
    required int surahId,
    required int reciterId,
    required String audioUrl,
    void Function(double progress)? onProgress,
  }) async {
    final filePath = await getAudioFilePath(surahId, reciterId);
    final file = File(filePath);

    // If already downloaded, return existing path
    if (await file.exists()) {
      debugPrint('[AudioDownload] File already exists: $filePath');
      return filePath;
    }

    // Create cancel token for this download
    final cancelToken = CancelToken();
    _activeDownloads[surahId] = cancelToken;

    try {
      debugPrint('[AudioDownload] Starting download: $audioUrl');

      await _dio.download(
        audioUrl,
        filePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = received / total;
            onProgress?.call(progress);
          }
        },
      );

      debugPrint('[AudioDownload] Download complete: $filePath');
      return filePath;
    } catch (e) {
      // Clean up partial file on error
      if (await file.exists()) {
        await file.delete();
      }

      if (e is DioException && e.type == DioExceptionType.cancel) {
        debugPrint('[AudioDownload] Download cancelled for surah $surahId');
        throw AudioDownloadException('Download cancelled');
      }

      debugPrint('[AudioDownload] Download failed: $e');
      throw AudioDownloadException('Failed to download audio: $e');
    } finally {
      _activeDownloads.remove(surahId);
    }
  }

  /// Cancel an active download
  void cancelDownload(int surahId) {
    final cancelToken = _activeDownloads[surahId];
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel('User cancelled download');
      _activeDownloads.remove(surahId);
    }
  }

  /// Check if a download is in progress
  bool isDownloading(int surahId) {
    return _activeDownloads.containsKey(surahId);
  }

  /// Delete a downloaded audio file
  Future<bool> deleteAudio(int surahId, int reciterId) async {
    try {
      final filePath = await getAudioFilePath(surahId, reciterId);
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        debugPrint('[AudioDownload] Deleted: $filePath');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[AudioDownload] Delete failed: $e');
      return false;
    }
  }

  /// Get total size of downloaded audio files
  Future<int> getTotalDownloadedSize() async {
    try {
      final dir = await _audioDirectory;
      if (!await dir.exists()) return 0;

      int totalSize = 0;
      await for (final entity in dir.list()) {
        if (entity is File) {
          totalSize += await entity.length();
        }
      }
      return totalSize;
    } catch (e) {
      return 0;
    }
  }

  /// Delete all downloaded audio files
  Future<void> deleteAllDownloads() async {
    try {
      final dir = await _audioDirectory;
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        debugPrint('[AudioDownload] All downloads deleted');
      }
    } catch (e) {
      debugPrint('[AudioDownload] Failed to delete all: $e');
    }
  }

  /// Get list of all downloaded surahs for a reciter
  Future<List<int>> getDownloadedSurahs(int reciterId) async {
    final downloadedSurahs = <int>[];
    final dir = await _audioDirectory;

    if (!await dir.exists()) return downloadedSurahs;

    await for (final entity in dir.list()) {
      if (entity is File) {
        final fileName = entity.path.split('/').last;
        // Parse filename like "surah_1_reciter_7.mp3"
        final match = RegExp(
          r'surah_(\d+)_reciter_(\d+)\.mp3',
        ).firstMatch(fileName);
        if (match != null) {
          final surahId = int.parse(match.group(1)!);
          final fileReciterId = int.parse(match.group(2)!);
          if (fileReciterId == reciterId) {
            downloadedSurahs.add(surahId);
          }
        }
      }
    }

    downloadedSurahs.sort();
    return downloadedSurahs;
  }
}

class AudioDownloadException implements Exception {
  final String message;
  AudioDownloadException(this.message);

  @override
  String toString() => message;
}
