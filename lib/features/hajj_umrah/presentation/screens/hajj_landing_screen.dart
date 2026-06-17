import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';

import '../../data/hajj_draft_storage.dart';
import '../providers/hajj_providers.dart';

/// Hero gradients for journey type cards — muted, premium (not flat poster colors).
const LinearGradient _kHajjCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2E6B4E), Color(0xFF1A4530)],
);

const LinearGradient _kUmrahCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF4A6FA8), Color(0xFF2C4A6E)],
);

class HajjLandingScreen extends ConsumerWidget {
  const HajjLandingScreen({super.key});

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.goldDark, AppColors.goldDeep, AppColors.goldPrimary],
    stops: [0.0, 0.5, 1.0],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final draftSavedAt = ref.watch(hajjDraftSavedAtProvider);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final subtitleColor = isDark
        ? AppColors.textSecondaryDark
        : const Color(0xFF374151);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: isDark ? AppColors.backgroundDark : AppColors.bgBase,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: isDark
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.backgroundDark, AppColors.backgroundDark2],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.bgBase, AppColors.bgSurface],
                  ),
          ),
          child: ResponsiveMaxWidth(
            mode: ResponsiveMaxWidthMode.wide,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  backgroundColor: AppColors.goldDark,
                  foregroundColor: AppColors.white,
                  surfaceTintColor: Colors.transparent,
                  iconTheme: const IconThemeData(color: AppColors.white),
                  actionsIconTheme: const IconThemeData(color: AppColors.white),
                  centerTitle: false,
                  title: Text(
                    'Hajj & Umrah',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.35,
                      fontSize: 18,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(gradient: _headerGradient),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenH,
                        AppSpacing.md,
                        AppSpacing.screenH,
                        AppSpacing.lg,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sacred journey',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: AppColors.white.withValues(alpha: 0.95),
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Apply for Hajj or Umrah in a few guided steps.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.white.withValues(alpha: 0.88),
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.mosque_rounded,
                            size: 56,
                            color: AppColors.white.withValues(alpha: 0.22),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.lg,
                    AppSpacing.screenH,
                    0,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                  Text(
                    'Begin your sacred journey',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Select the type of pilgrimage you would like to apply for.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.35,
                      color: subtitleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  draftSavedAt.when(
                    data: (savedAt) {
                      if (savedAt == null) return const SizedBox.shrink();
                      final label = DateFormat(
                        'dd MMM yyyy, HH:mm',
                      ).format(savedAt);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Material(
                          color: isDark
                              ? AppColors.surfaceDark
                              : AppColors.white,
                          elevation: 0,
                          shadowColor: AppColors.goldDark.withValues(
                            alpha: 0.08,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.large,
                            ),
                            side: BorderSide(
                              color: AppColors.goldFaint.withValues(alpha: 0.9),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.edit_note_rounded,
                                      color: AppColors.goldPrimary,
                                      size: 22,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      'Draft application',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.2,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Saved $label. Continue where you left off or delete the draft.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.35,
                                    color: subtitleColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.smd),
                                Wrap(
                                  spacing: AppSpacing.smd,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => context.push(
                                        '/hajj/apply',
                                        extra: const {'resumeDraft': true},
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 20,
                                      ),
                                      label: const Text('Continue draft'),
                                    ),
                                    OutlinedButton(
                                      onPressed: () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Delete draft?'),
                                            content: const Text(
                                              'This removes your saved answers on this device. You cannot undo this.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await HajjDraftStorage.clearDraft();
                                          ref.invalidate(
                                            hajjDraftSavedAtProvider,
                                          );
                                        }
                                      },
                                      child: const Text('Delete draft'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _JourneyTypeCard(
                          type: 'Hajj',
                          icon: Icons.mosque_rounded,
                          gradient: _kHajjCardGradient,
                          description:
                              'The fifth pillar of Islam. Obligatory once in a lifetime.',
                          onTap: () => context.push(
                            '/hajj/apply',
                            extra: {'preselectedType': 'Hajj'},
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.smd),
                      Expanded(
                        child: _JourneyTypeCard(
                          type: 'Umrah',
                          icon: Icons.star_rounded,
                          gradient: _kUmrahCardGradient,
                          description:
                              'The minor pilgrimage. Can be performed any time of year.',
                          onTap: () => context.push(
                            '/hajj/apply',
                            extra: {'preselectedType': 'Umrah'},
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  Text(
                    'Manage',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  _QuickLinkRow(
                    icon: Icons.list_alt_rounded,
                    label: 'My applications',
                    subtitle: 'Track status of existing applications',
                    subtitleColor: subtitleColor,
                    onTap: () => context.push('/hajj/my-applications'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _QuickLinkRow(
                    icon: Icons.inventory_2_outlined,
                    label: 'Browse packages',
                    subtitle: 'Economy, standard & premium options',
                    subtitleColor: subtitleColor,
                    onTap: () => context.push('/hajj/packages'),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  _JourneyTimelineCard(
                    theme: theme,
                    isDark: isDark,
                    subtitleColor: subtitleColor,
                  ),
                  SizedBox(height: AppSpacing.xl + bottomPad),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JourneyTypeCard extends StatelessWidget {
  const _JourneyTypeCard({
    required this.type,
    required this.icon,
    required this.gradient,
    required this.description,
    required this.onTap,
  });

  final String type;
  final IconData icon;
  final LinearGradient gradient;
  final String description;
  final VoidCallback onTap;

  static const double _cardHeight = 218;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.xl);

    return SizedBox(
      height: _cardHeight,
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: gradient,
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.16),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    color: AppColors.white.withValues(alpha: 0.95),
                    size: 32,
                  ),
                  const SizedBox(height: AppSpacing.smd),
                  Text(
                    type,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.white.withValues(alpha: 0.82),
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: AppColors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Apply now',
                          style: TextStyle(
                            color: AppColors.white.withValues(alpha: 0.98),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.white.withValues(alpha: 0.95),
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickLinkRow extends StatelessWidget {
  const _QuickLinkRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.subtitleColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color subtitleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tileBg = isDark ? AppColors.surfaceDark : AppColors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: Ink(
          decoration: BoxDecoration(
            color: tileBg,
            borderRadius: BorderRadius.circular(AppRadius.large),
            border: Border.all(
              color: isDark
                  ? AppColors.dividerDark
                  : const Color(0xFFE5E7EB),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.goldDark.withValues(
                  alpha: isDark ? 0.2 : 0.06,
                ),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.goldPrimary.withValues(alpha: 0.22)
                        : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    border: Border.all(
                      color: isDark
                          ? AppColors.goldPrimary.withValues(alpha: 0.45)
                          : AppColors.goldPrimary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      icon,
                      color: isDark
                          ? const Color(0xFF86EFAC)
                          : AppColors.goldPrimary,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.smd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.15,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.35,
                          color: subtitleColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.goldDark.withValues(alpha: 0.65),
                  size: 28,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JourneyTimelineCard extends StatelessWidget {
  const _JourneyTimelineCard({
    required this.theme,
    required this.isDark,
    required this.subtitleColor,
  });

  final ThemeData theme;
  final bool isDark;
  final Color subtitleColor;

  static const _steps = <(String, String)>[
    ('Submitted', 'Your application is received'),
    ('Under review', 'Our team verifies your documents'),
    ('Documents verified', 'All paperwork is cleared'),
    ('Awaiting payment', 'Payment confirmation required'),
    ('Approved', 'Your application is approved'),
    ('Visa processing', 'Saudi visa being processed'),
    ('Confirmed', 'Fully confirmed — ready to travel'),
  ];

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : const Color(0xFFF9FAFB);
    final borderColor =
        isDark ? AppColors.dividerDark : const Color(0xFFE5E7EB);

    return Material(
      color: cardBg,
      elevation: 0,
      shadowColor: AppColors.goldDark.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: AppColors.goldDark.withValues(alpha: isDark ? 0.22 : 0.07),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 3,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.goldDark, AppColors.goldPrimary],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.smd,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.timeline_rounded,
                      color: AppColors.goldPrimary,
                      size: 22,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Application journey',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < _steps.length; i++)
                      _TimelineStepRow(
                        index: i,
                        label: _steps[i].$1,
                        desc: _steps[i].$2,
                        isLast: i == _steps.length - 1,
                        theme: theme,
                        isDark: isDark,
                        descColor: subtitleColor,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.index,
    required this.label,
    required this.desc,
    required this.isLast,
    required this.theme,
    required this.isDark,
    required this.descColor,
  });

  final int index;
  final String label;
  final String desc;
  final bool isLast;
  final ThemeData theme;
  final bool isDark;
  final Color descColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.goldPrimary,
                  border: Border.all(
                    color: AppColors.goldDeep,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.goldPrimary.withValues(alpha: 0.35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.white,
                      height: 1,
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 24,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(1),
                    color: AppColors.goldPrimary.withValues(alpha: 0.45),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.smd),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    desc,
                    style: theme.textTheme.bodySmall?.copyWith(
                      height: 1.4,
                      color: descColor,
                      fontWeight: FontWeight.w500,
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
}
