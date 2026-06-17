import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/domain/entities/dua.dart';
import 'package:quran_app/presentation/providers/dua_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class DuaCategoryScreen extends ConsumerStatefulWidget {
  final int categoryId;
  final int? initialDuaId;

  const DuaCategoryScreen({
    super.key,
    required this.categoryId,
    this.initialDuaId,
  });

  @override
  ConsumerState<DuaCategoryScreen> createState() => _DuaCategoryScreenState();
}

class _DuaCategoryScreenState extends ConsumerState<DuaCategoryScreen> {
  int _currentIndex = 0;
  PageController? _pageController;

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final duasAsync = ref.watch(duasByCategoryProvider(widget.categoryId));
    final categoriesAsync = ref.watch(duaCategoriesProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: duasAsync.when(
          data: (duas) {
            if (duas.isEmpty) {
              return _buildEmptyState(context, r);
            }

            // Initialize page controller with initial dua position
            if (_pageController == null) {
              int initialPage = 0;
              if (widget.initialDuaId != null) {
                final index = duas.indexWhere(
                  (d) => d.id == widget.initialDuaId,
                );
                if (index != -1) initialPage = index;
              }
              _pageController = PageController(initialPage: initialPage);
              _currentIndex = initialPage;
            }

            final categoryName =
                categoriesAsync.whenOrNull(
                  data: (categories) {
                    final cat = categories
                        .where((c) => c.id == widget.categoryId)
                        .firstOrNull;
                    return cat?.nameEnglish;
                  },
                ) ??
                'Adhkar';

            return Column(
              children: [
                _buildHeader(context, r, categoryName, duas.length),
                _buildProgressIndicator(r, duas.length),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() {
                        _currentIndex = index;
                      });
                    },
                    itemCount: duas.length,
                    itemBuilder: (context, index) {
                      return _buildDuaCard(duas[index], r);
                    },
                  ),
                ),
                _buildBottomControls(r, duas[_currentIndex]),
              ],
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
                  onPressed: () =>
                      ref.invalidate(duasByCategoryProvider(widget.categoryId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, Responsive r) {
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
              Icons.auto_awesome,
              color: AppColors.primary,
              size: 40,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No Duas Found',
            style: TextStyle(
              fontSize: r.sp(18),
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This category is empty',
            style: TextStyle(fontSize: r.sp(14), color: context.textSecondary),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.pop(),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Go Back'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    Responsive r,
    String categoryName,
    int totalCount,
  ) {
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
                categoryName,
                style: TextStyle(
                  fontSize: r.sp(16),
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              Text(
                '${_currentIndex + 1} of $totalCount',
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
          IconButtonWithEffect(onTap: () {}, icon: Icons.settings_outlined),
        ],
      ),
    );
  }

  Widget _buildProgressIndicator(Responsive r, int totalCount) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: List.generate(totalCount, (index) {
          return Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: index <= _currentIndex
                    ? AppColors.primary
                    : context.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDuaCard(Dua dua, Responsive r) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(24),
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
            child: Column(
              children: [
                if (dua.repeatCount > 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Repeat ${dua.repeatCount}x',
                        style: TextStyle(
                          fontSize: r.sp(12),
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                if (dua.repeatCount > 1) SizedBox(height: r.hp(2)),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primary.withValues(alpha: 0.05),
                        AppColors.primaryLight.withValues(alpha: 0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.primaryLight.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    dua.arabicText,
                    style: TextStyle(
                      fontSize: r.sp(26),
                      fontFamily: AppTextStyles.resolveArabicFontFamily(
                        ref.watch(arabicFontProvider),
                      ),
                      color: context.arabicText,
                      height: 2,
                    ),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                  ),
                ),
                if (dua.transliteration != null &&
                    dua.transliteration!.isNotEmpty) ...[
                  SizedBox(height: r.hp(2)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.backgroundColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Transliteration',
                          style: TextStyle(
                            fontSize: r.sp(12),
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          dua.transliteration!,
                          style: TextStyle(
                            fontSize: r.sp(14),
                            color: context.textSecondary,
                            fontStyle: FontStyle.italic,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (dua.translation != null && dua.translation!.isNotEmpty) ...[
                  SizedBox(height: r.hp(2)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.backgroundColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Translation',
                          style: TextStyle(
                            fontSize: r.sp(12),
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          dua.translation!,
                          style: TextStyle(
                            fontSize: r.sp(14),
                            color: context.textPrimary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (dua.fadl != null && dua.fadl!.isNotEmpty) ...[
                  SizedBox(height: r.hp(2)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.star_outline,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Virtue',
                              style: TextStyle(
                                fontSize: r.sp(12),
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          dua.fadl!,
                          style: TextStyle(
                            fontSize: r.sp(13),
                            color: context.textPrimary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (dua.reference != null && dua.reference!.isNotEmpty) ...[
                  SizedBox(height: r.hp(2)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.book_outlined,
                        size: 16,
                        color: context.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          dua.reference!,
                          style: TextStyle(
                            fontSize: r.sp(12),
                            color: context.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls(Responsive r, Dua dua) {
    final isFavoriteAsync = ref.watch(isDuaFavoriteProvider(dua.id));
    final isFavorite = isFavoriteAsync.valueOrNull ?? dua.isFavorite;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: context.dividerColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildControlButton(
            icon: isFavorite ? Icons.favorite : Icons.favorite_border,
            label: 'Favorite',
            isActive: isFavorite,
            onTap: () {
              ref
                  .read(favoriteDuasNotifierProvider.notifier)
                  .toggleFavorite(dua.id);
              ref.invalidate(isDuaFavoriteProvider(dua.id));
            },
          ),
          _buildControlButton(
            icon: Icons.copy_outlined,
            label: 'Copy',
            onTap: () => _copyDua(dua),
          ),
          _buildControlButton(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () => _shareDua(dua),
          ),
        ],
      ),
    );
  }

  String _formatDuaText(Dua dua) {
    final text = StringBuffer();
    text.writeln(dua.arabicText);
    if (dua.transliteration != null && dua.transliteration!.isNotEmpty) {
      text.writeln();
      text.writeln(dua.transliteration);
    }
    if (dua.translation != null && dua.translation!.isNotEmpty) {
      text.writeln();
      text.writeln(dua.translation);
    }
    if (dua.reference != null && dua.reference!.isNotEmpty) {
      text.writeln();
      text.writeln('Reference: ${dua.reference}');
    }

    return text.toString();
  }

  void _copyDua(Dua dua) {
    final text = _formatDuaText(dua);

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dua copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareDua(Dua dua) async {
    final text = _formatDuaText(dua);
    await Share.share(text);
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return TappableButton(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : context.backgroundColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isActive ? AppColors.primary : context.dividerColor,
              ),
            ),
            child: Icon(
              icon,
              color: isActive ? Colors.red : context.textSecondary,
              size: 24,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isActive ? AppColors.primary : context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
