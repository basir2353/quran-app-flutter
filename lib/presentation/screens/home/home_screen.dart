import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/services/notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/presentation/providers/bookmark_providers.dart';
import 'package:quran_app/presentation/providers/prayer_times_providers.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart'
    show DailyVerseInfo, dailyVersesProvider;
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:share_plus/share_plus.dart';

// Dark-aware palette — resolves per-build.
Color _bg(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.backgroundDark : const Color(0xFFF8FAF7);
Color _card(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.surfaceDark : const Color(0xFFFFFFFF);
const _green = Color(0xFF2E7D32);
Color _gold(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.goldPrimary : const Color(0xFFD4A24C);
Color _textPrimary(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.textPrimaryDark : const Color(0xFF1F2937);
Color _textSecondary(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.textSecondaryDark : const Color(0xFF6B7280);
Color _border(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? AppColors.dividerDark : const Color(0x0D000000);

/// Pastel gradient tiles in dark theme need dark copy (global [_textPrimary] is light-on-navy).
Color _exploreTitleOnTile(BuildContext c, {required bool pastelGradientInDark}) {
  if (pastelGradientInDark) return const Color(0xFF0F172A);
  return _textPrimary(c);
}

Color _exploreSubtitleOnTile(BuildContext c, {required bool pastelGradientInDark}) {
  if (pastelGradientInDark) return const Color(0xFF475569);
  return _textSecondary(c);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedFilterIndex = 0;
  bool _profileDialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(locationPositionProvider.notifier).requestLocation();
      _maybeShowProfileDialog();
    });
  }

  Future<void> _maybeShowProfileDialog() async {
    if (_profileDialogShown) return;
    final showPrompt = await ref.read(
      shouldShowCompleteProfilePromptProvider.future,
    );
    if (!mounted) return;
    if (showPrompt) {
      _profileDialogShown = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Complete your profile'),
          content: const Text('Complete your profile to unlock full features.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Later'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/profile-completion');
              },
              child: const Text('Complete'),
            ),
          ],
        ),
      );
    }
  }

  List<_QuickItem> get _quickItems => [
    _QuickItem(
      icon: Icons.menu_book_outlined,
      label: 'Read Quran',
      onTap: () => context.push('/surahs'),
    ),
    _QuickItem(
      icon: Icons.translate_outlined,
      label: 'Arabic Learning',
      onTap: () => context.push('/surahs-arabic'),
    ),
    _QuickItem(
      icon: Icons.headphones_outlined,
      label: 'Listen',
      onTap: () => context.push('/audio'),
    ),
    _QuickItem(
      icon: Icons.favorite_border_rounded,
      label: 'Duas',
      onTap: () => context.push('/duas'),
    ),
  ];

  List<_ExploreItem> get _exploreItems => [
    _ExploreItem(
      title: 'Read Quran',
      subtitle: 'Tafseer, translations & recitations',
      icon: Icons.menu_book_outlined,
      route: '/surahs',
      category: _ExploreCategory.islamic,
      gradient: const [Color(0xFFFDE7C7), Color(0xFFF8D9A0)],
      type: _ExploreCardType.large,
    ),
    _ExploreItem(
      title: 'Prayer Times',
      subtitle: 'Accurate times & Azan',
      icon: Icons.access_time_outlined,
      route: '/prayer-times',
      category: _ExploreCategory.rituals,
      gradient: const [Color(0xFFE6F4EA), Color(0xFFCDE8D5)],
      type: _ExploreCardType.smallGradient,
    ),
    _ExploreItem(
      title: 'Listen',
      subtitle: 'Quran, lectures & podcasts',
      icon: Icons.headphones_outlined,
      route: '/audio',
      category: _ExploreCategory.learning,
      gradient: const [Color(0xFFEDE9FE), Color(0xFFDDD6FE)],
      type: _ExploreCardType.smallGradient,
    ),
    _ExploreItem(
      title: 'Duas',
      subtitle: 'Authentic duas for every need',
      icon: Icons.front_hand_outlined,
      route: '/duas',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.medium,
    ),
    _ExploreItem(
      title: 'Bookmarks',
      subtitle: 'Save and organize your favorites',
      icon: Icons.bookmark_border_rounded,
      route: '/bookmarks',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.medium,
    ),
    _ExploreItem(
      title: 'Tasbeeh',
      subtitle: 'Digital Tasbeeh counter',
      icon: Icons.add_circle_outline_rounded,
      route: '/tasbeeh',
      category: _ExploreCategory.rituals,
      gradient: const [Color(0xFFF3E8FF), Color(0xFFE9D5FF)],
      type: _ExploreCardType.wide,
    ),
    _ExploreItem(
      title: 'Qiblah',
      subtitle: 'Find direction of Qiblah',
      icon: Icons.navigation_outlined,
      route: '/qiblah',
      category: _ExploreCategory.rituals,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Masjid Finder',
      subtitle: 'Find masjids near you',
      icon: Icons.mosque_outlined,
      route: '/masjid-finder',
      category: _ExploreCategory.rituals,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Allah Names',
      subtitle: '99 Beautiful Names',
      icon: Icons.auto_awesome_outlined,
      route: '/asma-ul-husna',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Calendar',
      subtitle: 'Islamic events & dates',
      icon: Icons.event_note_outlined,
      route: '/islamic-calendar',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Zakat',
      subtitle: 'Calculate your Zakat',
      icon: Icons.monetization_on_outlined,
      route: '/zakat',
      category: _ExploreCategory.rituals,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Daily Inspiration',
      subtitle: 'Quotes to uplift your soul',
      icon: Icons.favorite_border_rounded,
      route: '/surahs',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Sadaqah',
      subtitle: 'Give charity with ease',
      icon: Icons.volunteer_activism_outlined,
      route: '/sadaqa/give',
      category: _ExploreCategory.rituals,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Announcements',
      subtitle: 'Community announcements',
      icon: Icons.campaign_outlined,
      route: '/announcements',
      category: _ExploreCategory.islamic,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Community',
      subtitle: 'Connect with Muslim community',
      icon: Icons.groups_outlined,
      route: '/posts',
      category: _ExploreCategory.learning,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Report Issue',
      subtitle: 'Help us improve the app',
      icon: Icons.flag_outlined,
      route: '/issues/report',
      category: _ExploreCategory.learning,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'My Issues',
      subtitle: 'Track your submissions',
      icon: Icons.description_outlined,
      route: '/issues/my',
      category: _ExploreCategory.learning,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Quran Learning',
      subtitle: 'Learn Quran step by step',
      icon: Icons.local_library_outlined,
      route: '/quran-learning',
      category: _ExploreCategory.learning,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'E-Learning',
      subtitle: 'Islamic courses & classes',
      icon: Icons.school_outlined,
      route: '/e-learning',
      category: _ExploreCategory.learning,
      type: _ExploreCardType.compact,
    ),
    _ExploreItem(
      title: 'Hajj & Umrah',
      subtitle: 'Guides & resources for pilgrims',
      icon: Icons.inventory_2_outlined,
      route: '/hajj',
      category: _ExploreCategory.rituals,
      type: _ExploreCardType.compact,
    ),
  ];

  List<_ExploreItem> get _filteredExploreItems {
    final selected = _ExploreCategory.values[_selectedFilterIndex];
    if (selected == _ExploreCategory.all) return _exploreItems;
    return _exploreItems.where((item) => item.category == selected).toList();
  }

  @override
  Widget build(BuildContext context) {
    final dailyVersesAsync = ref.watch(dailyVersesProvider);
    final user = ref.watch(authUserProvider).valueOrNull;
    final hPad = context.responsive.horizontalPadding;
    final bottomClearance =
        context.responsive.isTabletOrWider ? 32.0 : 120.0;

    return Scaffold(
      backgroundColor: _bg(context),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
              sliver: SliverToBoxAdapter(
                child: _HomeHeader(
                  name: _displayName(user),
                  onNotifications: () => context.push('/notifications'),
                  onMenu: () => context.push('/settings'),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 0),
              sliver: SliverToBoxAdapter(child: _buildQuranHero()),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  top: AppSpacing.sectionGapFor(context),
                ),
                child: _buildQuickAccess(),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 0),
              sliver: SliverToBoxAdapter(
                child: _buildPrayerAndVerseRow(dailyVersesAsync),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 0),
              sliver: SliverToBoxAdapter(child: _buildExploreHeader()),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 16, hPad, bottomClearance),
              sliver: SliverToBoxAdapter(child: _buildExploreGrid()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerAndVerseRow(AsyncValue<List<DailyVerseInfo>> dailyVersesAsync) {
    final useRow = context.responsive.isTabletOrWider;
    final verse = dailyVersesAsync.when(
      data: (verses) => _DailyVerseSection(
        verses: verses
            .map(
              (v) => _DailyVerse(
                arabicText: stripQuranicMarkers(v.ayah.textArabic),
                translation: v.translation,
                surahName: v.surahName,
                surahId: v.ayah.surahId,
                ayahId: v.ayah.id,
                verseNumber: v.ayah.ayahNumberInSurah,
              ),
            )
            .toList(),
      ),
      loading: () => const _DailyVerseLoading(),
      error: (err, st) => const _DailyVerseError(),
    );

    if (!useRow) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PrayerTimeCard(),
          Padding(
            padding: EdgeInsets.only(top: AppSpacing.sectionGapFor(context)),
            child: verse,
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _PrayerTimeCard()),
        SizedBox(width: AppSpacing.md),
        Expanded(child: verse),
      ],
    );
  }

  String _displayName(Map<String, dynamic>? user) {
    final value = user?['name'] ?? user?['fullName'] ?? user?['username'];
    final name = value?.toString().trim();
    return name == null || name.isEmpty ? 'Zain Khalid' : name;
  }

  Widget _buildQuranHero() {
    final lastRead = ref.watch(lastReadProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleCol = _exploreTitleOnTile(
      context,
      pastelGradientInDark: isDark,
    );
    final subtitleCol = _exploreSubtitleOnTile(
      context,
      pastelGradientInDark: isDark,
    );
    final watermark = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.22);
    final progressTrack = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.55);

    return _PressableScale(
      onTap: () {
        if (lastRead != null) {
          context.push(
            '/surah-arabic/${lastRead.surahId}?ayah=${lastRead.ayahId}',
          );
        } else {
          context.push('/surahs-arabic');
        }
      },
      child: Container(
        height: 176,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: _softDecoration(context,
          radius: 24,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFDE7C7), Color(0xFFF8D9A0)],
          ),
          shadowColor: _gold(context).withValues(alpha: 0.18),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -16,
              bottom: -26,
              child: Image.asset(
                AssetPaths.quranImage,
                width: 140,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.menu_book_rounded,
                  size: 108,
                  color: _green.withValues(alpha: 0.16),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 6,
              child: Icon(
                Icons.auto_stories_outlined,
                size: 88,
                color: watermark,
              ),
            ),
            SizedBox(
              width: MediaQuery.of(context).size.width * 0.55,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quran Kareem',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: titleCol,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Continue your journey with the Quran',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: subtitleCol,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: lastRead == null
                                ? 0.18
                                : (lastRead.surahId / 114).clamp(0.08, 1.0),
                            minHeight: 7,
                            backgroundColor: progressTrack,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              _green,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        lastRead == null ? '18%' : '${lastRead.surahId}/114',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: titleCol,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: _green,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      onTap: () {
                        if (lastRead != null) {
                          context.push(
                            '/surah-arabic/${lastRead.surahId}?ayah=${lastRead.ayahId}',
                          );
                        } else {
                          context.push('/surahs-arabic');
                        }
                      },
                      borderRadius: BorderRadius.circular(999),
                      splashColor: Colors.white.withValues(alpha: 0.14),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Text(
                          'Resume Reading →',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(title: 'Quick Access'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _quickItems.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              return _QuickAccessCard(item: _quickItems[index]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExploreHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Discover More'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(_ExploreCategory.values.length, (index) {
            final category = _ExploreCategory.values[index];
            final isActive = index == _selectedFilterIndex;
            return ChoiceChip(
              label: Text(category.label),
              selected: isActive,
              onSelected: (_) => setState(() => _selectedFilterIndex = index),
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isActive ? Colors.white : _textSecondary(context),
              ),
              selectedColor: _green,
              backgroundColor: _bg(context),
              side: BorderSide(color: isActive ? _green : _border(context)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildExploreGrid() {
    final items = _filteredExploreItems;
    final n = context.responsive.gridCrossAxisCount;
    return StaggeredGrid.count(
      crossAxisCount: n,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        for (var i = 0; i < items.length; i++)
          StaggeredGridTile.count(
            crossAxisCellCount: _exploreVisualFor(i) == _ExploreVisual.wide
                ? n
                : 1,
            mainAxisCellCount: _exploreTileHeight(items[i], i),
            child: _FeatureCard(
              item: items[i],
              visual: _exploreVisualFor(i),
              onTap: () => context.push(items[i].route),
            ),
          ),
      ],
    );
  }

  _ExploreVisual _exploreVisualFor(int index) {
    if (index == 0) return _ExploreVisual.tall;
    if (index > 0 && index % 7 == 5) return _ExploreVisual.wide;
    return _ExploreVisual.square;
  }

  double _exploreTileHeight(_ExploreItem item, int index) {
    if (item.title == 'My Issues') return 0.92;
    if (item.title == 'Masjid Finder') return 0.92;
    if (item.title == 'Allah Names') return 0.92;
    if (item.title == 'Duas') return 0.92;
    return switch (_exploreVisualFor(index)) {
      _ExploreVisual.tall => 1.42,
      _ExploreVisual.square => 0.78,
      _ExploreVisual.wide => 0.58,
    };
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.name,
    required this.onNotifications,
    required this.onMenu,
  });

  final String name;
  final VoidCallback onNotifications;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final hijri = HijriCalendar.now();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Assalamu Alaikum 👋',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary(context),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary(context),
                  letterSpacing: -0.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _card(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _border(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DateFormat('EEE, d MMM').format(DateTime.now()),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary(context),
                ),
              ),
              Text(
                '${hijri.getLongMonthName()} ${hijri.hDay}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _gold(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _NotificationBell(onTap: onNotifications),
        const SizedBox(width: 8),
        _RoundIconButton(icon: Icons.menu_rounded, onTap: onMenu),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action});

  final String title;
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _textPrimary(context),
            letterSpacing: -0.35,
          ),
        ),
        const Spacer(),
        if (action != null)
          Text(
            action!,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _green,
            ),
          ),
      ],
    );
  }
}

