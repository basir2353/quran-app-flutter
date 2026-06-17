import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/bookmark.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/bookmark_providers.dart';
import 'package:quran_app/presentation/providers/reading_progress_providers.dart';
import 'package:quran_app/presentation/widgets/quran_page_widget.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class JuzDetailScreen extends ConsumerStatefulWidget {
  final int juzNumber;

  const JuzDetailScreen({super.key, required this.juzNumber});

  @override
  ConsumerState<JuzDetailScreen> createState() => _JuzDetailScreenState();
}

class _JuzDetailScreenState extends ConsumerState<JuzDetailScreen> {
  int _currentPageIndex = 0;
  String? _highlightedVerseKey;

  Map<int, List<Ayah>> _groupAyahsByMushafPage(List<Ayah> ayahs) {
    final pages = <int, List<Ayah>>{};
    for (final ayah in ayahs) {
      pages.putIfAbsent(ayah.page, () => []).add(ayah);
    }
    return pages;
  }

  @override
  Widget build(BuildContext context) {
    final ayahsAsync = ref.watch(ayahsByJuzProvider(widget.juzNumber));
    final surahsAsync = ref.watch(surahsProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: ayahsAsync.when(
                data: (ayahs) {
                  final pagesMap = _groupAyahsByMushafPage(ayahs);
                  final pageNumbers = pagesMap.keys.toList()..sort();
                  final totalPages = pageNumbers.length;

                  if (totalPages == 0) {
                    return const Center(child: Text('No content'));
                  }

                  final surahMap =
                      surahsAsync.whenOrNull(
                        data: (surahs) => {for (final s in surahs) s.id: s},
                      ) ??
                      {};

                  return PageView.builder(
                    reverse: true,
                    itemCount: totalPages,
                    onPageChanged: (index) {
                      _currentPageIndex = index;
                      if (mounted) setState(() {});
                    },
                    itemBuilder: (context, index) {
                      final pageNum = pageNumbers[index];
                      final pageAyahs = pagesMap[pageNum] ?? [];
                      final hasMultipleSurahs =
                          pageAyahs.map((a) => a.surahId).toSet().length > 1;
                      return QuranPageWidget(
                        ayahs: pageAyahs,
                        mushafPageNumber: pageNum,
                        surahMap: surahMap.isNotEmpty ? surahMap : null,
                        isSingleSurah: !hasMultipleSurahs,
                        onAyahTap: (ayah) => _onAyahTapped(ayah, surahMap),
                        highlightedVerseKey: _highlightedVerseKey,
                      );
                    },
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (error, stack) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 16),
                      Text('Error: $error'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () =>
                            ref.refresh(ayahsByJuzProvider(widget.juzNumber)),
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

  Widget _buildHeader(BuildContext context) {
    final ayahsAsync = ref.watch(ayahsByJuzProvider(widget.juzNumber));
    final totalPages =
        ayahsAsync.whenOrNull(
          data: (ayahs) {
            final pages = _groupAyahsByMushafPage(ayahs);
            return pages.keys.length;
          },
        ) ??
        0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: context.backgroundColor,
        border: Border(bottom: BorderSide(color: context.dividerColor)),
      ),
      child: Row(
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'الجزء ${widget.juzNumber.toArabicNumber()}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTextStyles.resolveArabicFontFamily(
                      ref.watch(arabicFontProvider),
                    ),
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  totalPages > 0
                      ? 'Juz ${widget.juzNumber} • ${_currentPageIndex + 1} / $totalPages'
                      : 'Juz ${widget.juzNumber}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.primary.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButtonWithEffect(onTap: () {}, icon: Icons.more_vert),
        ],
      ),
    );
  }

  void _onAyahTapped(Ayah ayah, Map<int, Surah> surahMap) {
    setState(() {
      _highlightedVerseKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';
    });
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
    final surah = surahMap[ayah.surahId];
    if (surah != null) {
      _showAyahOptionsMenu(ayah, surah);
    }
  }

  void _showAyahOptionsMenu(Ayah ayah, Surah surah) {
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
                _optionTile(
                  sheetContext,
                  Icons.translate_rounded,
                  'Translation',
                  () {
                    Navigator.pop(sheetContext);
                    final option = _currentLanguageOption(ref);
                    Future.delayed(
                      Duration.zero,
                      () => _showTranslationSheet(ayah, option),
                    );
                  },
                ),
                _optionTile(
                  sheetContext,
                  Icons.auto_stories_rounded,
                  'Tafsir',
                  () {
                    Navigator.pop(sheetContext);
                    final option = _currentLanguageOption(ref);
                    Future.delayed(
                      Duration.zero,
                      () => _showTafsirSheetForAyah(ayah, option),
                    );
                  },
                ),
                _optionTile(
                  sheetContext,
                  Icons.play_circle_fill_rounded,
                  'Play Audio',
                  () {
                    Navigator.pop(sheetContext);
                    _playAyahAudio(ayah);
                  },
                ),
                _optionTile(
                  sheetContext,
                  Icons.bookmark_outline_rounded,
                  'Bookmark',
                  () {
                    Navigator.pop(sheetContext);
                    _bookmarkAyah(ayah);
                  },
                ),
                _optionTile(sheetContext, Icons.share_rounded, 'Share', () {
                  Navigator.pop(sheetContext);
                  _shareAyah(surah, ayah);
                }),
                _optionTile(sheetContext, Icons.edit_note_rounded, 'Notes', () {
                  Navigator.pop(sheetContext);
                  _openAyahNotes(ayah);
                }),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionTile(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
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
            if (!snapshot.hasData)
              return const Center(child: Text('Failed to load translation'));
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
    final result = await ref
        .read(quranRepositoryProvider)
        .getVerseTafsir(tafsirId, verseKey, languageCode: languageCode);
    final tafsir = result.fold((_) => null, (t) => t);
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
      _snack('Ayah audio not available');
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
    _snack('Bookmark updated');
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
        _snack('Failed to save note.');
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
      _snack(note.isEmpty ? 'Note cleared' : 'Note saved');
    }
  }

  void _snack(String text) {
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
