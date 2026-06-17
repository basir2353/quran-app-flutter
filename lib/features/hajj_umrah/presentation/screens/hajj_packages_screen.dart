import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import '../providers/hajj_providers.dart';
import '../widgets/hajj_flow_shell.dart';

class HajjPackagesScreen extends ConsumerWidget {
  const HajjPackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packagesAsync = ref.watch(hajjPackagesProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: HajjFlowUi.appBar(context, title: 'Hajj & Umrah packages'),
      body: DecoratedBox(
        decoration: HajjFlowUi.pageBackground(context),
        child: packagesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 56, color: cs.error),
                  const SizedBox(height: AppSpacing.smd),
                  Text(
                    'Failed to load packages',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton.icon(
                    onPressed: () => ref.invalidate(hajjPackagesProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (packages) {
            if (packages.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 72,
                        color: AppColors.goldPrimary.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'No packages available',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Check back later for Hajj & Umrah packages.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.35,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(hajjPackagesProvider),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.md,
                  AppSpacing.screenH,
                  AppSpacing.xl,
                ),
                itemCount: packages.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.smd),
                itemBuilder: (context, index) {
                  final pkg = packages[index];
                  final price = (pkg['price'] ?? 0).toString();
                  final hasFlight = pkg['flight'] == true;
                  return _PackageCard(
                    pkg: pkg,
                    price: price,
                    hasFlight: hasFlight,
                    onApply: () => context.push(
                      '/hajj/apply',
                      extra: {
                        'packageId': pkg['id'],
                        'packageName': pkg['name'],
                      },
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.pkg,
    required this.price,
    required this.hasFlight,
    required this.onApply,
  });

  final Map<String, dynamic> pkg;
  final String price;
  final bool hasFlight;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.white;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Ink(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.goldDark.withValues(alpha: isDark ? 0.22 : 0.07),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.goldFaint.withValues(alpha: isDark ? 0.25 : 0.9),
                    AppColors.goldFaint.withValues(alpha: isDark ? 0.12 : 0.45),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.star_rounded, size: 24, color: AppColors.goldDark),
                  const SizedBox(width: AppSpacing.smd),
                  Expanded(
                    child: Text(
                      pkg['name']?.toString() ?? 'Package',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                      ),
                    ),
                  ),
                  Text(
                    'Br $price',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.goldPrimary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 2,
              color: AppColors.goldPrimary.withValues(alpha: 0.25),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.hotel_outlined,
                    label: 'Hotel',
                    value: pkg['hotel']?.toString() ?? '—',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    icon: Icons.schedule_outlined,
                    label: 'Duration',
                    value: pkg['duration']?.toString() ?? '—',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    icon: hasFlight
                        ? Icons.flight_rounded
                        : Icons.flight_outlined,
                    label: 'Flight',
                    value: hasFlight ? 'Included' : 'Not included',
                    valueColor: hasFlight
                        ? const Color(0xFF1A6B3C)
                        : cs.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onApply,
                      child: const Text('Apply with this package'),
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
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.goldMuted),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
