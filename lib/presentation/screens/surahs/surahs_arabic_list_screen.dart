import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class SurahsArabicListScreen extends ConsumerStatefulWidget {
  const SurahsArabicListScreen({super.key});

  @override
  ConsumerState<SurahsArabicListScreen> createState() =>
      _SurahsArabicListScreenState();
}

class _SurahsArabicListScreenState
    extends ConsumerState<SurahsArabicListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surahsAsync = ref.watch(surahsProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            _buildSearchBar(),
            Expanded(
              child: surahsAsync.when(
                data: (surahs) {
                  final filteredSurahs = _filterSurahs(surahs);
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredSurahs.length,
                    itemBuilder: (context, index) {
                      return _buildSurahTile(filteredSurahs[index]);
                    },
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (error, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 64,
                          color: context.textSecondary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Unable to load Surahs',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please check your internet connection and try again.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => ref.invalidate(surahsProvider),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try Again'),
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
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Column(
            children: [
              Text(
                'القرآن الكريم',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppTextStyles.resolveArabicFontFamily(
                    ref.watch(arabicFontProvider),
                  ),
                  color: context.textPrimary,
                ),
              ),
              Text(
                'Arabic Only',
                style: TextStyle(fontSize: 12, color: context.textSecondary),
              ),
            ],
          ),
          IconButtonWithEffect(onTap: () {}, icon: Icons.filter_list),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.055),
            blurRadius: 24,
            offset: const Offset(0, 10),
            spreadRadius: -10,
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: context.textPrimary),
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: 'Search Surah...',
          hintStyle: TextStyle(color: context.textSecondary, fontSize: 14),
          border: InputBorder.none,
          icon: Icon(Icons.search, color: context.textSecondary),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: context.textSecondary),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                )
              : null,
        ),
      ),
    );
  }

  List<Surah> _filterSurahs(List<Surah> surahs) {
    if (_searchQuery.isEmpty) return surahs;
    return surahs.where((surah) {
      return surah.nameEnglish.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          surah.nameArabic.contains(_searchQuery) ||
          surah.id.toString().contains(_searchQuery);
    }).toList();
  }

  Widget _buildSurahTile(Surah surah) {
    return CardWithEffect(
      onTap: () => context.push('/surah-arabic/${surah.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                '${surah.id}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  surah.nameEnglish,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      surah.isMakki ? 'Makki' : 'Madani',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.textSecondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Text(
                      '${surah.ayahCount} Ayahs',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            surah.nameArabic,
            style: TextStyle(
              fontSize: 20,
              fontFamily: AppTextStyles.resolveArabicFontFamily(
                ref.watch(arabicFontProvider),
              ),
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, color: context.textSecondary),
        ],
      ),
    );
  }
}
