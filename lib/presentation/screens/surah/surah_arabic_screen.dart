import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/bookmark.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/audio_download_providers.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/bookmark_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/reading_progress_providers.dart';
import 'package:quran_app/presentation/widgets/quran_page_widget.dart';

class SurahArabicScreen extends ConsumerStatefulWidget {
  final int surahId;
  final int? initialAyah;

  const SurahArabicScreen({super.key, required this.surahId, this.initialAyah});

  @override
  ConsumerState<SurahArabicScreen> createState() => _SurahArabicScreenState();
}

class _SurahArabicScreenState extends ConsumerState<SurahArabicScreen> {
  PageController? _pageController;
  bool _isLoading = false;
  String? _errorMessage;
  int _currentPageIndex = 0;
  int? _highlightedSurahId;
  int? _highlightedAyahNumber;

  late int _activeSurahId;
  Map<int, Surah> _surahMap = {};
  List<_CombinedPage> _combinedPages = [];
  int _minLoadedSurah = 0;
  int _maxLoadedSurah = 0;
  bool _isLoadingMore = false;
  bool _dataReady = false;

  @override
  void initState() {
    super.initState();
    _activeSurahId = widget.surahId;
    _highlightedSurahId = widget.initialAyah != null ? widget.surahId : null;
    _highlightedAyahNumber = widget.initialAyah;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initData();
    });
  }

  Future<void> _initData() async {
    final repo = ref.read(quranRepositoryProvider);

    final surahsResult = await repo.getAllSurahs();
    _surahMap = surahsResult.fold(
      (_) => <int, Surah>{},
      (surahs) => {for (final s in surahs) s.id: s},
    );

    final start = (widget.surahId - 1).clamp(1, 114);
    final end = (widget.surahId + 5).clamp(1, 114);

    final allAyahs = <Ayah>[];
    for (var i = start; i <= end; i++) {
      final result = await repo.getAyahsBySurah(i);
      result.fold((_) => null, (ayahs) => allAyahs.addAll(ayahs));
    }
    _minLoadedSurah = start;
    _maxLoadedSurah = end;

    _combinedPages = _buildCombinedPages(allAyahs);
    final initialIndex = _findInitialPageIndex();
    _pageController = PageController(initialPage: initialIndex);
    _currentPageIndex = initialIndex;
    _dataReady = true;

    if (_combinedPages.isNotEmpty) {
      final page = _combinedPages[initialIndex];
      final targetAyahs = widget.initialAyah != null
          ? page.ayahs.where(
              (a) =>
                  a.surahId == widget.surahId &&
                  a.ayahNumberInSurah == widget.initialAyah,
            )
          : page.ayahs.where((a) => a.surahId == widget.surahId);
      final ayah = targetAyahs.isNotEmpty
          ? targetAyahs.first
          : page.ayahs.first;
      _saveProgressForAyahData(ayah);
    }

    if (mounted) setState(() {});
  }

  List<_CombinedPage> _buildCombinedPages(List<Ayah> allAyahs) {
    final pagesMap = <int, List<Ayah>>{};
    for (final ayah in allAyahs) {
      pagesMap.putIfAbsent(ayah.page, () => []).add(ayah);
    }
    for (final list in pagesMap.values) {
      list.sort((a, b) => a.ayahNumber.compareTo(b.ayahNumber));
    }
    final pageNumbers = pagesMap.keys.toList()..sort();
    return pageNumbers
        .map((p) => _CombinedPage(mushafPageNumber: p, ayahs: pagesMap[p]!))
        .toList();
  }

  int _findInitialPageIndex() {
    if (widget.initialAyah != null) {
      for (var i = 0; i < _combinedPages.length; i++) {
        if (_combinedPages[i].ayahs.any(
          (a) =>
              a.surahId == widget.surahId &&
              a.ayahNumberInSurah == widget.initialAyah,
        )) {
          return i;
        }
      }
    }
    for (var i = 0; i < _combinedPages.length; i++) {
      if (_combinedPages[i].ayahs.any((a) => a.surahId == widget.surahId)) {
        return i;
      }
    }
    return 0;
  }

  void _onPageChanged(int index) {
    _currentPageIndex = index;
    if (index >= 0 && index < _combinedPages.length) {
      final page = _combinedPages[index];
      final newSurahId = page.primarySurahId;
      if (newSurahId != _activeSurahId) {
        _activeSurahId = newSurahId;
        _highlightedSurahId = null;
        _highlightedAyahNumber = null;
      }
      _saveProgressForPage(page.ayahs);
    }
    _maybeLoadMore(index);
    if (mounted) setState(() {});
  }

  Future<void> _maybeLoadMore(int pageIndex) async {
    if (_isLoadingMore) return;

    if (pageIndex >= _combinedPages.length - 3 && _maxLoadedSurah < 114) {
      _isLoadingMore = true;
      final repo = ref.read(quranRepositoryProvider);
      final newEnd = (_maxLoadedSurah + 5).clamp(1, 114);
      final newAyahs = <Ayah>[];
      for (var i = _maxLoadedSurah + 1; i <= newEnd; i++) {
        final result = await repo.getAyahsBySurah(i);
        result.fold((_) => null, (ayahs) => newAyahs.addAll(ayahs));
      }
      if (newAyahs.isNotEmpty) {
        final allAyahs = <Ayah>[];
        for (final p in _combinedPages) {
          allAyahs.addAll(p.ayahs);
        }
        allAyahs.addAll(newAyahs);
        _combinedPages = _buildCombinedPages(allAyahs);
        _maxLoadedSurah = newEnd;
      }
      _isLoadingMore = false;
      if (mounted) setState(() {});
    }

    if (pageIndex <= 2 && _minLoadedSurah > 1) {
      _isLoadingMore = true;
      final repo = ref.read(quranRepositoryProvider);
      final newStart = (_minLoadedSurah - 5).clamp(1, 114);
      final newAyahs = <Ayah>[];
      for (var i = newStart; i < _minLoadedSurah; i++) {
        final result = await repo.getAyahsBySurah(i);
        result.fold((_) => null, (ayahs) => newAyahs.addAll(ayahs));
      }
      if (newAyahs.isNotEmpty) {
        final oldLength = _combinedPages.length;
        final allAyahs = <Ayah>[...newAyahs];
        for (final p in _combinedPages) {
          allAyahs.addAll(p.ayahs);
        }
        _combinedPages = _buildCombinedPages(allAyahs);
        final addedPages = _combinedPages.length - oldLength;
        _currentPageIndex += addedPages;
        _minLoadedSurah = newStart;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pageController?.jumpToPage(_currentPageIndex);
        });
      }
      _isLoadingMore = false;
      if (mounted) setState(() {});
    }
  }

  void _saveProgressForAyahData(Ayah ayah) {
    ref
        .read(lastReadProvider.notifier)
        .setLastRead(ayah.surahId, ayah.ayahNumberInSurah, ayah.page);
    ref
        .read(readingProgressNotifierProvider.notifier)
        .saveProgress(
          surahId: ayah.surahId,
          ayahId: ayah.ayahNumberInSurah,
          page: ayah.page,
          juz: ayah.juz,
        );
  }

  void _saveProgressForPage(List<Ayah> ayahs) {
    if (ayahs.isEmpty) return;
    _saveProgressForAyahData(ayahs.first);
  }

  void _saveProgressForAyah(Ayah ayah) {
    if (mounted) {
      setState(() {
        _highlightedSurahId = ayah.surahId;
        _highlightedAyahNumber = ayah.ayahNumberInSurah;
      });
    }
    _saveProgressForAyahData(ayah);
  }

  void _onAyahTapped(Ayah ayah) {
    _saveProgressForAyah(ayah);
    final surah = _surahMap[ayah.surahId];
    if (surah != null) _showAyahOptionsMenu(surah, ayah);
  }

  List<int> _getPageIndicesForSurah(int surahId) {
    final indices = <int>[];
    for (var i = 0; i < _combinedPages.length; i++) {
      if (_combinedPages[i].ayahs.any((a) => a.surahId == surahId)) {
        indices.add(i);
      }
    }
    return indices;
  }

  Surah? get _activeSurah => _surahMap[_activeSurahId];

  void _showAyahOptionsMenu(Surah surah, Ayah ayah) {
    final parentContext = context;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: sheetContext.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetContext.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${surah.nameEnglish} : ${ayah.ayahNumberInSurah.toArabicNumber()}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.translate_rounded,
                  label: 'Translation',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    final option = _currentLanguageOption(ref);
                    Future.delayed(
                      Duration.zero,
                      () => _showTranslationSheet(ayah, option),
                    );
                  },
                ),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.auto_stories_rounded,
                  label: 'Tafsir',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    final option = _currentLanguageOption(ref);
                    Future.delayed(
                      Duration.zero,
                      () => _showTafsirSheetForAyah(ayah, option),
                    );
                  },
                ),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.play_circle_fill_rounded,
                  label: 'Play Audio',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _playAyahAudio(ayah);
                  },
                ),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.bookmark_outline_rounded,
                  label: 'Bookmark',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _bookmarkAyah(ayah);
                  },
                ),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.share_rounded,
                  label: 'Share',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _shareAyah(surah, ayah);
                  },
                ),
                _buildOptionTile(
                  sheetContext,
                  icon: Icons.edit_note_rounded,
                  label: 'Notes',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openAyahNotes(ayah);
                  },
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 22),
      ),
      title: Text(
        label,
        style: TextStyle(
          color: context.textPrimary,
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    );
  }

  void _showLanguagePicker(
    BuildContext context, {
    required String title,
    required ValueChanged<_LanguageOption> onSelected,
  }) {
    final languageOptions = AppConstants.translationIdToLanguageCode.entries
        .map(
          (entry) => _LanguageOption(
            translationId: entry.key,
            languageCode: entry.value,
            languageName: _languageName(entry.value),
          ),
        )
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
        ),
        decoration: BoxDecoration(
          color: sheetContext.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetContext.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      style: TextStyle(
                        color: sheetContext.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                ...languageOptions.map(
                  (option) => ListTile(
                    title: Text(option.languageName),
                    subtitle: Text(option.languageCode.toUpperCase()),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onSelected(option);
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTranslationSheet(
    Ayah ayah,
    _LanguageOption languageOption,
  ) async {
    final translationId = languageOption.translationId;
    final verseKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: ctx.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: FutureBuilder(
          future: ref
              .read(quranRepositoryProvider)
              .fetchVerseByKeyFromApi(
                verseKey,
                translations: '$translationId',
                words: false,
              ),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: Text('Failed to load translation'));
            }
            final verse = snapshot.data!.fold((_) => null, (v) => v);
            final text = verse?.translations?.isNotEmpty == true
                ? _cleanHtmlTags(verse!.translations!.first.text)
                : 'No translation available';
            return Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Text(text, style: TextStyle(color: ctx.textPrimary)),
              ),
            );
          },
        ),
      ),
    );
  }

  _LanguageOption _currentLanguageOption(WidgetRef ref) {
    final translationId = ref.read(translationLanguageProvider);
    final languageCode =
        AppConstants.translationIdToLanguageCode[translationId] ?? 'en';
    return _LanguageOption(
      translationId: translationId,
      languageCode: languageCode,
      languageName: _languageName(languageCode),
    );
  }

  Future<void> _showTafsirSheetForAyah(
    Ayah ayah,
    _LanguageOption languageOption,
  ) async {
    final languageCode = languageOption.languageCode;
    final verseKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';
    final tafsirId = await ref.read(
      defaultTafsirIdForTranslationProvider.future,
    );
    final tafsirResult = await ref
        .read(quranRepositoryProvider)
        .getVerseTafsir(tafsirId, verseKey, languageCode: languageCode);
    final tafsir = tafsirResult.fold((_) => null, (t) => t);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.9,
        ),
        decoration: BoxDecoration(
          color: ctx.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Text(
              tafsir == null
                  ? 'Failed to load tafsir'
                  : _cleanHtmlTags(tafsir.text),
              style: TextStyle(color: ctx.textPrimary, height: 1.6),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _playAyahAudio(Ayah ayah) async {
    final reciterId = ref.read(selectedAudioReciterProvider);
    final verseKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';
    final result = await ref
        .read(quranRepositoryProvider)
        .fetchVerseByKeyFromApi(verseKey, words: false, audio: reciterId);
    final verse = result.fold((_) => null, (v) => v);
    final rawUrl = verse?.audio?.url;
    if (rawUrl == null || rawUrl.isEmpty) {
      _showSnackBar('Ayah audio not available');
      return;
    }
    final url = rawUrl.startsWith('http')
        ? rawUrl
        : rawUrl.startsWith('//')
        ? 'https:$rawUrl'
        : 'https://verses.quran.com/$rawUrl';
    await ref
        .read(audioPlayerServiceProvider)
        .playAudio(audioUrl: url, surahId: ayah.surahId, reciterId: reciterId);
    ref.read(currentPlayingSurahIdProvider.notifier).state = ayah.surahId;
  }

  Future<void> _bookmarkAyah(Ayah ayah) async {
    await ref
        .read(bookmarkNotifierProvider.notifier)
        .toggleBookmark(ayah.surahId, ayah.ayahNumberInSurah);
    _showSnackBar('Bookmark updated');
  }

  Future<void> _shareAyah(Surah surah, Ayah ayah) async {
    await Share.share(
      '${ayah.textArabic}\n\n- ${surah.nameEnglish} ${ayah.ayahNumberInSurah}',
      subject: '${surah.nameEnglish} • Ayah ${ayah.ayahNumberInSurah}',
    );
  }

  Future<void> _openAyahNotes(Ayah ayah) async {
    final repo = ref.read(bookmarkRepositoryProvider);
    final existingResult = await repo.getBookmark(
      ayah.surahId,
      ayah.ayahNumberInSurah,
    );
    final existing = existingResult.fold((_) => null, (b) => b);

    final controller = TextEditingController(text: existing?.note ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Notes • ${ayah.surahId}:${ayah.ayahNumberInSurah}'),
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
      final add = await repo.addBookmark(
        Bookmark(
          surahId: ayah.surahId,
          ayahId: ayah.ayahNumberInSurah,
          createdAt: DateTime.now(),
          note: note.isEmpty ? null : note,
        ),
      );
      if (add.isLeft()) {
        _showSnackBar('Failed to save note.');
        return;
      }
      final reloaded = await repo.getBookmark(
        ayah.surahId,
        ayah.ayahNumberInSurah,
      );
      bookmark = reloaded.fold((_) => null, (b) => b);
    }

    if (bookmark?.id != null) {
      await repo.updateBookmarkNote(bookmark!.id!, note.isEmpty ? null : note);
      ref.read(bookmarkNotifierProvider.notifier).refresh();
      _showSnackBar(note.isEmpty ? 'Note cleared' : 'Note saved');
    }
  }

  void _showSnackBar(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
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

  String _languageName(String code) {
    switch (code) {
      case 'en':
        return 'English';
      case 'am':
        return 'Amharic';
      case 'so':
        return 'Somali';
      case 'om':
        return 'Oromo';
      default:
        return code.toUpperCase();
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final surah = _activeSurah;

    if (!_dataReady || surah == null || _combinedPages.isEmpty) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              _buildLoadingHeader(context, r),
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final surahPageIndices = _getPageIndicesForSurah(_activeSurahId);
    final surahPagePos = surahPageIndices.indexOf(_currentPageIndex);
    final totalSurahPages = surahPageIndices.length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, surah, r, surahPagePos, totalSurahPages),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                reverse: true,
                itemCount: _combinedPages.length,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final page = _combinedPages[index];
                  final surahIds = page.ayahs.map((a) => a.surahId).toSet();
                  final hasMultipleSurahs = surahIds.length > 1;

                  final String? highlightKey;
                  if (_highlightedSurahId != null &&
                      _highlightedAyahNumber != null) {
                    highlightKey =
                        '$_highlightedSurahId:$_highlightedAyahNumber';
                  } else {
                    highlightKey = null;
                  }

                  return QuranPageWidget(
                    ayahs: page.ayahs,
                    mushafPageNumber: page.mushafPageNumber,
                    primarySurah: hasMultipleSurahs
                        ? null
                        : _surahMap[page.primarySurahId],
                    surahMap: hasMultipleSurahs ? _surahMap : null,
                    isSingleSurah: !hasMultipleSurahs,
                    onAyahTap: _onAyahTapped,
                    highlightedVerseKey: highlightKey,
                  );
                },
              ),
            ),
            _buildAudioPlayer(surah, r),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingHeader(BuildContext context, Responsive r) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F4E8),
        border: Border(
          bottom: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new,
                color: AppColors.primary,
                size: 20,
              ),
            ),
          ),
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
                strokeWidth: 2,
              ),
            ),
          ),
          const SizedBox(width: 50),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Surah surah,
    Responsive r,
    int surahPageIndex,
    int totalSurahPages,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F4E8),
        border: Border(
          bottom: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.arrow_back_ios_new,
                color: AppColors.primary,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  surah.nameArabic,
                  style: TextStyle(
                    fontSize: r.sp(20),
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTextStyles.resolveArabicFontFamily(
                      ref.watch(arabicFontProvider),
                    ),
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  totalSurahPages > 0 && surahPageIndex >= 0
                      ? '${surahPageIndex + 1} / $totalSurahPages • ${surah.ayahCount} آيات'
                      : '${surah.ayahCount} آيات',
                  style: TextStyle(
                    fontSize: r.sp(11),
                    color: AppColors.primary.withValues(alpha: 0.7),
                    fontFamily: AppTextStyles.resolveArabicFontFamily(
                      ref.watch(arabicFontProvider),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              surah.isMakki ? 'مكية' : 'مدنية',
              style: TextStyle(
                fontSize: r.sp(12),
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
                fontFamily: AppTextStyles.resolveArabicFontFamily(
                  ref.watch(arabicFontProvider),
                ),
              ),
            ),
          ),
        ],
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
      margin: const EdgeInsets.all(16),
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
              ],
            ),
          ),
          if (isThisSurahLoaded) _buildProgressBar(r),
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
      await controller.playSurah(surahId);
    } catch (e) {
      debugPrint('Error starting surah audio (Arabic screen): $e');
    } finally {
      setState(() => _isLoading = false);
    }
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
          color: const Color(0xFFF8F4E8),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.3),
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
                  color: AppColors.primary,
                ),
              ),
            ),
            Divider(color: AppColors.primary.withValues(alpha: 0.2)),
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
                            : AppColors.primary.withValues(alpha: 0.1),
                        child: Icon(
                          Icons.person,
                          color: isSelected ? Colors.white : AppColors.primary,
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
                              : const Color(0xFF2D2D2D),
                        ),
                      ),
                      subtitle: reciter.style != null
                          ? Text(
                              reciter.style!,
                              style: const TextStyle(color: Color(0xFF666666)),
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

class _CombinedPage {
  final int mushafPageNumber;
  final List<Ayah> ayahs;

  const _CombinedPage({required this.mushafPageNumber, required this.ayahs});

  int get primarySurahId => ayahs.first.surahId;
}

class _LanguageOption {
  final int translationId;
  final String languageCode;
  final String languageName;

  const _LanguageOption({
    required this.translationId,
    required this.languageCode,
    required this.languageName,
  });
}