class _QuickItem {
  const _QuickItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _QuickAccessCard extends StatelessWidget {
  const _QuickAccessCard({required this.item});

  final _QuickItem item;

  @override
  Widget build(BuildContext context) {
    return _PressableScale(
      onTap: item.onTap,
      child: Container(
        width: 104,
        padding: const EdgeInsets.all(14),
        decoration: _softDecoration(context, radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, color: _green, size: 22),
            ),
            const Spacer(),
            Text(
              item.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.18,
                fontWeight: FontWeight.w800,
                color: _textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerTimeCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nextState = ref.watch(nextPrayerStateProvider);
    final timingsAsync = ref.watch(prayerTimingsProvider);
    final timings = timingsAsync.valueOrNull;
    final prayers =
        timings?.orderedPrayers ?? const <({String name, String time})>[];
    final activeIndex = prayers.indexWhere(
      (p) => p.name == nextState?.nextPrayerName,
    );
    final upcoming = _upcomingPrayer(prayers, activeIndex);

    return _PressableScale(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: _softDecoration(context, radius: 20),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              top: 4,
              child: Icon(
                Icons.mosque_outlined,
                size: 110,
                color: _green.withValues(alpha: 0.07),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Next Prayer',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textSecondary(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            nextState?.nextPrayerName ?? 'Enable Location',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            nextState?.nextPrayerTimeFormatted ?? '--:--',
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: _green,
                              letterSpacing: -1.0,
                            ),
                          ),
                          Text(
                            nextState == null
                                ? 'Tap to set your prayer location'
                                : 'Starts in ${nextState.countdownFormatted}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        upcoming,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _green,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (prayers.isEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: 0.25,
                      minHeight: 6,
                      backgroundColor: _green.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _green.withValues(alpha: 0.35),
                      ),
                    ),
                  )
                else
                  _PrayerTimeline(prayers: prayers, activeIndex: activeIndex),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _upcomingPrayer(
    List<({String name, String time})> prayers,
    int activeIndex,
  ) {
    if (prayers.isEmpty || activeIndex < 0) return 'Upcoming: --';
    final next = prayers[(activeIndex + 1) % prayers.length];
    return 'Upcoming: ${next.name} ${_formatPrayerTime(next.time)}';
  }
}

class _PrayerTimeline extends StatelessWidget {
  const _PrayerTimeline({required this.prayers, required this.activeIndex});

  final List<({String name, String time})> prayers;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(prayers.length, (index) {
        final prayer = prayers[index];
        final active = index == activeIndex;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  if (index > 0)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index <= activeIndex
                            ? _green.withValues(alpha: 0.42)
                            : _border(context),
                      ),
                    )
                  else
                    const Spacer(),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: active ? 12 : 8,
                    height: active ? 12 : 8,
                    decoration: BoxDecoration(
                      color: active ? _green : _green.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (index < prayers.length - 1)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index < activeIndex
                            ? _green.withValues(alpha: 0.42)
                            : _border(context),
                      ),
                    )
                  else
                    const Spacer(),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                prayer.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? _green : _textSecondary(context),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _DailyVerseSection extends ConsumerStatefulWidget {
  const _DailyVerseSection({required this.verses});

  final List<_DailyVerse> verses;

  @override
  ConsumerState<_DailyVerseSection> createState() => _DailyVerseSectionState();
}

class _DailyVerseSectionState extends ConsumerState<_DailyVerseSection> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.verses.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(title: 'Daily Verse'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 254,
          child: PageView.builder(
            controller: _controller,
            physics: const BouncingScrollPhysics(),
            itemCount: widget.verses.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _DailyVerseCard(verse: widget.verses[index]),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.verses.length, (index) {
            final active = index == _index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: active ? 22 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: active ? _green : _border(context),
                borderRadius: BorderRadius.circular(999),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _DailyVerseCard extends ConsumerWidget {
  const _DailyVerseCard({required this.verse});

  final _DailyVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarksAsync = ref.watch(bookmarkNotifierProvider);
    final isBookmarked =
        bookmarksAsync.whenOrNull(
          data: (bookmarks) => bookmarks.any(
            (b) => b.surahId == verse.surahId && b.ayahId == verse.ayahId,
          ),
        ) ??
        false;
    final arabicFont = ref.watch(arabicFontProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _softDecoration(context,
        radius: 22,
        color: isDark ? AppColors.surfaceDark : const Color(0xFFFFFAEF),
        shadowColor: isDark
            ? Colors.black.withValues(alpha: 0.2)
            : _gold(context).withValues(alpha: 0.12),
      ).copyWith(
        border: Border.all(
          color: isDark
              ? AppColors.dividerDark
              : _gold(context).withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Verse of the day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _gold(context),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _gold(context).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${verse.surahName} ${verse.verseNumber}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.textPrimaryDark : _textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: Center(
              child: Text(
                verse.arabicText,
                textAlign: TextAlign.center,
                textDirection: ui.TextDirection.rtl,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    AppTextStyles.arabicAyah(
                      fontSize: 25,
                      color: _textPrimary(context),
                      height: 1.8,
                    ).copyWith(
                      fontFamily: AppTextStyles.resolveArabicFontFamily(
                        arabicFont,
                      ),
                    ),
              ),
            ),
          ),
          Text(
            verse.translation,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: _textSecondary(context),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _VerseAction(
                icon: isBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: 'Save',
                onTap: () => ref
                    .read(bookmarkNotifierProvider.notifier)
                    .toggleBookmark(verse.surahId, verse.ayahId),
              ),
              const SizedBox(width: 10),
              _VerseAction(
                icon: Icons.ios_share_rounded,
                label: 'Share',
                onTap: () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        '${verse.arabicText}\n\n${verse.translation}\n- ${verse.surahName} ${verse.verseNumber}',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VerseAction extends StatelessWidget {
  const _VerseAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.backgroundDark2 : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        splashColor: _gold(context).withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: _gold(context)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyVerseLoading extends StatelessWidget {
  const _DailyVerseLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 210,
        child: Center(
          child: CircularProgressIndicator(color: _green, strokeWidth: 2.4),
        ),
      ),
    );
  }
}

class _DailyVerseError extends StatelessWidget {
  const _DailyVerseError();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 110,
        alignment: Alignment.center,
        decoration: _softDecoration(context, radius: 20),
        child: Text(
          'Failed to load daily verse',
          style: TextStyle(color: _textSecondary(context)),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.item,
    required this.visual,
    required this.onTap,
  });

  final _ExploreItem item;
  final _ExploreVisual visual;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isGradient = item.gradient != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pastelInDark = isGradient && isDark;
    final isTall = visual == _ExploreVisual.tall;
    final isWide = visual == _ExploreVisual.wide;
    final backgroundGradient = isGradient
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: item.gradient!,
          )
        : null;
    final watermark = pastelInDark
        ? const Color(0xFF0F172A)
        : (isGradient ? Colors.white : _green);

    return _PressableScale(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(isWide ? 14 : 16),
        decoration: _softDecoration(context,
          radius: 22,
          color: isGradient ? null : _card(context),
          gradient: backgroundGradient,
          shadowColor: isGradient
              ? item.gradient!.last.withValues(alpha: 0.20)
              : Colors.black.withValues(alpha: 0.05),
        ),
        child: Stack(
          children: [
            Positioned(
              right: isWide ? 24 : -10,
              top: isWide ? 12 : null,
              bottom: isWide ? null : (isTall ? 46 : 70),
              child: Icon(
                item.icon,
                size: isTall ? 82 : (isWide ? 62 : 48),
                color: watermark.withValues(
                  alpha: isTall ? 0.18 : (pastelInDark ? 0.10 : 0.09),
                ),
              ),
            ),
            if (isGradient)
              Positioned(
                right: -14,
                bottom: -14,
                child: Icon(
                  item.icon,
                  size: item.type == _ExploreCardType.large ? 98 : 68,
                  color: watermark.withValues(alpha: pastelInDark ? 0.12 : 0.28),
                ),
              ),
            if (isWide)
              Row(
                children: [
                  _FeatureIcon(
                    icon: item.icon,
                    tinted: true,
                    size: 46,
                    pastelInDark: pastelInDark,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _FeatureCopy(
                      item: item,
                      visual: visual,
                      pastelGradientInDark: pastelInDark,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: _exploreSubtitleOnTile(
                      context,
                      pastelGradientInDark: pastelInDark,
                    ),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FeatureIcon(
                    icon: item.icon,
                    tinted: isGradient,
                    size: isTall ? 46 : 42,
                    pastelInDark: pastelInDark,
                  ),
                  const Spacer(),
                  _FeatureCopy(
                    item: item,
                    visual: visual,
                    pastelGradientInDark: pastelInDark,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _FeatureIcon extends StatelessWidget {
  const _FeatureIcon({
    required this.icon,
    required this.tinted,
    this.size = 48,
    this.pastelInDark = false,
  });

  final IconData icon;
  final bool tinted;
  final double size;
  final bool pastelInDark;

  @override
  Widget build(BuildContext context) {
    final bubble = tinted
        ? (pastelInDark
            ? Colors.white.withValues(alpha: 0.88)
            : Colors.white.withValues(alpha: 0.62))
        : _bg(context);
    final iconCol = pastelInDark ? const Color(0xFF14532D) : _green;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bubble,
        borderRadius: BorderRadius.circular(18),
        border: pastelInDark
            ? Border.all(color: const Color(0xFF0F172A).withValues(alpha: 0.08))
            : null,
      ),
      child: Icon(icon, color: iconCol, size: size * 0.48),
    );
  }
}

class _FeatureCopy extends StatelessWidget {
  const _FeatureCopy({
    required this.item,
    required this.visual,
    this.pastelGradientInDark = false,
  });

  final _ExploreItem item;
  final _ExploreVisual visual;
  final bool pastelGradientInDark;

  @override
  Widget build(BuildContext context) {
    final isWide = visual == _ExploreVisual.wide;
    final isTall = visual == _ExploreVisual.tall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.title,
          maxLines: isWide ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isTall ? 18 : (isWide ? 16 : 16),
            fontWeight: FontWeight.w800,
            color: _exploreTitleOnTile(
              context,
              pastelGradientInDark: pastelGradientInDark,
            ),
            height: 1.08,
            letterSpacing: -0.35,
          ),
        ),
        SizedBox(height: isWide ? 4 : 6),
        Text(
          item.subtitle,
          maxLines: isWide ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isTall ? 12 : 11,
            height: 1.22,
            fontWeight: FontWeight.w600,
            color: _exploreSubtitleOnTile(
              context,
              pastelGradientInDark: pastelGradientInDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _card(context),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        splashColor: _green.withValues(alpha: 0.08),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _border(context)),
          ),
          child: Icon(icon, size: 20, color: _textPrimary(context)),
        ),
      ),
    );
  }
}

class _NotificationBell extends StatefulWidget {
  const _NotificationBell({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell> {
  final _service = NotificationService();
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    try {
      final result = await _service.fetchNotifications();
      if (mounted) setState(() => _unread = result.unreadCount);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _RoundIconButton(
          icon: Icons.notifications_none_rounded,
          onTap: () async {
            widget.onTap();
            await Future<void>.delayed(const Duration(milliseconds: 500));
            _loadCount();
          },
        ),
        if (_unread > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: _green,
                shape: BoxShape.circle,
              ),
              child: Text(
                _unread > 9 ? '9+' : '$_unread',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PressableScale extends StatefulWidget {
  const _PressableScale({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<_PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 130),
          child: widget.child,
        ),
      ),
    );
  }
}

BoxDecoration _softDecoration(BuildContext context, {
  double radius = AppRadius.large,
  Color? color,
  LinearGradient? gradient,
  Color? shadowColor,
}) {
  return BoxDecoration(
    color: gradient == null ? color ?? _card(context) : null,
    gradient: gradient,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: _border(context)),
    boxShadow: [
      BoxShadow(
        color: shadowColor ?? Colors.black.withValues(alpha: 0.055),
        blurRadius: 22,
        offset: const Offset(0, 10),
        spreadRadius: -8,
      ),
    ],
  );
}

String _formatPrayerTime(String time24) {
  final parts = time24.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final isPm = hour >= 12;
  final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
  final m = minute.toString().padLeft(2, '0');
  return '$h:$m ${isPm ? 'PM' : 'AM'}';
}

class _DailyVerse {
  const _DailyVerse({
    required this.arabicText,
    required this.translation,
    required this.surahName,
    required this.surahId,
    required this.ayahId,
    required this.verseNumber,
  });

  final String arabicText;
  final String translation;
  final String surahName;
  final int surahId;
  final int ayahId;
  final int verseNumber;
}

enum _ExploreCategory {
  all('All'),
  islamic('Islamic'),
  rituals('Rituals'),
  learning('Learning');

  const _ExploreCategory(this.label);
  final String label;
}

enum _ExploreCardType { large, smallGradient, medium, wide, compact }

enum _ExploreVisual { tall, square, wide }

class _ExploreItem {
  const _ExploreItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.category,
    required this.type,
    this.gradient,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final _ExploreCategory category;
  final _ExploreCardType type;
  final List<Color>? gradient;
}
