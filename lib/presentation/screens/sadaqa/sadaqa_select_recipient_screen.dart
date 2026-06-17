import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';

const double _kMonthlyGoalDefault = 150;

/// Full-screen list of portal-managed beneficiaries (from GET /sadaqa/recipients/public).
class SadaqaSelectRecipientScreen extends ConsumerStatefulWidget {
  const SadaqaSelectRecipientScreen({super.key});

  @override
  ConsumerState<SadaqaSelectRecipientScreen> createState() =>
      _SadaqaSelectRecipientScreenState();
}

class _SadaqaSelectRecipientScreenState
    extends ConsumerState<SadaqaSelectRecipientScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _compactMoney(double amount) {
    if (amount >= 1000000) {
      return 'Br ${(amount / 1000000).toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      return 'Br ${(amount / 1000).toStringAsFixed(1)}K';
    }
    return 'Br ${amount.round()}';
  }

  String _priorityLabel(Map<String, dynamic> r) {
    final cat = (r['categoryName'] as String?)?.toLowerCase() ?? '';
    final cause = (r['linkedCause'] as String?)?.toLowerCase() ?? '';
    final s = '$cat $cause';
    if (s.contains('high') || s.contains('urgent') || s.contains('critical')) {
      return 'High';
    }
    if (s.contains('low')) return 'Low';
    return 'Medium';
  }

  (Color bg, Color fg) _priorityColors(String p) {
    switch (p) {
      case 'High':
        return (const Color(0xFFFEE2E2), const Color(0xFFB91C1C));
      case 'Low':
        return (const Color(0xFFE2E8F0), const Color(0xFF475569));
      default:
        return (const Color(0xFFFFEDD5), const Color(0xFFC2410C));
    }
  }

  double _raised(Map<String, dynamic> r) {
    final v = r['raisedAmount'];
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  String _bio(Map<String, dynamic> r) {
    final notes = (r['notes'] as String?)?.trim() ?? '';
    if (notes.isNotEmpty) return notes;
    final cause = (r['linkedCause'] as String?)?.trim() ?? '';
    if (cause.isNotEmpty) return cause;
    final cat = (r['categoryName'] as String?)?.trim() ?? '';
    if (cat.isNotEmpty) {
      return 'Supported through the $cat programme.';
    }
    return 'Verified beneficiary — your Sadaqa helps directly.';
  }

  void _toggleRecipient(WidgetRef ref, Map<String, dynamic> row) {
    final id = row['id'] as String? ?? '';
    if (id.isEmpty) return;
    final cur = List<Map<String, dynamic>>.from(
      ref.read(sadaqaSelectedRecipientsProvider),
    );
    final ix = cur.indexWhere((e) => (e['id'] as String?) == id);
    if (ix >= 0) {
      cur.removeAt(ix);
    } else {
      cur.add(Map<String, dynamic>.from(row));
    }
    ref.read(sadaqaSelectedRecipientsProvider.notifier).state = cur;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.length >= 2
          ? parts.first.substring(0, 2).toUpperCase()
          : parts.first.toUpperCase();
    }
    return ('${parts.first[0]}${parts.last[0]}').toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final bg = context.backgroundColor;
    final cardSurface = context.surfaceColor;
    final onAccentFg = context.isDark ? AppColors.backgroundDark : Colors.white;
    final async = ref.watch(sadaqaRecipientsPublicProvider);
    final selectedRows = ref.watch(sadaqaSelectedRecipientsProvider);

    return Scaffold(
      backgroundColor: bg,
      floatingActionButton: async.maybeWhen(
        data: (payload) {
          if (payload.recipients.isEmpty || selectedRows.isEmpty) {
            return null;
          }
          return FloatingActionButton.extended(
            onPressed: () => context.push('/sadaqa/make-donation'),
            backgroundColor: accent,
            foregroundColor: onAccentFg,
            icon: const Icon(Icons.favorite_rounded),
            label: const Text('Continue to donate'),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          );
        },
        orElse: () => null,
      ),
      body: SafeArea(
        child: async.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: accent)),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load recipients. Check your connection and try again.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, height: 1.4),
              ),
            ),
          ),
          data: (payload) {
            final list = payload.recipients;
            if (list.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No active recipients yet. Add them under Sadaqa → Recipients in the admin portal.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, height: 1.4),
                  ),
                ),
              );
            }

            final q = _searchController.text.trim().toLowerCase();
            final filtered = q.isEmpty
                ? list
                : list.where((r) {
                    final name = (r['name'] as String?)?.toLowerCase() ?? '';
                    final loc = (r['location'] as String?)?.toLowerCase() ?? '';
                    return name.contains(q) || loc.contains(q);
                  }).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recipients',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: heading,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Connect with verified people in need',
                        style: TextStyle(
                          fontSize: 15,
                          color: muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by name or location…',
                      hintStyle: TextStyle(
                        color: muted.withValues(alpha: 0.75),
                      ),
                      prefixIcon: Icon(Icons.search_rounded, color: muted),
                      filled: true,
                      fillColor: cardSurface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: heading.withValues(alpha: 0.12),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: heading.withValues(alpha: 0.12),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: accent, width: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          icon: Icons.groups_rounded,
                          iconColor: accent,
                          value: '${payload.verifiedRecipientCount}',
                          label: 'Verified Recipients',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.favorite_rounded,
                          iconColor: AppColors.softGold,
                          value: _compactMoney(payload.totalSadaqaDonated),
                          label: 'Total Donated',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final r = filtered[index];
                      final id = r['id'] as String? ?? '';
                      final isRowSelected = selectedRows.any(
                        (e) => (e['id'] as String?) == id,
                      );
                      final name = r['name'] as String? ?? 'Recipient';
                      final loc = (r['location'] as String?)?.trim() ?? '';
                      final priority = _priorityLabel(r);
                      final (pillBg, pillFg) = _priorityColors(priority);
                      final raised = _raised(r);
                      const goal = _kMonthlyGoalDefault;
                      final pct = (raised / goal).clamp(0.0, 1.0);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isRowSelected
                                  ? accent
                                  : heading.withValues(alpha: 0.1),
                              width: isRowSelected ? 2 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => context.push(
                                    '/sadaqa/recipient-detail',
                                    extra: Map<String, dynamic>.from(r),
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(14),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      16,
                                      16,
                                      12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            CircleAvatar(
                                              radius: 28,
                                              backgroundColor: accent
                                                  .withValues(alpha: 0.15),
                                              child: Text(
                                                _initials(name),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: accent,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          name,
                                                          style: TextStyle(
                                                            fontSize: 17,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: heading,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Icon(
                                                        Icons.verified_rounded,
                                                        size: 18,
                                                        color: accent,
                                                      ),
                                                    ],
                                                  ),
                                                  if (loc.isNotEmpty) ...[
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .location_on_outlined,
                                                          size: 16,
                                                          color: muted,
                                                        ),
                                                        const SizedBox(
                                                          width: 2,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            loc,
                                                            style: TextStyle(
                                                              fontSize: 13,
                                                              color: muted,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 22,
                                                  color: muted.withValues(
                                                    alpha: 0.7,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: pillBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          20,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    priority,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: pillFg,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _bio(r),
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.45,
                                            color: heading.withValues(
                                              alpha: 0.85,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Monthly Progress',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: muted,
                                              ),
                                            ),
                                            Text(
                                              'Br ${raised.round()} / Br ${goal.round()}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: accent,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: pct,
                                            minHeight: 8,
                                            backgroundColor: heading.withValues(
                                              alpha: 0.08,
                                            ),
                                            color: accent,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Center(
                                          child: Text(
                                            '${(pct * 100).round()}% funded',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: () => _toggleRecipient(ref, r),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isRowSelected
                                          ? accent
                                          : cardSurface,
                                      foregroundColor: isRowSelected
                                          ? onAccentFg
                                          : accent,
                                      side: isRowSelected
                                          ? null
                                          : BorderSide(
                                              color: accent,
                                              width: 1.5,
                                            ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: Icon(
                                      isRowSelected
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 20,
                                    ),
                                    label: Text(
                                      isRowSelected ? 'Selected' : 'Select',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: heading.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(fontSize: 11, height: 1.2, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
