import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/data/models/api/audio_api_model.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/domain/entities/bookmark.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/audio_download_providers.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/reading_progress_providers.dart';
import 'package:quran_app/presentation/providers/bookmark_providers.dart';
import 'package:quran_app/presentation/widgets/ayah_card.dart';

class SurahScreen extends ConsumerStatefulWidget {
  final int surahId;
  final int? initialAyah;

  const SurahScreen({super.key, required this.surahId, this.initialAyah});

  @override
  ConsumerState<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends ConsumerState<SurahScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _ayahKeys = <String, GlobalKey>{};
  bool _isLoading = false;
  String? _errorMessage;
  bool _didAutoScrollToInitialAyah = false;
  bool _autoScrollEnabled = false;
  bool _syncScrollWithAudio = true;
  bool _pausedByLongPress = false;
  bool _isLoadingTimings = false;
  bool _hasPreciseTimings = false;
  bool _timingsLoadFailed = false;
  bool _showHandsFreeControls = false;
  double _autoScrollSpeed = 1.0;
  DateTime? _lastTickAt;
  DateTime? _lastSyncAt;
  int? _lastSyncedAyahNumber;
  int? _currentRecitedAyahNumber;
  int? _timingsReciterId;
  List<int> _visibleAyahNumbers = <int>[];
  Set<int> _visibleAyahSet = <int>{};
  List<VerseTimingApiModel> _verseTimings = <VerseTimingApiModel>[];
  Timer? _autoScrollTimer;
  StreamSubscription<Duration>? _audioPositionSub;

