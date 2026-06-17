import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/domain/entities/dua.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/providers/dua_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class DuasListScreen extends ConsumerStatefulWidget {
  const DuasListScreen({super.key});

  @override
  ConsumerState<DuasListScreen> createState() => _DuasListScreenState();
}

class _DuasListScreenState extends ConsumerState<DuasListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  IconData _getCategoryIcon(String icon) {
    switch (icon) {
      case 'sunrise':
        return Icons.wb_sunny_outlined;
      case 'sunset':
        return Icons.nights_stay_outlined;
      case 'sleep':
        return Icons.bedtime_outlined;
      case 'wakeup':
        return Icons.alarm;
      case 'prayer':
        return Icons.mosque_outlined;
      case 'afterprayer':
        return Icons.auto_awesome;
      case 'quran':
        return Icons.menu_book_outlined;
      case 'prophets':
        return Icons.people_outline;
      case 'travel':
        return Icons.flight_outlined;
      case 'food':
        return Icons.restaurant_outlined;
      case 'misc':
        return Icons.more_horiz;
      case 'forgiveness':
        return Icons.favorite_outline;
      case 'door_exit':
        return Icons.exit_to_app_outlined;
      case 'door_enter':
        return Icons.login_outlined;
      case 'wudu':
        return Icons.water_drop_outlined;
      default:
        return Icons.star_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [_buildCategoriesGrid(), _buildFavoritesList()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final canPop = context.canPop();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (canPop)
            IconButtonWithEffect(
              onTap: () => context.pop(),
              icon: Icons.arrow_back_ios_new,
            )
          else
            const SizedBox(width: 44),
          Expanded(
            child: Text(
              'Daily Duas & Adhkar',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          IconButtonWithEffect(onTap: () {}, icon: Icons.search),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.dividerColor),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(4),
        labelColor: Colors.white,
        unselectedLabelColor: context.textSecondary,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        dividerColor: Colors.transparent,
        tabs: const [
          Tab(text: 'Categories'),
          Tab(text: 'Favorites'),
        ],
      ),
    );
  }

  Widget _buildCategoriesGrid() {
    final categoriesAsync = ref.watch(duaCategoriesProvider);

    return categoriesAsync.when(
      data: (categories) {
        if (categories.isEmpty) {
          return const Center(child: Text('No categories available'));
        }
        return GridView.builder(
          padding: EdgeInsets.all(context.responsive.horizontalPadding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: context.responsive.gridCrossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            // Slightly taller cards to avoid vertical overflow
            childAspectRatio: 0.95,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            return _buildCategoryCard(categories[index]);
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (error, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Error: $error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => ref.invalidate(duaCategoriesProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard(DuaCategory category) {
    return CardWithEffect(
      onTap: () => context.push('/duas/${category.id}'),
      padding: const EdgeInsets.all(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.15),
                  AppColors.primaryLight.withValues(alpha: 0.15),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _getCategoryIcon(category.icon),
              color: AppColors.primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            category.nameEnglish,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            category.nameArabic,
            style: TextStyle(
              fontSize: 13,
              fontFamily: AppTextStyles.resolveArabicFontFamily(
                ref.watch(arabicFontProvider),
              ),
              color: AppColors.primary,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '${category.duaCount} duas',
            style: TextStyle(fontSize: 10, color: context.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildFavoritesList() {
    final favoritesAsync = ref.watch(favoriteDuasNotifierProvider);

    return favoritesAsync.when(
      data: (favorites) {
        if (favorites.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.favorite_border,
                    color: AppColors.primary,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No Favorites Yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add duas to your favorites\nfor quick access',
                  style: TextStyle(fontSize: 14, color: context.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: favorites.length,
          itemBuilder: (context, index) {
            final dua = favorites[index];
            return _buildFavoriteDuaCard(dua);
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildFavoriteDuaCard(Dua dua) {
    return CardWithEffect(
      onTap: () => context.push('/duas/${dua.categoryId}?duaId=${dua.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dua.arabicText,
                  style: TextStyle(
                    fontSize: 16,
                    fontFamily: AppTextStyles.resolveArabicFontFamily(
                      ref.watch(arabicFontProvider),
                    ),
                    color: context.textPrimary,
                    height: 1.6,
                  ),
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.favorite, color: Colors.red),
                onPressed: () {
                  ref
                      .read(favoriteDuasNotifierProvider.notifier)
                      .toggleFavorite(dua.id);
                },
              ),
            ],
          ),
          if (dua.translation != null) ...[
            const SizedBox(height: 8),
            Text(
              dua.translation!,
              style: TextStyle(fontSize: 13, color: context.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (dua.repeatCount > 1) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Repeat ${dua.repeatCount}x',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
