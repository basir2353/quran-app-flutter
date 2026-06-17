import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/constants/app_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/khatmah.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/khatmah_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/reading_progress_providers.dart';
import 'package:quran_app/presentation/widgets/quran_page_widget.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class KhatmahReaderScreen extends ConsumerStatefulWidget {
  const KhatmahReaderScreen({super.key});

  @override
  ConsumerState<KhatmahReaderScreen> createState() =>
      _KhatmahReaderScreenState();
}

class _KhatmahReaderScreenState extends ConsumerState<KhatmahReaderScreen> {
  late PageController _pageController;
  int _currentMushafPage = 1;
  int _todayStartPage = 1;
  int _todayEndPage = 20;
  String? _highlightedVerseKey;
  bool _initialized = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _initFromKhatmah(Khatmah khatmah) {
    if (_initialized) return;
    _initialized = true;
    _currentMushafPage = khatmah.currentPage;
    _todayStartPage = khatmah.todayStartPage;
    _todayEndPage = khatmah.todayEndPage;
    _pageController = PageController(initialPage: _currentMushafPage - 1);
  }

  void _onPageChanged(int index) {
    final mushafPage = index + 1;
    if (!mounted) return;
    setState(() {
      _currentMushafPage = mushafPage;
      _highlightedVerseKey = null;
    });

    // Fire-and-forget DB update — no state reload, no rebuild
    ref.read(khatmahNotifierProvider.notifier).updatePage(mushafPage);

    _saveReadingProgress(mushafPage);
  }

  void _saveReadingProgress(int mushafPage) {
    final ayahs = ref.read(ayahsByPageProvider(mushafPage)).valueOrNull;
    if (ayahs != null && ayahs.isNotEmpty) {
      final first = ayahs.first;
      ref
          .read(lastReadProvider.notifier)
          .setLastRead(first.surahId, first.ayahNumberInSurah, first.page);
      ref
          .read(readingProgressNotifierProvider.notifier)
          .saveProgress(
            surahId: first.surahId,
            ayahId: first.ayahNumberInSurah,
            page: first.page,
            juz: first.juz,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final surahsAsync = ref.watch(surahsProvider);

    // Only read khatmah once for initialization; don't watch it during reading
    if (!_initialized) {
      final khatmahAsync = ref.read(khatmahNotifierProvider);
      return khatmahAsync.when(
        data: (khatmah) {
          if (khatmah == null || !khatmah.isActive) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) context.pop();
            });
            return const SizedBox.shrink();
          }
          _initFromKhatmah(khatmah);
          return _buildReader(context, surahsAsync);
        },
        loading: () => _buildLoading(),
        error: (_, _) => _buildError(context),
      );
    }

    return _buildReader(context, surahsAsync);
  }

  Widget _buildReader(
    BuildContext context,
    AsyncValue<List<Surah>> surahsAsync,
  ) {
    final surahMap =
        surahsAsync.whenOrNull(
          data: (surahs) => {for (final s in surahs) s.id: s},
        ) ??
        {};

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                reverse: true,
                itemCount: AppConstants.totalPages,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final pageNum = index + 1;
                  return _KhatmahPage(
                    pageNumber: pageNum,
                    surahMap: surahMap,
                    highlightedVerseKey: _highlightedVerseKey,
                    onAyahTap: (ayah) => _onAyahTapped(ayah),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Scaffold _buildLoading() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }

  Scaffold _buildError(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Error loading khatmah'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.pop(),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isInTodayRange =
        _currentMushafPage >= _todayStartPage &&
        _currentMushafPage <= _todayEndPage;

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
                const Text(
                  'Khatmah',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isInTodayRange
                      ? 'Page $_currentMushafPage / $_todayEndPage (Today)'
                      : 'Page $_currentMushafPage / ${AppConstants.totalPages}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.primary.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 42),
        ],
      ),
    );
  }

  void _onAyahTapped(Ayah ayah) {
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
  }
}

class _KhatmahPage extends ConsumerWidget {
  final int pageNumber;
  final Map<int, Surah> surahMap;
  final String? highlightedVerseKey;
  final ValueChanged<Ayah>? onAyahTap;

  const _KhatmahPage({
    required this.pageNumber,
    required this.surahMap,
    this.highlightedVerseKey,
    this.onAyahTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ayahsAsync = ref.watch(ayahsByPageProvider(pageNumber));

    return ayahsAsync.when(
      data: (ayahs) {
        if (ayahs.isEmpty) {
          return const Center(child: Text('No content'));
        }
        final hasMultipleSurahs =
            ayahs.map((a) => a.surahId).toSet().length > 1;
        return QuranPageWidget(
          ayahs: ayahs,
          mushafPageNumber: pageNumber,
          surahMap: surahMap.isNotEmpty ? surahMap : null,
          isSingleSurah: !hasMultipleSurahs,
          onAyahTap: onAyahTap,
          highlightedVerseKey: highlightedVerseKey,
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (_, _) => const Center(child: Text('Failed to load page')),
    );
  }
}
