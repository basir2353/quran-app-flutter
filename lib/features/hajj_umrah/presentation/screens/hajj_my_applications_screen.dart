import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import '../providers/hajj_providers.dart';
import '../widgets/hajj_flow_shell.dart';

// ─── Status configuration ─────────────────────────────────────────────────────
class _StatusInfo {
  const _StatusInfo(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

const _statusMap = <String, _StatusInfo>{
  'draft': _StatusInfo('Draft', Color(0xFF9e9e9e), Icons.edit_outlined),
  'submitted': _StatusInfo('Submitted', Color(0xFF1565c0), Icons.send_outlined),
  'review': _StatusInfo(
    'Under Review',
    Color(0xFFf57c00),
    Icons.search_outlined,
  ),
  'documents_verified': _StatusInfo(
    'Docs Verified',
    Color(0xFF0288d1),
    Icons.verified_outlined,
  ),
  'awaiting_payment': _StatusInfo(
    'Awaiting Payment',
    Color(0xFFe65100),
    Icons.payment_outlined,
  ),
  'approved': _StatusInfo(
    'Approved',
    Color(0xFF2e7d32),
    Icons.check_circle_outline,
  ),
  'visa_processing': _StatusInfo(
    'Visa Processing',
    Color(0xFF6a1b9a),
    Icons.airplane_ticket_outlined,
  ),
  'confirmed': _StatusInfo(
    'Confirmed',
    Color(0xFF00695c),
    Icons.flight_takeoff_outlined,
  ),
  'completed': _StatusInfo(
    'Completed',
    Color(0xFF1b5e20),
    Icons.emoji_events_outlined,
  ),
  'rejected': _StatusInfo('Rejected', Color(0xFFc62828), Icons.cancel_outlined),
};

_StatusInfo _statusInfo(String? status) =>
    _statusMap[status ?? ''] ??
    const _StatusInfo('Unknown', Color(0xFF9e9e9e), Icons.help_outline);

class HajjMyApplicationsScreen extends ConsumerWidget {
  const HajjMyApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(myHajjApplicationsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: HajjFlowUi.appBar(
        context,
        title: 'My applications',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(myHajjApplicationsProvider),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/hajj/apply'),
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New application'),
      ),
      body: DecoratedBox(
        decoration: HajjFlowUi.pageBackground(context),
        child: appsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 52, color: cs.error),
                  const SizedBox(height: AppSpacing.smd),
                  Text(
                    e.toString(),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: () => ref.invalidate(myHajjApplicationsProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (apps) {
            if (apps.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.mosque_rounded,
                        size: 72,
                        color: AppColors.goldPrimary.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'No applications yet',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Start your sacred journey with a new application.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      FilledButton.icon(
                        onPressed: () => context.push('/hajj/apply'),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Apply now'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.md,
                AppSpacing.screenH,
                100,
              ),
              itemCount: apps.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppSpacing.smd),
              itemBuilder: (ctx, i) => _AppCard(app: apps[i]),
            );
          },
        ),
      ),
    );
  }
}

class _AppCard extends StatelessWidget {
  const _AppCard({required this.app});
  final Map<String, dynamic> app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final si = _statusInfo(app['status'] as String?);
    final type = app['type'] as String? ?? 'Hajj';
    final appId = app['id'] as String;
    final created = app['createdAt'] != null
        ? DateFormat(
            'd MMM yyyy',
          ).format(DateTime.parse(app['createdAt'] as String))
        : '—';
    final pkgName = (app['package'] as Map?)?['name'] as String?;
    final docsCount = (app['documents'] as List?)?.length ?? 0;

    // Last status history
    final history = app['statusHistory'] as List?;
    final lastUpdate = (history?.isNotEmpty ?? false)
        ? DateFormat(
            'd MMM',
          ).format(DateTime.parse(history!.first['createdAt'] as String))
        : created;

    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/hajj/application/$appId'),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Ink(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            boxShadow: [
              BoxShadow(
                color: AppColors.goldDark.withValues(
                  alpha: isDark ? 0.22 : 0.07,
                ),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              // ── Header strip ────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: si.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppRadius.xl),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: si.color.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(si.icon, size: 18, color: si.color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$type application',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          Text(
                            'Applied: $created',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: si.color.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        si.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: si.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Body ────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _Chip(
                          icon: Icons.inventory_2_outlined,
                          label: pkgName ?? 'No package',
                        ),
                        const SizedBox(width: 8),
                        _Chip(
                          icon: Icons.attach_file,
                          label: '$docsCount doc(s)',
                        ),
                        const Spacer(),
                        Text(
                          'Updated: $lastUpdate',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    // Status mini-progress
                    const SizedBox(height: 12),
                    _StatusMiniBar(
                      status: app['status'] as String? ?? 'submitted',
                    ),
                  ],
                ),
              ),

              // ── Footer ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Text(
                      '#${appId.substring(0, 8).toUpperCase()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.push('/hajj/application/$appId'),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('View details'),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_ios_rounded, size: 12),
                        ],
                      ),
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

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.goldFaint.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.goldDark),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

const _orderedStatuses = [
  'submitted',
  'review',
  'documents_verified',
  'awaiting_payment',
  'approved',
  'visa_processing',
  'confirmed',
  'completed',
];

class _StatusMiniBar extends StatelessWidget {
  const _StatusMiniBar({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (status == 'rejected' || status == 'draft') {
      return Container(
        height: 4,
        decoration: BoxDecoration(
          color: status == 'rejected' ? Colors.red : AppColors.bgSubtle,
          borderRadius: BorderRadius.circular(2),
        ),
      );
    }
    final idx = _orderedStatuses.indexOf(status);
    final progress = idx < 0 ? 0.0 : (idx + 1) / _orderedStatuses.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: AppColors.bgSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(
              _statusInfo(status).color,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Progress',
              style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
            ),
            Text(
              '${(progress * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _statusInfo(status).color,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
