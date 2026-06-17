import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

/// Displays one Mushaf page of Quran content with consistent styling.
/// Used by both SurahArabicScreen and JuzDetailScreen.
class QuranPageWidget extends ConsumerWidget {
  final List<Ayah> ayahs;
  final int mushafPageNumber;
  final Surah? primarySurah;
  final Map<int, Surah>? surahMap;
  final bool isSingleSurah;
  final ValueChanged<Ayah>? onAyahTap;
  final String? highlightedVerseKey;

  const QuranPageWidget({
    super.key,
    required this.ayahs,
    required this.mushafPageNumber,
    this.primarySurah,
    this.surahMap,
    this.isSingleSurah = true,
    this.onAyahTap,
    this.highlightedVerseKey,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ayahs.isEmpty) return const SizedBox.shrink();

    final r = context.responsive;
    final fontFamily = AppTextStyles.resolveArabicFontFamily(
      ref.watch(arabicFontProvider),
    );

    final firstAyah = ayahs.first;
    final firstAyahText = firstAyah.textArabic;
    final firstAyahHasBismillah = _hasBismillah(firstAyahText);
    final isStartOfSurah = firstAyah.ayahNumberInSurah == 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          _buildDecorativeHeader(r, fontFamily),
          if (isSingleSurah &&
              primarySurah != null &&
              primarySurah!.id != 1 &&
              primarySurah!.id != 9 &&
              isStartOfSurah &&
              !firstAyahHasBismillah)
            _buildBismillah(r, fontFamily),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: isSingleSurah
                  ? _buildArabicContent(
                      ayahs,
                      r,
                      fontFamily,
                      primarySurah?.id,
                      highlightedVerseKey,
                    )
                  : _buildMultiSurahContent(ayahs, r, fontFamily),
            ),
          ),
          _buildDecorativeFooter(r, fontFamily),
        ],
      ),
    );
  }

  bool _hasBismillah(String? text) {
    if (text == null || text.isEmpty) return false;
    final t = text.trim();
    return t.startsWith('بِسْمِ') ||
        t.startsWith('بسم') ||
        text.contains('بِسْمِ اللَّهِ') ||
        text.contains('بسم الله');
  }

  /// Extracts the text after Bismillah. Returns null if text doesn't start with Bismillah.
  /// Returns empty string if the entire ayah is only Bismillah (e.g. Surah 1, ayah 1).
  String? _getTextAfterBismillah(String? text) {
    if (text == null || text.isEmpty) return null;
    final t = text.trim().replaceAll('\uFEFF', ''); // BOM
    if (!t.startsWith('بِسْمِ') && !t.startsWith('بسم')) return null;

    // Bismillah ends with الرَّحِيمِ - match with ا or ٱ (U+0671)
    final raheemPattern = RegExp(
      r'[\u0627\u0671]لر[\u064B-\u0652\u0653\u0670]*ح[\u064B-\u0652\u0653\u0670]*ي[\u064B-\u0652\u0653\u0670]*مِ?\s*',
    );
    final match = raheemPattern.firstMatch(t);
    if (match != null) {
      return t.substring(match.end).trim();
    }
    // Fallback: known Bismillah endings
    const endings = ['ٱلرَّحِيمِ', 'الرَّحِيمِ', 'الرحيمِ', 'الرَّحِيم'];
    for (final e in endings) {
      final idx = t.indexOf(e);
      if (idx >= 0) return t.substring(idx + e.length).trim();
    }
    return null;
  }

  /// Builds Bismillah as a visually distinct block, separated from ayahs below.
  /// Uses padding and a divider for clarity so reciters are not confused.
  Widget _buildBismillah(Responsive r, String fontFamily) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: Text(
            'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
            style: TextStyle(
              fontSize: r.sp(24),
              fontFamily: fontFamily,
              color: AppColors.primary,
              height: 2,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        // Visual separator so Bismillah doesn't blend with ayahs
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

  Widget _buildArabicContent(
    List<Ayah> ayahs,
    Responsive r,
    String fontFamily, [
    int? surahId,
    String? highlightedKey,
  ]) {
    if (ayahs.isEmpty) return const SizedBox.shrink();

    final firstAyah = ayahs.first;
    final isStartOfSurah = firstAyah.ayahNumberInSurah == 1;
    final hasBismillahInFirst = _hasBismillah(firstAyah.textArabic);
    final shouldSeparateBismillah =
        surahId != null &&
        surahId != 9 &&
        isStartOfSurah &&
        hasBismillahInFirst;

    if (shouldSeparateBismillah) {
      final remainder = _getTextAfterBismillah(firstAyah.textArabic);
      final isBismillahOnly = remainder == null || remainder.isEmpty;

      final ayahsToRender = isBismillahOnly ? ayahs.skip(1).toList() : ayahs;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildBismillah(r, fontFamily),
          if (isBismillahOnly)
            ...[]
          else ...[
            RichText(
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              text: TextSpan(
                style: TextStyle(
                  fontSize: r.sp(24),
                  fontFamily: fontFamily,
                  color: const Color(0xFF2D2D2D),
                  height: 2.2,
                  letterSpacing: 0,
                ),
                children: [
                  TextSpan(
                    text: stripQuranicMarkers(remainder),
                    style: _ayahBodyStyle(
                      r,
                      isHighlighted: _isAyahHighlighted(
                        firstAyah,
                        highlightedKey,
                      ),
                    ),
                  ),
                  _buildAyahNumberSpan(
                    firstAyah,
                    r,
                    isHighlighted: _isAyahHighlighted(
                      firstAyah,
                      highlightedKey,
                    ),
                  ),
                ],
              ),
            ),
          ],
          _buildAyahsRichText(
            ayahsToRender,
            r,
            fontFamily,
            !isBismillahOnly,
            highlightedKey,
          ),
        ],
      );
    }

    return _buildAyahsRichText(ayahs, r, fontFamily, false, highlightedKey);
  }

  Widget _buildAyahsRichText(
    List<Ayah> ayahs,
    Responsive r,
    String fontFamily,
    bool skipFirst,
    String? highlightedKey,
  ) {
    final list = skipFirst ? ayahs.skip(1) : ayahs;

    return RichText(
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontSize: r.sp(24),
          fontFamily: fontFamily,
          color: const Color(0xFF2D2D2D),
          height: 2.2,
          letterSpacing: 0,
        ),
        children: [
          for (final ayah in list) ...[
            TextSpan(
              text: '${stripQuranicMarkers(ayah.textArabic)} ',
              style: _ayahBodyStyle(
                r,
                isHighlighted: _isAyahHighlighted(ayah, highlightedKey),
              ),
            ),
            _buildAyahNumberSpan(
              ayah,
              r,
              isHighlighted: _isAyahHighlighted(ayah, highlightedKey),
            ),
          ],
        ],
      ),
    );
  }

  InlineSpan _buildAyahNumberSpan(
    Ayah ayah,
    Responsive r, {
    required bool isHighlighted,
  }) {
    final style = TextStyle(
      color: isHighlighted ? const Color(0xFF1B5E20) : AppColors.primary,
      fontSize: r.sp(18),
      fontWeight: FontWeight.w600,
    );

    if (onAyahTap == null) {
      return TextSpan(
        text: '﴿${ayah.ayahNumberInSurah.toArabicNumber()}﴾ ',
        style: style,
      );
    }

    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: GestureDetector(
        onTap: () => onAyahTap?.call(ayah),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: isHighlighted
                ? const Color(0xFF81C784).withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '﴿${ayah.ayahNumberInSurah.toArabicNumber()}﴾',
            style: style,
          ),
        ),
      ),
    );
  }

  TextStyle? _ayahBodyStyle(Responsive r, {required bool isHighlighted}) {
    if (!isHighlighted) return null;
    return TextStyle(
      color: const Color(0xFF1B5E20),
      backgroundColor: const Color(0xFF81C784).withValues(alpha: 0.18),
      fontWeight: FontWeight.w600,
      fontSize: r.sp(24),
      height: 2.2,
      letterSpacing: 0,
    );
  }

  bool _isAyahHighlighted(Ayah ayah, String? highlightedKey) {
    if (highlightedKey == null) return false;
    final ayahKey = '${ayah.surahId}:${ayah.ayahNumberInSurah}';
    return ayahKey == highlightedKey;
  }

  Widget _buildMultiSurahContent(
    List<Ayah> ayahs,
    Responsive r,
    String fontFamily,
  ) {
    final blocks = <_SurahBlock>[];
    int currentSurahId = ayahs.first.surahId;
    var currentBlock = <Ayah>[ayahs.first];

    for (var i = 1; i < ayahs.length; i++) {
      final ayah = ayahs[i];
      if (ayah.surahId != currentSurahId) {
        blocks.add(_SurahBlock(surahId: currentSurahId, ayahs: currentBlock));
        currentSurahId = ayah.surahId;
        currentBlock = [ayah];
      } else {
        currentBlock.add(ayah);
      }
    }
    blocks.add(_SurahBlock(surahId: currentSurahId, ayahs: currentBlock));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks.map((block) {
        final surah = surahMap?[block.surahId];
        final firstAyahOfBlock = block.ayahs.first;
        final isStartOfSurah = firstAyahOfBlock.ayahNumberInSurah == 1;
        final needsBismillah =
            block.surahId != 1 &&
            block.surahId != 9 &&
            isStartOfSurah &&
            !_hasBismillah(firstAyahOfBlock.textArabic);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (blocks.length > 1) ...[
              if (surah != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    surah.nameArabic,
                    style: TextStyle(
                      fontSize: r.sp(16),
                      fontWeight: FontWeight.bold,
                      fontFamily: fontFamily,
                      color: AppColors.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (needsBismillah) _buildBismillah(r, fontFamily),
            ],
            _buildArabicContent(
              block.ayahs,
              r,
              fontFamily,
              block.surahId,
              highlightedVerseKey,
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildDecorativeHeader(Responsive r, String fontFamily) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primary.withValues(alpha: 0.05),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, AppColors.primary],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Icon(Icons.star, color: AppColors.primary, size: 16),
          ),
          Container(
            width: 40,
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, Colors.transparent],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecorativeFooter(Responsive r, String fontFamily) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.05),
            AppColors.primary.withValues(alpha: 0.15),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, AppColors.primary],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'ص ${mushafPageNumber.toArabicNumber()}',
              style: TextStyle(
                fontSize: r.sp(14),
                fontFamily: fontFamily,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            width: 60,
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, Colors.transparent],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SurahBlock {
  final int surahId;
  final List<Ayah> ayahs;

  _SurahBlock({required this.surahId, required this.ayahs});
}
