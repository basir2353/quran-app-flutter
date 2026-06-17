import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

/// Ayah card for Quran reading screen with Arabic, translation, and actions.
class AyahCard extends ConsumerWidget {
  final VerseApiModel verse;
  final String surahName;
  final String? arabicTextOverride;
  final VoidCallback? onAyahTap;
  final VoidCallback? onTafsirTap;
  final VoidCallback? onBookmarkTap;
  final VoidCallback? onPlayTap;
  final VoidCallback? onShareTap;
  final VoidCallback? onNotesTap;
  final bool isBookmarked;
  final bool isPlaying;

  const AyahCard({
    super.key,
    required this.verse,
    required this.surahName,
    this.arabicTextOverride,
    this.onAyahTap,
    this.onTafsirTap,
    this.onBookmarkTap,
    this.onPlayTap,
    this.onShareTap,
    this.onNotesTap,
    this.isBookmarked = false,
    this.isPlaying = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final translation = verse.translations?.isNotEmpty == true
        ? verse.translations!.first
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        onAyahTap?.call();
        _showAyahOptionsMenu(context, ref);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: isPlaying
              ? (isDark
                    ? AppColors.goldPrimary.withValues(alpha: 0.10)
                    : AppColors.goldPrimary.withValues(alpha: 0.06))
              : (isDark ? AppColors.surfaceDark : AppColors.bgSurface),
          borderRadius: BorderRadius.circular(AppRadius.large),
          border: Border.all(
            color: isPlaying
                ? AppColors.goldPrimary.withValues(alpha: 0.5)
                : (isDark ? AppColors.dividerDark : AppColors.goldFaint),
            width: 1,
          ),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: AppColors.goldPrimary.withValues(
                  alpha: isPlaying ? 0.12 : 0.06,
                ),
                blurRadius: 24,
                offset: const Offset(0, 10),
                spreadRadius: -10,
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, ref),
            _buildArabicText(context),
            if (translation != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(
                  color: isDark ? AppColors.dividerDark : AppColors.goldFaint,
                  height: 1,
                ),
              ),
            if (translation != null) _buildTranslation(context, translation),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.goldPrimary.withValues(alpha: 0.05)
            : AppColors.goldPrimary.withValues(alpha: 0.055),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.large),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.goldPrimary.withValues(alpha: 0.15)
                  : AppColors.goldPrimary.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '${verse.verseNumber}',
                style: TextStyle(
                  color: AppColors.goldPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  surahName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Verse ${verse.verseNumber} • Page ${verse.pageNumber}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _buildActionButton(
            context,
            icon: isPlaying
                ? Icons.pause_circle_filled
                : Icons.play_circle_filled,
            onTap: onPlayTap,
            isActive: isPlaying,
            size: 28,
          ),
          const SizedBox(width: 4),
          _buildActionButton(
            context,
            icon: isBookmarked ? Icons.bookmark : Icons.bookmark_outline,
            onTap: onBookmarkTap,
            isActive: isBookmarked,
          ),
          const SizedBox(width: 4),
          _buildActionButton(
            context,
            icon: Icons.more_horiz,
            onTap: () => _showAyahOptionsMenu(context, ref),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    VoidCallback? onTap,
    bool isActive = false,
    double size = 24,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          size: size,
          color: isActive
              ? AppColors.goldPrimary
              : (isDark ? AppColors.textSecondaryDark : AppColors.goldMuted),
        ),
      ),
    );
  }

  Widget _buildArabicText(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Consumer(
      builder: (context, ref, _) {
        final fontFamily = AppTextStyles.resolveArabicFontFamily(
          ref.watch(arabicFontProvider),
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Text(
            stripQuranicMarkers(arabicTextOverride ?? verse.textArabic),
            style: TextStyle(
              fontSize: 26,
              fontFamily: fontFamily,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
              height: 2.0,
              letterSpacing: 0,
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
          ),
        );
      },
    );
  }

  Widget _buildTranslation(
    BuildContext context,
    TranslationApiModel translation,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cleanText = _cleanHtmlTags(translation.text);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (translation.resourceName != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.goldPrimary.withValues(alpha: 0.10)
                      : AppColors.bgSubtle.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.translate, size: 12, color: AppColors.goldMuted),
                    const SizedBox(width: 4),
                    Text(
                      translation.resourceName!,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.goldMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Text(
            cleanText,
            style: TextStyle(
              fontSize: 15,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
              height: 1.7,
              fontWeight: FontWeight.w400,
            ),
            textAlign: TextAlign.left,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.backgroundDark.withValues(alpha: 0.3)
            : AppColors.bgBase.withValues(alpha: 0.5),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
      ),
      child: Row(
        children: [
          _buildMetaChip(
            context,
            Icons.layers_outlined,
            'Juz ${verse.juzNumber}',
          ),
          const SizedBox(width: 12),
          if (verse.hizbNumber != null)
            _buildMetaChip(
              context,
              Icons.donut_large_outlined,
              'Hizb ${verse.hizbNumber}',
            ),
          const Spacer(),
          GestureDetector(
            onTap: onTafsirTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.goldPrimary.withValues(alpha: 0.12)
                    : AppColors.bgSubtle.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppRadius.large),
                border: Border.all(color: AppColors.goldFaint),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_stories_outlined,
                    size: 16,
                    color: AppColors.goldMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Tafsir',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.goldMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(BuildContext context, IconData icon, String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : AppColors.goldFaint.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: isDark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _showAyahOptionsMenu(BuildContext context, WidgetRef ref) {
    final parentContext = context;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.bgSurface,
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
                      color: isDark
                          ? AppColors.dividerDark
                          : AppColors.goldFaint,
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
                      color: isDark
                          ? AppColors.goldPrimary.withValues(alpha: 0.12)
                          : AppColors.bgSubtle.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$surahName : ${verse.verseNumber}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.goldDark,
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
                      Future.delayed(Duration.zero, () {
                        if (!parentContext.mounted) return;
                        _showTranslationSheet(parentContext, ref, option);
                      });
                    },
                  ),
                  _buildOptionTile(
                    sheetContext,
                    icon: Icons.auto_stories_rounded,
                    label: 'Tafsir',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      final option = _currentLanguageOption(ref);
                      Future.delayed(Duration.zero, () {
                        if (!parentContext.mounted) return;
                        _showTafsirSheet(parentContext, ref, option);
                      });
                    },
                  ),
                  _buildOptionTile(
                    sheetContext,
                    icon: Icons.play_circle_fill_rounded,
                    label: 'Play Audio',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onPlayTap?.call();
                    },
                  ),
                  _buildOptionTile(
                    sheetContext,
                    icon: isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_outline_rounded,
                    label: 'Bookmark',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onBookmarkTap?.call();
                    },
                  ),
                  _buildOptionTile(
                    sheetContext,
                    icon: Icons.share_rounded,
                    label: 'Share',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      onShareTap?.call();
                    },
                  ),
                  _buildOptionTile(
                    sheetContext,
                    icon: Icons.edit_note_rounded,
                    label: 'Notes',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      if (onNotesTap != null) {
                        onNotesTap!.call();
                        return;
                      }
                      _showComingSoon(parentContext, 'Notes');
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ignore: unused_element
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
      builder: (sheetContext) {
        final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.bgSurface,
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
                      color: isDark
                          ? AppColors.dividerDark
                          : AppColors.goldFaint,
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
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.goldDark,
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
        );
      },
    );
  }

  void _showTranslationSheet(
    BuildContext context,
    WidgetRef ref,
    _LanguageOption languageOption,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.bgSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: FutureBuilder<_TranslationData>(
                future: _fetchTranslationByLanguage(ref, languageOption),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.goldPrimary,
                        ),
                      ),
                    );
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Failed to load translation for ${languageOption.languageName}.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    );
                  }

                  final data = snapshot.data!;
                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.dividerDark
                                  : AppColors.goldFaint,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Translation • ${languageOption.languageName}',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.goldDark,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (data.resourceName.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            data.resourceName,
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          data.text,
                          style: TextStyle(
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary,
                            fontSize: 15,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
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

  void _showTafsirSheet(
    BuildContext context,
    WidgetRef ref,
    _LanguageOption languageOption,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.bgSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: FutureBuilder<_TafsirData>(
                future: _fetchTafsirByLanguage(ref, languageOption),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.goldPrimary,
                        ),
                      ),
                    );
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Failed to load tafsir for ${languageOption.languageName}.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    );
                  }

                  final data = snapshot.data!;
                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.dividerDark
                                  : AppColors.goldFaint,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tafsir • ${languageOption.languageName}',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.goldDark,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (data.resourceName.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            data.resourceName,
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          data.text,
                          style: TextStyle(
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary,
                            fontSize: 15,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<_TranslationData> _fetchTranslationByLanguage(
    WidgetRef ref,
    _LanguageOption option,
  ) async {
    final chapterNumber = int.tryParse(verse.verseKey.split(':').first);
    if (chapterNumber == null) {
      throw Exception('Invalid verse key: ${verse.verseKey}');
    }

    final repository = ref.read(quranRepositoryProvider);
    final result = await repository.fetchVersesByChapterFromApi(
      chapterNumber,
      translations: option.translationId.toString(),
      words: false,
      perPage: 300,
    );

    return result.fold((failure) => throw Exception(failure.message), (verses) {
      final currentVerse = verses
          .where((v) => v.verseNumber == verse.verseNumber)
          .first;
      final translation = currentVerse.translations?.isNotEmpty == true
          ? currentVerse.translations!.first
          : null;
      if (translation == null) {
        throw Exception('No translation found');
      }

      return _TranslationData(
        text: _cleanHtmlTags(translation.text),
        resourceName: translation.resourceName ?? '',
      );
    });
  }

  Future<_TafsirData> _fetchTafsirByLanguage(
    WidgetRef ref,
    _LanguageOption option,
  ) async {
    final repository = ref.read(quranRepositoryProvider);

    final tafsirsResult = await repository.getTafsirs(
      language: option.languageCode,
    );
    final tafsirId = tafsirsResult.fold(
      (_) => AppConstants.defaultTafsirId,
      (tafsirs) =>
          tafsirs.isNotEmpty ? tafsirs.first.id : AppConstants.defaultTafsirId,
    );

    final tafsirResult = await repository.getVerseTafsir(
      tafsirId,
      verse.verseKey,
      languageCode: option.languageCode,
    );

    return tafsirResult.fold(
      (failure) => throw Exception(failure.message),
      (tafsir) => _TafsirData(
        text: _cleanHtmlTags(tafsir.text),
        resourceName: tafsir.resourceName ?? '',
      ),
    );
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

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature coming soon'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildOptionTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.goldPrimary.withValues(alpha: 0.12)
              : AppColors.bgSubtle.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.goldMuted, size: 22),
      ),
      title: Text(
        label,
        style: TextStyle(
          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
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

class _TranslationData {
  final String text;
  final String resourceName;

  const _TranslationData({required this.text, required this.resourceName});
}

class _TafsirData {
  final String text;
  final String resourceName;

  const _TafsirData({required this.text, required this.resourceName});
}
