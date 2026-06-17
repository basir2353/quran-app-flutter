import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/domain/entities/name_item.dart';
import 'package:quran_app/presentation/providers/names_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

enum NamesScreenType { asmaUlHusna, namesOfRasul }

extension NamesScreenTypeX on NamesScreenType {
  String get title {
    switch (this) {
      case NamesScreenType.asmaUlHusna:
        return "99 Names of Allah";
      case NamesScreenType.namesOfRasul:
        return "Names of Rasool ﷺ";
    }
  }

  String get subtitle {
    switch (this) {
      case NamesScreenType.asmaUlHusna:
        return "Asma'ul Husna";
      case NamesScreenType.namesOfRasul:
        return "Names of Prophet Muhammad";
    }
  }
}

class NamesListScreen extends ConsumerWidget {
  final NamesScreenType type;

  const NamesListScreen({super.key, required this.type});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final namesAsync = type == NamesScreenType.asmaUlHusna
        ? ref.watch(asmaUlHusnaProvider)
        : ref.watch(namesOfRasulProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: namesAsync.when(
                data: (names) => _buildList(context, ref, names),
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (err, _) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Failed to load',
                        style: TextStyle(
                          fontSize: 16,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          if (type == NamesScreenType.asmaUlHusna) {
                            ref.invalidate(asmaUlHusnaProvider);
                          } else {
                            ref.invalidate(namesOfRasulProvider);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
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
            child: Column(
              children: [
                Text(
                  type.title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  type.subtitle,
                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, WidgetRef ref, List<NameItem> names) {
    final arabicFont = ref.watch(arabicFontProvider);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: names.length,
      itemBuilder: (context, index) {
        final item = names[index];
        return _NameCard(
          item: item,
          arabicFontFamily: AppTextStyles.resolveArabicFontFamily(arabicFont),
          textPrimary: context.textPrimary,
          textSecondary: context.textSecondary,
          onCopy: () => _copyName(context, item),
        );
      },
    );
  }

  void _copyName(BuildContext context, NameItem item) {
    final text = '${item.arabic}\n${item.transliteration}\n${item.meaning}';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Copied to clipboard'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _NameCard extends StatelessWidget {
  final NameItem item;
  final String arabicFontFamily;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback onCopy;

  const _NameCard({
    required this.item,
    required this.arabicFontFamily,
    required this.textPrimary,
    required this.textSecondary,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: Text(
                '${item.index}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  item.arabic,
                  style: TextStyle(
                    fontSize: 23,
                    fontFamily: arabicFontFamily,
                    color: textPrimary,
                    height: 1.45,
                  ),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  item.transliteration,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    fontStyle: FontStyle.italic,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  item.meaning,
                  style: TextStyle(
                    fontSize: 13,
                    color: textSecondary,
                    height: 1.35,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 2),
          IconButton(
            icon: Icon(Icons.copy_outlined, size: 20, color: textSecondary),
            onPressed: onCopy,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}