  @override
  void initState() {
    super.initState();
    final audioService = ref.read(audioPlayerServiceProvider);
    _audioPositionSub = audioService.positionStream.listen(
      _onAudioPositionUpdate,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _saveLastRead();
    });
  }

  Future<void> _saveLastRead() async {
    final ayahsAsync = await ref.read(
      ayahsBySurahProvider(widget.surahId).future,
    );
    if (ayahsAsync.isNotEmpty) {
      final ayah = widget.initialAyah != null
          ? (() {
              final matches = ayahsAsync
                  .where((a) => a.ayahNumberInSurah == widget.initialAyah)
                  .toList();
              return matches.isNotEmpty ? matches.first : ayahsAsync.first;
            })()
          : ayahsAsync.first;

      ref
          .read(lastReadProvider.notifier)
          .setLastRead(widget.surahId, ayah.ayahNumberInSurah, ayah.page);

      ref
          .read(readingProgressNotifierProvider.notifier)
          .saveProgress(
            surahId: widget.surahId,
            ayahId: ayah.ayahNumberInSurah,
            page: ayah.page,
            juz: ayah.juz,
          );
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _audioPositionSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _setAutoScrollEnabled(bool enabled) async {
    if (!mounted) return;
    setState(() {
      _autoScrollEnabled = enabled;
      if (!enabled) {
        _pausedByLongPress = false;
      }
    });
    if (!enabled) {
      _stopAutoScrollTimer();
      setState(() => _lastSyncedAyahNumber = null);
      return;
    }

    if (_syncScrollWithAudio) {
      await _ensureTimingsLoaded();
    }
    _startAutoScrollIfNeeded();
  }

  Future<void> _setSyncWithAudio(bool enabled) async {
    if (!mounted) return;
    setState(() {
      _syncScrollWithAudio = enabled;
      _lastSyncedAyahNumber = null;
      _lastSyncAt = null;
    });
    if (!_autoScrollEnabled) return;

    if (enabled) {
      await _ensureTimingsLoaded();
    }
    _startAutoScrollIfNeeded();
  }

  void _onAutoScrollLongPressStart(LongPressStartDetails details) {
    if (!_autoScrollEnabled || _pausedByLongPress) return;
    setState(() => _pausedByLongPress = true);
    _stopAutoScrollTimer();
  }

  void _onAutoScrollLongPressEnd(LongPressEndDetails details) {
    if (!_autoScrollEnabled || !_pausedByLongPress) return;
    setState(() => _pausedByLongPress = false);
    _startAutoScrollIfNeeded();
  }

  void _startAutoScrollIfNeeded() {
    _stopAutoScrollTimer();
    if (!_autoScrollEnabled || _pausedByLongPress || _syncScrollWithAudio)
      return;
    if (!_scrollController.hasClients) return;

    _lastTickAt = DateTime.now();
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!_scrollController.hasClients ||
          !_autoScrollEnabled ||
          _pausedByLongPress)
        return;
      final now = DateTime.now();
      final previous = _lastTickAt ?? now;
      _lastTickAt = now;
      final elapsedMs = now.difference(previous).inMilliseconds;
      if (elapsedMs <= 0) return;

      final position = _scrollController.position;
      const basePixelsPerSecond = 36.0;
      final delta =
          basePixelsPerSecond * _autoScrollSpeed * (elapsedMs / 1000.0);
      final next = (position.pixels + delta).clamp(
        0.0,
        position.maxScrollExtent,
      );
      _scrollController.jumpTo(next);

      if (next >= position.maxScrollExtent) {
        _stopAutoScrollTimer();
      }
    });
  }

  void _stopAutoScrollTimer() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _lastTickAt = null;
  }

  Future<void> _ensureTimingsLoaded() async {
    final reciterId = ref.read(selectedAudioReciterProvider);
    if (_isLoadingTimings) return;
    if (_verseTimings.isNotEmpty && _timingsReciterId == reciterId) return;
    _isLoadingTimings = true;
    _timingsLoadFailed = false;
    try {
      final chapterAudio = await ref.read(
        surahAudioProvider(widget.surahId).future,
      );
      final timings = chapterAudio?.timestamps ?? const <VerseTimingApiModel>[];
      final sorted = List<VerseTimingApiModel>.from(timings)
        ..sort((a, b) => a.timestampFrom.compareTo(b.timestampFrom));
      _verseTimings = sorted
          .where((t) => _ayahNumberFromVerseKey(t.verseKey) != null)
          .toList();
      _timingsReciterId = reciterId;
      _hasPreciseTimings = _verseTimings.isNotEmpty;
      if (_verseTimings.isEmpty) {
        debugPrint(
          '[SurahScreen] No verse timings for surah ${widget.surahId}, reciter $reciterId. '
          'Falling back to duration-based sync.',
        );
      }
    } catch (e, stackTrace) {
      _verseTimings = const <VerseTimingApiModel>[];
      _hasPreciseTimings = false;
      _timingsLoadFailed = true;
      debugPrint(
        '[SurahScreen] Failed loading timings for surah ${widget.surahId}, reciter $reciterId: $e\n'
        '$stackTrace',
      );
    } finally {
      _isLoadingTimings = false;
    }
  }

  void _onAudioPositionUpdate(Duration position) {
    if (!mounted) return;
    final currentPlayingSurahId = ref.read(currentPlayingSurahIdProvider);
    if (currentPlayingSurahId != widget.surahId) {
      if (_currentRecitedAyahNumber != null) {
        setState(() => _currentRecitedAyahNumber = null);
      }
      return;
    }
    if (_verseTimings.isEmpty && !_isLoadingTimings) {
      unawaited(_ensureTimingsLoaded());
    }

    final previousRecitedAyah = _currentRecitedAyahNumber;
    final ayahNumber = _resolveAyahByPosition(position);
    if (ayahNumber == null) return;
    if (ayahNumber != _currentRecitedAyahNumber) {
      setState(() => _currentRecitedAyahNumber = ayahNumber);
    }
    if (!_autoScrollEnabled || !_syncScrollWithAudio || _pausedByLongPress)
      return;

    final now = DateTime.now();
    final previous = _lastSyncAt;
    if (previous != null && now.difference(previous).inMilliseconds < 260)
      return;
    _lastSyncAt = now;
    if (ayahNumber == _lastSyncedAyahNumber) return;
    _lastSyncedAyahNumber = ayahNumber;
    if (_isAyahMostlyVisible(ayahNumber)) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final previousAyah = previousRecitedAyah ?? ayahNumber;
      final gap = (ayahNumber - previousAyah).abs();
      _scrollToAyahWithRetry(
        widget.surahId,
        ayahNumber,
        retriesLeft: 5,
        duration: Duration(milliseconds: gap <= 1 ? 320 : 460),
        curve: gap <= 1 ? Curves.easeOut : Curves.easeOutCubic,
        alignment: 0.22,
      );
    });
  }

  int? _resolveAyahByPosition(Duration position) {
    final positionMs = position.inMilliseconds;
    final timingAyah = _resolveAyahFromTimings(positionMs);
    if (timingAyah != null) {
      return _normalizeVisibleAyah(timingAyah);
    }

    // Fallback when precise timing data is unavailable.
    final duration = ref.read(audioDurationProvider).valueOrNull;
    if (duration == null ||
        duration.inMilliseconds <= 0 ||
        _visibleAyahNumbers.isEmpty) {
      return null;
    }
    final progress = (positionMs / duration.inMilliseconds).clamp(0.0, 1.0);
    final index = (progress * (_visibleAyahNumbers.length - 1)).round();
    return _visibleAyahNumbers[index.clamp(0, _visibleAyahNumbers.length - 1)];
  }

  int? _resolveAyahFromTimings(int positionMs) {
    if (_verseTimings.isEmpty) return null;
    var low = 0;
    var high = _verseTimings.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final timing = _verseTimings[mid];
      if (positionMs < timing.timestampFrom) {
        high = mid - 1;
      } else if (positionMs > timing.timestampTo) {
        low = mid + 1;
      } else {
        return _ayahNumberFromVerseKey(timing.verseKey);
      }
    }

    if (positionMs < _verseTimings.first.timestampFrom) {
      return _ayahNumberFromVerseKey(_verseTimings.first.verseKey);
    }
    if (positionMs > _verseTimings.last.timestampTo) {
      return _ayahNumberFromVerseKey(_verseTimings.last.verseKey);
    }

    final previousIndex = high.clamp(0, _verseTimings.length - 1);
    return _ayahNumberFromVerseKey(_verseTimings[previousIndex].verseKey);
  }

  int? _normalizeVisibleAyah(int ayahNumber) {
    if (_visibleAyahSet.contains(ayahNumber)) return ayahNumber;
    if (_visibleAyahNumbers.isEmpty) return null;
    for (final visibleAyah in _visibleAyahNumbers) {
      if (visibleAyah >= ayahNumber) return visibleAyah;
    }
    return _visibleAyahNumbers.last;
  }

  bool _isAyahMostlyVisible(int ayahNumber) {
    if (!_scrollController.hasClients) return false;
    final key = _ayahKeys['${widget.surahId}:$ayahNumber'];
    final context = key?.currentContext;
    if (context == null) return false;
    final renderBox = context.findRenderObject();
    if (renderBox is! RenderBox || !renderBox.hasSize) return false;

    final viewport = RenderAbstractViewport.of(renderBox);
    final position = Scrollable.of(context).position;

    final top = viewport.getOffsetToReveal(renderBox, 0).offset;
    final bottom = viewport.getOffsetToReveal(renderBox, 1).offset;
    return top >= position.pixels &&
        bottom <= position.pixels + position.viewportDimension;
  }

  int? _ayahNumberFromVerseKey(String verseKey) {
    final parts = verseKey.split(':');
    if (parts.length != 2) return null;
    final surahId = int.tryParse(parts[0]);
    final ayahNumber = int.tryParse(parts[1]);
    if (surahId != widget.surahId) return null;
    return ayahNumber;
  }

  @override
  Widget build(BuildContext context) {
    final surahAsync = ref.watch(surahProvider(widget.surahId));
    final localAyahsAsync = ref.watch(ayahsBySurahProvider(widget.surahId));
    final translationsAsync = ref.watch(
      versesWithTranslationProvider(widget.surahId),
    );
    final currentPlayingSurahId = ref.watch(currentPlayingSurahIdProvider);
    final bookmarksAsync = ref.watch(bookmarkNotifierProvider);
    final bookmarkedAyahNumbers =
        bookmarksAsync.whenOrNull(
          data: (bookmarks) => bookmarks
              .where((b) => b.surahId == widget.surahId)
              .map((b) => b.ayahId)
              .toSet(),
        ) ??
        <int>{};
    final r = context.responsive;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: surahAsync.when(
          data: (surah) => Column(
            children: [
              _buildHeader(context, surah, r),
              Expanded(
                child: localAyahsAsync.when(
                  data: (ayahs) {
                    // Try to use translations from API when available, but fall back to pure offline ayahs
                    final apiVerses = translationsAsync.maybeWhen(
                      data: (v) => v,
                      orElse: () => null,
                    );
                    final verses = _buildVerseViewModels(ayahs, apiVerses);
                    return _buildAyahList(
                      verses,
                      surah,
                      r,
                      bookmarkedAyahNumbers,
                      currentPlayingSurahId == surah.id,
                    );
                  },
                  loading: () => _buildLoadingState(r),
                  error: (error, stack) => _buildErrorState(error, r),
                ),
              ),
              _buildAudioPlayer(surah, r),
            ],
          ),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (error, stack) => Center(child: Text('Error: $error')),
        ),
      ),
    );
  }

  Widget _buildLoadingState(Responsive r) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: r.hp(2)),
          Text(
            'Loading Ayahs...',
            style: TextStyle(color: context.textSecondary, fontSize: r.sp(14)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error, Responsive r) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 64,
              color: context.textSecondary,
            ),
            SizedBox(height: r.hp(2)),
            Text(
              'Failed to load surah',
              style: TextStyle(
                fontSize: r.sp(18),
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            SizedBox(height: r.hp(1)),
            Text(
              'Please check your internet connection',
              style: TextStyle(
                fontSize: r.sp(14),
                color: context.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: r.hp(3)),
            ElevatedButton.icon(
              onPressed: () {
                ref.invalidate(versesWithTranslationProvider(widget.surahId));
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _hasBismillah(String? text) {
    if (text == null || text.isEmpty) return false;
    final t = text.trim().replaceAll('\uFEFF', '');
    return t.startsWith('بِسْمِ') ||
        t.startsWith('بسم') ||
        text.contains('بِسْمِ اللَّهِ') ||
        text.contains('بسم الله');
  }

  String? _getTextAfterBismillah(String? text) {
    if (text == null || text.isEmpty) return null;
    final t = text.trim().replaceAll('\uFEFF', '');
    if (!t.startsWith('بِسْمِ') && !t.startsWith('بسم')) return null;
    final raheemPattern = RegExp(
      r'[\u0627\u0671]لر[\u064B-\u0652\u0653\u0670]*ح[\u064B-\u0652\u0653\u0670]*ي[\u064B-\u0652\u0653\u0670]*مِ?\s*',
    );
    final match = raheemPattern.firstMatch(t);
    if (match != null) return t.substring(match.end).trim();
    const endings = ['ٱلرَّحِيمِ', 'الرَّحِيمِ', 'الرحيمِ', 'الرَّحِيم'];
    for (final e in endings) {
      final idx = t.indexOf(e);
      if (idx >= 0) return t.substring(idx + e.length).trim();
    }
    return null;
  }

  Widget _buildAyahList(
    List<VerseApiModel> verses,
    Surah surah,
    Responsive r,
    Set<int> bookmarkedAyahNumbers,
    bool isThisSurahLoaded,
  ) {
    final firstAyahHasBismillah =
        verses.isNotEmpty && _hasBismillah(verses.first.textArabic);
    final remainder = verses.isNotEmpty
        ? _getTextAfterBismillah(verses.first.textArabic)
        : null;
    final isBismillahOnly =
        firstAyahHasBismillah && (remainder == null || remainder.isEmpty);

    // Verses to display: skip ayah 1 if it's Bismillah-only (Surah 1)
    final versesToShow = surah.id == 1 && isBismillahOnly
        ? verses.skip(1).toList()
        : verses;
    _visibleAyahNumbers = versesToShow
        .map((v) => v.verseNumber)
        .toList(growable: false);
    _visibleAyahSet = _visibleAyahNumbers.toSet();

    _scheduleInitialAyahScroll(surah.id, versesToShow);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startAutoScrollIfNeeded();
    });

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: _onAutoScrollLongPressStart,
      onLongPressEnd: _onAutoScrollLongPressEnd,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: versesToShow.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildSurahHeader(surah, r, showBismillah: surah.id != 9);
          }

          final verse = versesToShow[index - 1];
          final isFirstVerse = verse.verseNumber == 1;
          final useRemainder =
              surah.id != 1 &&
              surah.id != 9 &&
              isFirstVerse &&
              firstAyahHasBismillah &&
              remainder != null &&
              remainder.isNotEmpty;

          final verseKey = '${surah.id}:${verse.verseNumber}';
          final itemKey = _ayahKeys.putIfAbsent(verseKey, () => GlobalKey());

          return Container(
            key: itemKey,
            child: AyahCard(
              verse: verse,
              surahName: surah.nameEnglish,
              arabicTextOverride: useRemainder ? remainder : null,
              onAyahTap: () => _markAyahAsLastRead(verse),
              onTafsirTap: () => _showTafsirSheet(context, verse, surah),
              onPlayTap: () => _playAyahAudio(verse),
              onBookmarkTap: () => _bookmarkAyah(verse),
              onShareTap: () => _shareAyah(verse, surah),
              onNotesTap: () => _openAyahNotes(verse),
              isBookmarked: bookmarkedAyahNumbers.contains(verse.verseNumber),
              isPlaying:
                  isThisSurahLoaded &&
                  _currentRecitedAyahNumber == verse.verseNumber,
            ),
          );
        },
      ),
    );
  }

  void _scheduleInitialAyahScroll(
    int surahId,
    List<VerseApiModel> versesToShow,
  ) {
    if (_didAutoScrollToInitialAyah) return;
    final initialAyah = widget.initialAyah;
    if (initialAyah == null) return;
    if (versesToShow.isEmpty) return;

    final targetAyahNumber = _resolveTargetAyahNumber(
      initialAyah,
      versesToShow,
    );
    if (targetAyahNumber == null) return;
    _didAutoScrollToInitialAyah = true;

    _jumpNearAyah(targetAyahNumber, versesToShow);

    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToAyahWithRetry(surahId, targetAyahNumber, retriesLeft: 25);
      });
    });
  }

  void _jumpNearAyah(int targetAyahNumber, List<VerseApiModel> versesToShow) {
    final targetIndex = versesToShow.indexWhere(
      (v) => v.verseNumber == targetAyahNumber,
    );
    if (targetIndex < 0) return;
    if (!_scrollController.hasClients) return;

    const estimatedHeaderHeight = 260.0;
    const estimatedCardHeight = 340.0;
    final roughOffset =
        estimatedHeaderHeight + (targetIndex * estimatedCardHeight);
    final maxOffset = _scrollController.position.maxScrollExtent;
    final clampedOffset = roughOffset.clamp(0.0, maxOffset);
    _scrollController.jumpTo(clampedOffset);
  }

  void _jumpNearVisibleAyah(int ayahNumber) {
    if (!_scrollController.hasClients || _visibleAyahNumbers.isEmpty) return;
    final targetIndex = _visibleAyahNumbers.indexOf(ayahNumber);
    if (targetIndex < 0) return;

    const estimatedHeaderHeight = 260.0;
    const estimatedCardHeight = 340.0;
    final roughOffset =
        estimatedHeaderHeight + (targetIndex * estimatedCardHeight);
    final maxOffset = _scrollController.position.maxScrollExtent;
    final clampedOffset = roughOffset.clamp(0.0, maxOffset);

    // Bring the list near the target so the keyed widget mounts,
    // then ensureVisible can align it precisely.
    _scrollController.jumpTo(clampedOffset);
  }

  int? _resolveTargetAyahNumber(
    int initialAyah,
    List<VerseApiModel> versesToShow,
  ) {
    for (final verse in versesToShow) {
      if (verse.verseNumber == initialAyah) {
        return verse.verseNumber;
      }
    }

    // Backward-compat: old stored values may be global ayah IDs.
    for (final verse in versesToShow) {
      if (verse.id == initialAyah) {
        return verse.verseNumber;
      }
    }

    return null;
  }

  void _scrollToAyahWithRetry(
    int surahId,
    int ayahNumber, {
    required int retriesLeft,
    Duration duration = const Duration(milliseconds: 800),
    Curve curve = Curves.easeInOut,
    double alignment = 0.2,
  }) {
    if (!mounted) return;
    final verseKey = '$surahId:$ayahNumber';
    final key = _ayahKeys[verseKey];
    final targetContext = key?.currentContext;
    if (targetContext == null) {
      if (retriesLeft <= 0) return;
      _jumpNearVisibleAyah(ayahNumber);
      Future.delayed(const Duration(milliseconds: 150), () {
        _scrollToAyahWithRetry(
          surahId,
          ayahNumber,
          retriesLeft: retriesLeft - 1,
          duration: duration,
          curve: curve,
          alignment: alignment,
        );
      });
      return;
    }

    Scrollable.ensureVisible(
      targetContext,
      duration: duration,
      curve: curve,
      alignment: alignment,
    );
  }

  Future<void> _markAyahAsLastRead(VerseApiModel verse) async {
    await ref
        .read(lastReadProvider.notifier)
        .setLastRead(widget.surahId, verse.verseNumber, verse.pageNumber);

    await ref
        .read(readingProgressNotifierProvider.notifier)
        .saveProgress(
          surahId: widget.surahId,
          ayahId: verse.verseNumber,
          page: verse.pageNumber,
          juz: verse.juzNumber,
        );
  }

  Widget _buildSurahHeader(
    Surah surah,
    Responsive r, {
    bool showBismillah = true,
  }) {
    return Column(
      children: [
        SizedBox(height: r.hp(1)),
        _buildSurahTitleBanner(surah, r),
        SizedBox(height: r.hp(2)),
        // Bismillah (except for Surah 9) - always shown as a separate block for clarity
        if (showBismillah && surah.id != 9) _buildBismillahBlock(r),
      ],
    );
  }

  /// Bismillah block with visual separator so it doesn't blend with ayahs.
  Widget _buildBismillahBlock(Responsive r) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: Text(
            'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
            style: TextStyle(
              fontSize: r.sp(24),
              fontFamily: AppTextStyles.resolveArabicFontFamily(
                ref.watch(arabicFontProvider),
              ),
              color: AppColors.primary,
              height: 2,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        // Visual separator between Bismillah and ayahs
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        AppColors.primary.withValues(alpha: 0.4),
                      ],
                      begin: Alignment.centerRight,
                      end: Alignment.center,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(
                  Icons.star,
                  color: AppColors.primary.withValues(alpha: 0.5),
                  size: 12,
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primary.withValues(alpha: 0.4),
                        Colors.transparent,
                      ],
                      begin: Alignment.center,
                      end: Alignment.centerLeft,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Build view models for the UI, combining offline ayahs with online translations when available.
  List<VerseApiModel> _buildVerseViewModels(
    List<dynamic> ayahs,
    List<VerseApiModel>? apiVerses,
  ) {
    // Map API verses by their verseNumber within the surah for quick lookup
    final Map<int, VerseApiModel> apiByNumber = {
      if (apiVerses != null)
        for (final v in apiVerses) v.verseNumber: v,
    };

    return ayahs.map<VerseApiModel>((a) {
      // a is an Ayah entity from the local database
      final ayah = a as dynamic;
      final verseNumberInSurah = ayah.ayahNumberInSurah as int;

      // Prefer rich API verse (with translations/audio) when available
      final apiVerse = apiByNumber[verseNumberInSurah];
      if (apiVerse != null) {
        return apiVerse;
      }

      // Fallback: construct a minimal VerseApiModel from the offline ayah
      return VerseApiModel(
        id: ayah.id as int,
        verseKey: '${ayah.surahId}:${ayah.ayahNumberInSurah}',
        verseNumber: verseNumberInSurah,
        pageNumber: ayah.page as int,
        juzNumber: ayah.juz as int,
        textUthmani: ayah.textArabic as String,
        hizbNumber: ayah.hizb as int?,
      );
    }).toList();
  }

  Widget _buildHeader(BuildContext context, Surah surah, Responsive r) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: context.backgroundColor,
        border: Border(bottom: BorderSide(color: context.dividerColor)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.dividerColor),
              ),
              child: Icon(
                Icons.arrow_back_ios_new,
                color: context.textSecondary,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      surah.nameArabic,
                      style: TextStyle(
                        fontSize: r.sp(18),
                        fontWeight: FontWeight.w700,
                        fontFamily: AppTextStyles.resolveArabicFontFamily(
                          ref.watch(arabicFontProvider),
                        ),
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => context.push('/settings'),
                      child: Icon(
                        Icons.translate,
                        color: AppColors.primary,
                        size: r.sp(18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${surah.nameEnglish} • ${surah.ayahCount} Ayahs',
                  style: TextStyle(
                    fontSize: r.sp(12),
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showMoreOptions(context, surah),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.dividerColor),
              ),
              child: Icon(
                Icons.more_vert,
                color: context.textSecondary,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahTitleBanner(Surah surah, Responsive r) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: r.hp(2.5), horizontal: 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.1),
            AppColors.primaryLight.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: _buildDecorativeLine(true)),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Text(
                  'سورة ${surah.nameArabic.replaceAll('سورة ', '')}',
                  style: TextStyle(
                    fontSize: r.sp(26),
                    fontWeight: FontWeight.bold,
                    fontFamily: AppTextStyles.resolveArabicFontFamily(
                      ref.watch(arabicFontProvider),
                    ),
                    color: AppColors.primary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: _buildDecorativeLine(false)),
            ],
          ),
          if (surah.nameEnglishTranslation != null) ...[
            const SizedBox(height: 8),
            Text(
              surah.nameEnglishTranslation!,
              style: TextStyle(
                fontSize: r.sp(14),
                color: context.textSecondary,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildInfoChip(Icons.location_on_outlined, surah.revelationType),
              const SizedBox(width: 16),
              _buildInfoChip(
                Icons.format_list_numbered,
                '${surah.ayahCount} Ayahs',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecorativeLine(bool isLeft) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isLeft) _buildDiamond(),
        Container(
          width: 40,
          height: 2,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isLeft
                  ? [Colors.transparent, AppColors.primaryLight]
                  : [AppColors.primaryLight, Colors.transparent],
            ),
          ),
        ),
        if (isLeft) _buildDiamond(),
      ],
    );
  }

  Widget _buildDiamond() {
    return Transform.rotate(
      angle: 0.785398,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _buildAudioPlayer(Surah surah, Responsive r) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final playerStateAsync = ref.watch(playerStateProvider);
    final selectedReciterAsync = ref.watch(selectedReciterProvider);
    final currentPlayingSurahId = ref.watch(currentPlayingSurahIdProvider);

    final isThisSurahLoaded = currentPlayingSurahId == surah.id;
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

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [AppColors.goldPrimary, AppColors.goldDeep]
              : const [AppColors.primary, AppColors.primaryLight],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.24)
                : AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Reciter avatar + selector
                GestureDetector(
                  onTap: () => _showReciterSelector(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white.withValues(alpha: 0.8),
                        size: 22,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Reciter info (name + style)
                Expanded(
                  child: selectedReciterAsync.when(
                    data: (reciter) => Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          reciter?.reciterName ?? 'Select Reciter',
                          style: TextStyle(
                            fontSize: r.sp(13),
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (reciter?.style != null)
                          Text(
                            reciter!.style!,
                            style: TextStyle(
                              fontSize: r.sp(11),
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                    loading: () => Text(
                      'Loading...',
                      style: TextStyle(fontSize: r.sp(13), color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                    ),
                    error: (_, _) => Text(
                      'Error',
                      style: TextStyle(fontSize: r.sp(13), color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Play / pause button
                GestureDetector(
                  onTap: _isLoading ? null : () => _handlePlayPause(surah.id),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: _isLoading || isBuffering
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : Icon(
                            isPlaying ? Icons.pause : Icons.play_arrow,
                            color: AppColors.primary,
                            size: 26,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildDownloadForOfflineButton(surah, r),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    setState(
                      () => _showHandsFreeControls = !_showHandsFreeControls,
                    );
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _showHandsFreeControls ? Icons.expand_less : Icons.tune,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isThisSurahLoaded) _buildProgressBar(r),
          if (_showHandsFreeControls) _buildHandsFreeControls(r),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              child: Text(
                _errorMessage!,
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: Colors.white.withValues(alpha: 0.9),
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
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

        return Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 16, right: 16),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                  thumbColor: Colors.white,
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 12,
                  ),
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
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(position),
                      style: TextStyle(
                        fontSize: r.sp(11),
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      _formatDuration(duration),
                      style: TextStyle(
                        fontSize: r.sp(11),
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildHandsFreeControls(Responsive r) {
    final audioController = ref.read(audioPlaybackControllerProvider);
    final audioSpeed = ref.watch(audioSpeedProvider).valueOrNull ?? 1.0;
    final themeMode = ref.watch(themeModeProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-scroll',
                    style: TextStyle(color: Colors.white),
                  ),
                  value: _autoScrollEnabled,
                  onChanged: (v) => _setAutoScrollEnabled(v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Sync audio',
                    style: TextStyle(color: Colors.white),
                  ),
                  value: _syncScrollWithAudio,
                  onChanged: _autoScrollEnabled
                      ? (v) => _setSyncWithAudio(v)
                      : null,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Scroll speed ${_autoScrollSpeed.toStringAsFixed(1)}x',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.95),
                    fontSize: r.sp(12),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Audio speed ${audioSpeed.toStringAsFixed(1)}x',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.95),
                    fontSize: r.sp(12),
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.35),
              thumbColor: Colors.white,
            ),
            child: Slider(
              min: 0.5,
              max: 2.0,
              divisions: 15,
              value: _autoScrollSpeed.clamp(0.5, 2.0),
              onChanged: (value) {
                setState(() => _autoScrollSpeed = value);
              },
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.35),
              thumbColor: Colors.white,
            ),
            child: Slider(
              min: 0.5,
              max: 2.0,
              divisions: 15,
              value: audioSpeed.clamp(0.5, 2.0),
              onChanged: (value) => audioController.setSpeed(value),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  _pausedByLongPress
                      ? 'Paused (long press active)'
                      : _syncScrollWithAudio
                      ? _hasPreciseTimings
                            ? 'Sync mode: precise ayah timings'
                            : _timingsLoadFailed
                            ? 'Sync mode: fallback (timings unavailable)'
                            : 'Sync mode: loading timings...'
                      : 'Tip: long press anywhere on ayahs to pause',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: r.sp(11),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  final notifier = ref.read(themeModeProvider.notifier);
                  if (themeMode == ThemeMode.dark) {
                    notifier.setTheme(ThemeMode.light);
                  } else {
                    notifier.setTheme(ThemeMode.dark);
                  }
                },
                icon: const Icon(
                  Icons.nightlight_round,
                  color: Colors.white,
                  size: 16,
                ),
                label: const Text(
                  'Night',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadForOfflineButton(Surah surah, Responsive r) {
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final downloadState = ref.watch(currentSurahDownloadProvider(surah.id));
    final isDownloadedAsync = ref.watch(
      isSurahDownloadedSyncProvider(surah.id),
    );

    final isActivelyDownloading =
        activeDownloads.containsKey(surah.id) &&
        !activeDownloads[surah.id]!.isCompleted;
    final activeProgress = activeDownloads[surah.id]?.progress ?? 0.0;
    final isDownloaded =
        isDownloadedAsync.valueOrNull ?? downloadState.isDownloaded;

    if (isActivelyDownloading || downloadState.isDownloading) {
      final progress = isActivelyDownloading
          ? activeProgress
          : downloadState.progress;
      return GestureDetector(
        onTap: () {
          if (isActivelyDownloading) {
            ref.read(activeDownloadsProvider.notifier).cancelDownload(surah.id);
          } else {
            ref
                .read(currentSurahDownloadProvider(surah.id).notifier)
                .cancelDownload();
          }
        },
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2,
                  color: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                ),
              ),
              Icon(Icons.close, color: Colors.white, size: 14),
            ],
          ),
        ),
      );
    }

    if (isDownloaded || downloadState.isDownloaded) {
      return GestureDetector(
        onTap: () => _showDeleteSurahDownloadDialog(surah),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.download_done, color: Colors.white, size: 20),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _startSurahDownload(surah),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.download_outlined,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }

  Future<void> _startSurahDownload(Surah surah) async {
    final reciterId = ref.watch(selectedAudioReciterProvider);
    final audioUrlAsync = ref.read(
      audioUrlProvider((surahId: surah.id, reciterId: reciterId)),
    );

    audioUrlAsync.whenData((audioUrl) async {
      if (audioUrl != null) {
        await ref
            .read(activeDownloadsProvider.notifier)
            .startDownload(
              surahId: surah.id,
              reciterId: reciterId,
              surahName: surah.nameEnglish,
              audioUrl: audioUrl,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Downloading ${surah.nameEnglish}...')),
          );
        }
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

    if (audioUrlAsync is AsyncLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Loading audio URL...'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _showDeleteSurahDownloadDialog(Surah surah) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Download?'),
        content: const Text(
          'This will remove the downloaded audio file. You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await ref
                  .read(currentSurahDownloadProvider(surah.id).notifier)
                  .deleteDownload();
              ref.invalidate(
                audioUrlProvider((
                  surahId: surah.id,
                  reciterId: ref.read(selectedAudioReciterProvider),
                )),
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Download removed')),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePlayPause(int surahId) async {
    final controller = ref.read(audioPlaybackControllerProvider);
    final currentPlayingSurahId = ref.read(currentPlayingSurahIdProvider);
    final audioService = ref.read(audioPlayerServiceProvider);
    final playerState = ref.read(playerStateProvider).valueOrNull;

    if (currentPlayingSurahId == surahId) {
      setState(() => _errorMessage = null);
      try {
        // If the player is buffering/loading, "pause" may not be meaningful.
        // In that case we stop to ensure the user can always cancel playback.
        final processingState =
            playerState?.processingState ?? audioService.processingState;
        if (processingState == ProcessingState.buffering ||
            processingState == ProcessingState.loading) {
          await controller.stop();
          return;
        }

        if (audioService.isPlaying) {
          await controller.pause();
        } else {
          await audioService.play();
        }
      } catch (e) {
        setState(() => _errorMessage = 'Failed to control audio.');
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Start playback; user can always tap again to stop, even if it's buffering.
      await controller.playSurah(surahId);
      if (_autoScrollEnabled && _syncScrollWithAudio) {
        await _ensureTimingsLoaded();
      }
      _startAutoScrollIfNeeded();
    } catch (e) {
      // Don't show a persistent error under the mini player; logging is enough here.
      debugPrint('Error starting surah audio: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _bookmarkAyah(VerseApiModel verse) async {
    final wasBookmarked =
        ref
            .read(bookmarkNotifierProvider)
            .whenOrNull(
              data: (bookmarks) => bookmarks.any(
                (b) =>
                    b.surahId == widget.surahId &&
                    b.ayahId == verse.verseNumber,
              ),
            ) ??
        false;

    await ref
        .read(bookmarkNotifierProvider.notifier)
        .toggleBookmark(widget.surahId, verse.verseNumber);

    await _markAyahAsLastRead(verse);
    _showSnackBar(wasBookmarked ? 'Bookmark removed' : 'Ayah bookmarked');
  }

  Future<void> _openAyahNotes(VerseApiModel verse) async {
    final repo = ref.read(bookmarkRepositoryProvider);
    final existingResult = await repo.getBookmark(
      widget.surahId,
      verse.verseNumber,
    );
    final existing = existingResult.fold((_) => null, (b) => b);

    final controller = TextEditingController(text: existing?.note ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Notes • ${widget.surahId}:${verse.verseNumber}'),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Write your note for this ayah...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: const Text('Clear'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (note == null) return;

    Bookmark? bookmark = existing;
    if (bookmark == null) {
      final addResult = await repo.addBookmark(
        Bookmark(
          surahId: widget.surahId,
          ayahId: verse.verseNumber,
          createdAt: DateTime.now(),
          note: note.isEmpty ? null : note,
        ),
      );
      if (addResult.isLeft()) {
        _showSnackBar('Failed to save note.');
        return;
      }
      final reloaded = await repo.getBookmark(
        widget.surahId,
        verse.verseNumber,
      );
      bookmark = reloaded.fold((_) => null, (b) => b);
    }

    if (bookmark?.id != null) {
      await repo.updateBookmarkNote(bookmark!.id!, note.isEmpty ? null : note);
      ref.read(bookmarkNotifierProvider.notifier).refresh();
      _showSnackBar(note.isEmpty ? 'Note cleared' : 'Note saved');
    } else {
      _showSnackBar('Failed to save note.');
    }
  }

  Future<void> _shareAyah(VerseApiModel verse, Surah surah) async {
    final translation = verse.translations?.isNotEmpty == true
        ? _cleanHtmlTags(verse.translations!.first.text)
        : null;

    final text = StringBuffer()
      ..writeln(stripQuranicMarkers(verse.textArabic))
      ..writeln();
    if (translation != null && translation.isNotEmpty) {
      text
        ..writeln(translation)
        ..writeln();
    }
    text.write('- ${surah.nameEnglish} ${verse.verseNumber}');

    await Share.share(
      text.toString(),
      subject: '${surah.nameEnglish} • Ayah ${verse.verseNumber}',
    );
  }

  Future<void> _playAyahAudio(VerseApiModel verse) async {
    final reciterId = ref.read(selectedAudioReciterProvider);
    final repository = ref.read(quranRepositoryProvider);
    final audioService = ref.read(audioPlayerServiceProvider);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await repository.fetchVerseByKeyFromApi(
        verse.verseKey,
        words: false,
        audio: reciterId,
      );

      final verseWithAudio = result.fold(
        (failure) => throw Exception(failure.message),
        (v) => v,
      );

      final rawUrl = verseWithAudio.audio?.url;
      if (rawUrl == null || rawUrl.isEmpty) {
        throw Exception('Ayah audio not available');
      }

      final ayahAudioUrl = _normalizeAudioUrl(rawUrl);
      await audioService.playAudio(
        audioUrl: ayahAudioUrl,
        surahId: widget.surahId,
        reciterId: reciterId,
      );
      ref.read(currentPlayingSurahIdProvider.notifier).state = widget.surahId;
      if (_autoScrollEnabled && _syncScrollWithAudio) {
        await _ensureTimingsLoaded();
      }
      _startAutoScrollIfNeeded();
    } catch (e) {
      _showSnackBar('Unable to play ayah audio.');
      debugPrint('Error playing ayah audio: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _normalizeAudioUrl(String rawUrl) {
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    if (rawUrl.startsWith('//')) {
      return 'https:$rawUrl';
    }
    if (rawUrl.startsWith('/')) {
      return 'https://verses.quran.com$rawUrl';
    }
    return 'https://verses.quran.com/$rawUrl';
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showTafsirSheet(
    BuildContext context,
    VerseApiModel verse,
    Surah surah,
  ) {
    final verseKey = verse.verseKey;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.auto_stories,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tafsir',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            '${surah.nameEnglish} : ${verse.verseNumber}',
                            style: TextStyle(
                              fontSize: 14,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Consumer(
                  builder: (context, ref, child) {
                    final translationId = ref.watch(
                      translationLanguageProvider,
                    );
                    final languageCode =
                        AppConstants
                            .translationIdToLanguageCode[translationId] ??
                        'en';
                    final tafsirIdAsync = ref.watch(
                      defaultTafsirIdForTranslationProvider,
                    );
                    final tafsirId =
                        tafsirIdAsync.whenOrNull(data: (id) => id) ??
                        AppConstants.defaultTafsirId;
                    final tafsirAsync = ref.watch(
                      verseTafsirProvider(
                        TafsirParams(
                          tafsirId: tafsirId,
                          verseKey: verseKey,
                          languageCode: languageCode,
                        ),
                      ),
                    );

                    return tafsirAsync.when(
                      data: (tafsir) => SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Arabic verse
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.05,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                stripQuranicMarkers(verse.textArabic),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontFamily:
                                      AppTextStyles.resolveArabicFontFamily(
                                        ref.watch(arabicFontProvider),
                                      ),
                                  color: context.textPrimary,
                                  height: 1.8,
                                ),
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Tafsir source
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                tafsir.resourceName ?? 'Ibn Kathir',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Tafsir text
                            Text(
                              _cleanHtmlTags(tafsir.text),
                              style: TextStyle(
                                fontSize: 15,
                                color: context.textPrimary,
                                height: 1.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      loading: () => const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                      error: (error, _) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 48,
                                color: context.textSecondary,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Failed to load Tafsir',
                                style: TextStyle(color: context.textSecondary),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: () {
                                  final resolvedTafsirId =
                                      ref
                                          .read(
                                            defaultTafsirIdForTranslationProvider,
                                          )
                                          .whenOrNull(data: (id) => id) ??
                                      AppConstants.defaultTafsirId;
                                  ref.invalidate(
                                    verseTafsirProvider(
                                      TafsirParams(
                                        tafsirId: resolvedTafsirId,
                                        verseKey: verseKey,
                                        languageCode: languageCode,
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReciterSelector(BuildContext context) {
    final recitersAsync = ref.read(recitersProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Select Reciter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: recitersAsync.when(
                data: (reciters) => ListView.builder(
                  itemCount: reciters.length,
                  itemBuilder: (context, index) {
                    final reciter = reciters[index];
                    final isSelected =
                        ref.watch(selectedAudioReciterProvider) == reciter.id;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isSelected
                            ? AppColors.primary
                            : context.dividerColor,
                        child: Icon(
                          Icons.person,
                          color: isSelected
                              ? Colors.white
                              : context.textSecondary,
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
                              : context.textPrimary,
                        ),
                      ),
                      subtitle: reciter.style != null
                          ? Text(
                              reciter.style!,
                              style: TextStyle(color: context.textSecondary),
                            )
                          : null,
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () async {
                        final navigator = Navigator.of(context);
                        final audioService = ref.read(
                          audioPlayerServiceProvider,
                        );
                        final wasPlaying = audioService.isPlaying;
                        final currentSurahId = ref.read(
                          currentPlayingSurahIdProvider,
                        );

                        ref.read(selectedAudioReciterProvider.notifier).state =
                            reciter.id;

                        if (wasPlaying && currentSurahId != null) {
                          await ref
                              .read(audioPlaybackControllerProvider)
                              .stop();
                          ref.invalidate(
                            audioUrlProvider((
                              surahId: currentSurahId,
                              reciterId: reciter.id,
                            )),
                          );
                          ref
                              .read(audioPlaybackControllerProvider)
                              .playSurah(currentSurahId);
                        }

                        navigator.pop();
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

  void _showMoreOptions(BuildContext context, Surah surah) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.translate, color: AppColors.primary),
                title: const Text('Change Translation'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/settings');
                },
              ),
              ListTile(
                leading: const Icon(Icons.person, color: AppColors.primary),
                title: const Text('Change Reciter'),
                onTap: () {
                  Navigator.pop(context);
                  _showReciterSelector(context);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.primary,
                ),
                title: const Text('Surah Info'),
                onTap: () {
                  Navigator.pop(context);
                  // TODO: Show surah info
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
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

  String _cleanHtmlTags(String text) {
    return text
        .replaceAll(RegExp(r'<sup[^>]*>.*?</sup>'), '')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#39;', "'")
        .trim();
  }
}
