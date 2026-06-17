import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/features/donation/domain/sadaqa_recurring_plan_key.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/donation/presentation/providers/sadaqa_recurring_preferences_provider.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Sadaqa hub: payment summary, receipts, and recurring Sadaqa activity.
class SadaqaPaymentsScreen extends ConsumerWidget {
  const SadaqaPaymentsScreen({super.key});

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '0') ?? 0;
  }

  static DateTime? _parseDate(Map<String, dynamic> d) {
    final raw = d['date']?.toString();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  static String _fmtDate(Map<String, dynamic> d) {
    final dt = _parseDate(d);
    if (dt == null) return '—';
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  static String _recipientLine(Map<String, dynamic> row) {
    final meta = row['metadata'];
    if (meta is Map) {
      final names = meta['recipientNames']?.toString().trim();
      if (names != null && names.isNotEmpty) return names;
      final rid = meta['recipientId']?.toString().trim();
      if (rid != null && rid.isNotEmpty) return 'Beneficiary $rid';
      final rids = meta['recipientIds'];
      if (rids is List && rids.isNotEmpty) {
        return '${rids.length} beneficiaries';
      }
    }
    return 'Sadaqa';
  }

  static List<Map<String, dynamic>> _dedupedRecurring(
    List<Map<String, dynamic>> rows,
  ) {
    final recurring = rows.where((d) {
      final t = d['type']?.toString().toLowerCase() ?? '';
      final s = d['status']?.toString().toLowerCase() ?? '';
      if (t != 'recurring') return false;
      if (s == 'failed' || s == 'refunded' || s == 'cancelled') return false;
      return true;
    }).toList();
    recurring.sort((a, b) {
      final da = _parseDate(a);
      final db = _parseDate(b);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final d in recurring) {
      final k = sadaqaRecurringPlanKey(d);
      if (seen.contains(k)) continue;
      seen.add(k);
      out.add(d);
    }
    return out;
  }

  static void _showReceiptSheet(
    BuildContext context,
    Map<String, dynamic> row,
  ) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final amount = _toDouble(row['amount']);
    final currency = row['currency']?.toString() ?? 'ETB';
    final status = row['status']?.toString() ?? '';
    final donationId = row['donationId']?.toString() ?? '';
    final method = row['paymentMethod']?.toString() ?? '';
    final type = row['type']?.toString() ?? '';
    final cycle = row['recurringCycle']?.toString() ?? '';
    final receiptSent = row['receiptSent'] == true;
    final recipients = _recipientLine(row);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 16,
            bottom: MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Payment receipt',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 20),
                _receiptRow(
                  ctx,
                  'Amount',
                  formatAppMoney(amount, currency),
                  heading,
                  muted,
                  emphasize: true,
                ),
                _receiptRow(ctx, 'Date', _fmtDate(row), heading, muted),
                _receiptRow(
                  ctx,
                  'Reference',
                  donationId.isEmpty ? '—' : donationId,
                  heading,
                  muted,
                ),
                _receiptRow(
                  ctx,
                  'Status',
                  status.isEmpty ? '—' : status,
                  heading,
                  muted,
                ),
                _receiptRow(
                  ctx,
                  'Payment method',
                  method.isEmpty ? '—' : method,
                  heading,
                  muted,
                ),
                _receiptRow(ctx, 'Beneficiaries', recipients, heading, muted),
                if (type.isNotEmpty)
                  _receiptRow(
                    ctx,
                    'Type',
                    type + (cycle.isNotEmpty ? ' · $cycle' : ''),
                    heading,
                    muted,
                  ),
                const SizedBox(height: 12),
                Text(
                  receiptSent
                      ? 'A receipt was marked as sent for this payment.'
                      : 'Receipt email status: not recorded as sent.',
                  style: TextStyle(fontSize: 12, color: muted, height: 1.35),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keep this reference for your records.',
                  style: TextStyle(
                    fontSize: 12,
                    color: muted.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: context.isDark
                        ? Theme.of(context).colorScheme.surface
                        : Colors.white,
                  ),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _receiptRow(
    BuildContext context,
    String label,
    String value,
    Color heading,
    Color muted, {
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: emphasize ? 17 : 14,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
                color: heading,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<
    ({
      String planKey,
      Map<String, dynamic> display,
      Map<String, dynamic> source,
    })
  >
  _activeRecurringForPrefs(
    List<Map<String, dynamic>> plans,
    SadaqaRecurringPrefsState prefs,
  ) {
    final out =
        <
          ({
            String planKey,
            Map<String, dynamic> display,
            Map<String, dynamic> source,
          })
        >[];
    for (final row in plans) {
      final planKey = sadaqaRecurringPlanKey(row);
      if (prefs.cancelledKeys.contains(planKey)) continue;
      final display = Map<String, dynamic>.from(row);
      final ov = prefs.cycleOverrides[planKey];
      if (ov == 'daily' || ov == 'weekly' || ov == 'monthly') {
        display['recurringCycle'] = ov;
      }
      out.add((planKey: planKey, display: display, source: row));
    }
    return out;
  }

  static String _normalizedRecurringCycle(String? raw) {
    final s = raw?.toLowerCase().trim() ?? '';
    if (s == 'daily' || s == 'weekly' || s == 'monthly') return s;
    return '';
  }

  static Future<void> _showEditRecurringScheduleDialog(
    BuildContext context,
    WidgetRef ref,
    String planKey,
    Map<String, dynamic> sourceRow,
    SadaqaRecurringPrefsState prefs,
  ) async {
    final muted = context.textSecondary;
    final serverNorm = _normalizedRecurringCycle(
      sourceRow['recurringCycle']?.toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        var selected = _normalizedRecurringCycle(
          prefs.cycleOverrides[planKey] ??
              sourceRow['recurringCycle']?.toString(),
        );
        if (selected.isEmpty) selected = 'monthly';

        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: const Text('Edit schedule'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'This only changes how the plan appears in the app on this device. It does not change bank or card charges.',
                      style: TextStyle(
                        fontSize: 13,
                        color: muted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'daily', label: Text('Daily')),
                        ButtonSegment(value: 'weekly', label: Text('Weekly')),
                        ButtonSegment(value: 'monthly', label: Text('Monthly')),
                      ],
                      selected: {selected},
                      onSelectionChanged: (next) {
                        if (next.isNotEmpty)
                          setState(() => selected = next.first);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                if (prefs.cycleOverrides.containsKey(planKey))
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(sadaqaRecurringPreferencesProvider.notifier)
                          .clearCycleOverride(planKey);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Reset to server'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final c = selected;
                    if (c != 'daily' && c != 'weekly' && c != 'monthly') return;
                    final notifier = ref.read(
                      sadaqaRecurringPreferencesProvider.notifier,
                    );
                    if (serverNorm.isNotEmpty && c == serverNorm) {
                      await notifier.clearCycleOverride(planKey);
                    } else {
                      await notifier.setCycleOverrideLocal(planKey, c);
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> _confirmRemoveRecurringFromList(
    BuildContext context,
    WidgetRef ref,
    String planKey,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove from active recurring?'),
        content: const Text(
          'This hides the plan on this device only. To stop card charges, cancel with your bank or payment provider if needed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref
          .read(sadaqaRecurringPreferencesProvider.notifier)
          .cancelPlanLocal(planKey);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final bg = context.backgroundColor;
    final async = ref.watch(mySadaqaDonationsProvider);
    final recurringPrefs = ref.watch(sadaqaRecurringPreferencesProvider);

    return ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: heading,
                    onPressed: () => context.popOrGoHome(),
                  ),
                  Expanded(
                    child: Text(
                      'Payments',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                    color: accent,
                    strokeWidth: 2.5,
                  ),
                ),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          e.toString().replaceAll('Exception:', '').trim(),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () =>
                              ref.invalidate(mySadaqaDonationsProvider),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (rows) {
                  if (rows.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.payments_outlined,
                              size: 48,
                              color: muted.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No Sadaqa payments yet',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: heading,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Complete a Sadaqa donation to see your summary and receipts here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: muted,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final completed = rows.where((d) {
                    final s = d['status']?.toString().toLowerCase() ?? '';
                    return s == 'completed';
                  }).toList();
                  final total = completed.fold<double>(
                    0,
                    (s, d) => s + _toDouble(d['amount']),
                  );
                  final currency = completed.isNotEmpty
                      ? (completed.first['currency']?.toString() ?? 'ETB')
                      : (rows.first['currency']?.toString() ?? 'ETB');
                  final now = DateTime.now();
                  final monthStart = DateTime(now.year, now.month);
                  var monthTotal = 0.0;
                  for (final d in completed) {
                    final dt = _parseDate(d);
                    if (dt != null &&
                        !dt.isBefore(monthStart) &&
                        dt.month == now.month &&
                        dt.year == now.year) {
                      monthTotal += _toDouble(d['amount']);
                    }
                  }
                  final recurringPlans = _dedupedRecurring(rows);
                  final activeRecurringItems = _activeRecurringForPrefs(
                    recurringPlans,
                    recurringPrefs,
                  );

                  return RefreshIndicator(
                    color: accent,
                    onRefresh: () async {
                      ref.invalidate(mySadaqaDonationsProvider);
                      await ref.read(mySadaqaDonationsProvider.future);
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                      children: [
                        const PremiumFlowHeader(
                          title: 'Sadaqa payments',
                          subtitle:
                              'Review receipts, totals, and recurring activity.',
                          icon: Icons.payments_outlined,
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCard(
                                label: 'Total given',
                                value: formatAppMoney(total, currency),
                                sub: '${completed.length} completed',
                                accent: accent,
                                heading: heading,
                                muted: muted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SummaryCard(
                                label: 'This month',
                                value: formatAppMoney(monthTotal, currency),
                                sub: '${now.month}/${now.year}',
                                accent: accent,
                                heading: heading,
                                muted: muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SummaryCard(
                          label: 'All Sadaqa records',
                          value: '${rows.length}',
                          sub: 'Including pending / other statuses',
                          accent: accent,
                          heading: heading,
                          muted: muted,
                          wide: true,
                        ),
                        if (activeRecurringItems.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          const PremiumSectionTitle(
                            title: 'Active recurring',
                            subtitle:
                                'Latest activity for each recurring plan. Tap the menu to edit the schedule or remove it on this device.',
                          ),
                          const SizedBox(height: 12),
                          ...activeRecurringItems.map((item) {
                            final d = item.display;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: context.surfaceColor,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  onTap: () =>
                                      _showReceiptSheet(context, item.source),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: accent.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.autorenew_rounded,
                                            color: accent,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                formatAppMoney(
                                                  _toDouble(d['amount']),
                                                  d['currency']?.toString() ??
                                                      currency,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800,
                                                  color: heading,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                [
                                                      d['recurringCycle']
                                                          ?.toString(),
                                                      _recipientLine(d),
                                                    ]
                                                    .whereType<String>()
                                                    .where((s) => s.isNotEmpty)
                                                    .join(' · '),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: muted,
                                                  height: 1.3,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Last: ${_fmtDate(d)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: muted.withValues(
                                                    alpha: 0.9,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.receipt_long_outlined,
                                            color: muted,
                                            size: 22,
                                          ),
                                          tooltip: 'Receipt',
                                          onPressed: () => _showReceiptSheet(
                                            context,
                                            item.source,
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          icon: Icon(
                                            Icons.more_vert_rounded,
                                            color: muted,
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 40,
                                            minHeight: 40,
                                          ),
                                          onSelected: (value) async {
                                            switch (value) {
                                              case 'edit':
                                                await _showEditRecurringScheduleDialog(
                                                  context,
                                                  ref,
                                                  item.planKey,
                                                  item.source,
                                                  recurringPrefs,
                                                );
                                              case 'remove':
                                                await _confirmRemoveRecurringFromList(
                                                  context,
                                                  ref,
                                                  item.planKey,
                                                );
                                            }
                                          },
                                          itemBuilder: (ctx) => const [
                                            PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit schedule'),
                                            ),
                                            PopupMenuItem(
                                              value: 'remove',
                                              child: Text('Remove from active'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                        const SizedBox(height: 28),
                        const PremiumSectionTitle(
                          title: 'Transactions',
                          subtitle: 'Tap a row to open the receipt.',
                        ),
                        const SizedBox(height: 12),
                        ...rows.map(
                          (d) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: context.surfaceColor,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                onTap: () => _showReceiptSheet(context, d),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: heading.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              formatAppMoney(
                                                _toDouble(d['amount']),
                                                d['currency']?.toString() ??
                                                    currency,
                                              ),
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                color: heading,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _recipientLine(d),
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: muted,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _fmtDate(d),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: muted.withValues(
                                                  alpha: 0.85,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent.withValues(
                                                alpha: 0.12,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              (d['status']?.toString() ?? '—')
                                                  .toLowerCase(),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            color: muted,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
    required this.heading,
    required this.muted,
    this.wide = false,
  });

  final String label;
  final String value;
  final String sub;
  final Color accent;
  final Color heading;
  final Color muted;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.goldFaint),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: TextStyle(fontSize: 11, color: muted.withValues(alpha: 0.9)),
          ),
        ],
      ),
    );
  }
}
