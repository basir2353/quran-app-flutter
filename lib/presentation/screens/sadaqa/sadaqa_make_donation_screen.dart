import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';

const double _kMonthlyGoalDefault = 150;

/// Same cent split as backend [splitAmountsEqual] so totals stay consistent.
List<double> _splitEqualTotal(double total, int n) {
  if (n <= 0) return [];
  final cents = (total * 100).round();
  final base = cents ~/ n;
  final rem = cents - base * n;
  return List.generate(n, (i) => (base + (i < rem ? 1 : 0)) / 100.0);
}

double _round2(double x) => (x * 100).round() / 100.0;

/// Shown after choosing recipients: amount entry, per-recipient split preview, then payment.
class SadaqaMakeDonationScreen extends ConsumerStatefulWidget {
  const SadaqaMakeDonationScreen({super.key});

  @override
  ConsumerState<SadaqaMakeDonationScreen> createState() =>
      _SadaqaMakeDonationScreenState();
}

class _SadaqaMakeDonationScreenState
    extends ConsumerState<SadaqaMakeDonationScreen> {
  static const List<double> _quickTotals = [25, 50, 100];
  static const double _step = 5.0;

  /// Per-recipient amounts (same order as [sadaqaSelectedRecipientsProvider]).
  List<double> _amounts = [];
  bool _submitting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_amounts.isNotEmpty) return;
    final sel = ref.read(sadaqaSelectedRecipientsProvider);
    if (sel.isEmpty) return;
    _amounts = _splitEqualTotal(100, sel.length);
  }

  double _raised(Map<String, dynamic> r) {
    final v = r['raisedAmount'];
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  double _needsAmount(Map<String, dynamic> r) {
    final raised = _raised(r);
    return (_kMonthlyGoalDefault - raised).clamp(0.0, _kMonthlyGoalDefault);
  }

  double get _donationTotal => _amounts.fold(0.0, (a, b) => a + b);

  void _syncAmountsToSelection(List<Map<String, dynamic>> selected) {
    if (selected.length == _amounts.length) return;
    final preserve = _amounts.isEmpty
        ? 100.0
        : _amounts.fold(0.0, (a, b) => a + b);
    setState(() {
      _amounts = _splitEqualTotal(preserve, selected.length);
    });
  }

  void _bump(int index, double delta) {
    setState(() {
      final next = (_amounts[index] + delta).clamp(0.01, 1e7);
      _amounts[index] = _round2(next);
    });
  }

  void _applyQuickTotal(double total) {
    final sel = ref.read(sadaqaSelectedRecipientsProvider);
    if (sel.isEmpty) return;
    setState(() {
      _amounts = _splitEqualTotal(total, sel.length);
    });
  }

  Widget _recipientRow({
    required int index,
    required Map<String, dynamic> r,
    required Color heading,
    required Color muted,
    required Color accent,
  }) {
    final name = (r['name'] as String?)?.trim() ?? 'Recipient';
    final loc = (r['location'] as String?)?.trim() ?? '';
    final needs = _needsAmount(r);
    final amt = index < _amounts.length ? _amounts[index] : 0.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: accent.withValues(alpha: 0.15),
          child: Text(
            _initials(name),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: accent,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: heading,
                ),
              ),
              if (loc.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(loc, style: TextStyle(fontSize: 13, color: muted)),
              ],
              const SizedBox(height: 6),
              Text(
                'Needs: Br ${needs.round()}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF059669),
                ),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'Amount',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: heading.withValues(alpha: 0.08),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _bump(index, -_step),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.remove, size: 20, color: heading),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Br ${amt.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                ),
                Material(
                  color: accent.withValues(alpha: 0.15),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _bump(index, _step),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.add, size: 20, color: accent),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '±Br ${_step.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 10, color: muted),
            ),
          ],
        ),
      ],
    );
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

  Future<void> _complete() async {
    final selected = ref.read(sadaqaSelectedRecipientsProvider);
    if (selected.isEmpty) {
      context.go('/sadaqa/select-recipient');
      return;
    }
    if (_amounts.length != selected.length) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Loading amounts…')));
      return;
    }
    if (_amounts.any((a) => a <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Each recipient needs an amount greater than zero'),
        ),
      );
      return;
    }
    final total = _donationTotal;
    if (total <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a valid total')));
      return;
    }

    setState(() => _submitting = true);
    ref.read(sadaqaGiftDraftProvider.notifier).state = SadaqaGiftDraft(
      amount: _round2(total),
      recurring: false,
      selectedRecipients: List<Map<String, dynamic>>.from(selected),
      recipientAmounts: selected.length > 1
          ? List<double>.from(_amounts)
          : null,
    );

    try {
      if (!mounted) return;
      await context.push(
        '/donation/payment',
        extra: <String, dynamic>{
          'sadaqaStandalone': true,
          'organizationId': '',
          'organizationName': 'Sadaqa',
          'category': '',
        },
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final card = context.surfaceColor;
    final selected = ref.watch(sadaqaSelectedRecipientsProvider);
    final n = selected.length;

    if (selected.isNotEmpty && n != _amounts.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncAmountsToSelection(selected);
      });
    }

    if (selected.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/sadaqa/select-recipient');
      });
      return Scaffold(
        backgroundColor: context.backgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_amounts.length != n) {
      return Scaffold(
        backgroundColor: context.backgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final total = _donationTotal;

    return Material(
      color: context.backgroundColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Make Donation',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    color: heading,
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/sadaqa/select-recipient');
                      }
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionCard(
                      color: card,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Selected Recipients',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Adjust each amount with − / + (Br ${_step.toStringAsFixed(0)} per tap).',
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < selected.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 24,
                                color: heading.withValues(alpha: 0.1),
                              ),
                            _recipientRow(
                              index: i,
                              r: selected[i],
                              heading: heading,
                              muted: muted,
                              accent: accent,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      color: card,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Donation total',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Total charged (sum of amounts above):',
                            style: TextStyle(fontSize: 14, color: muted),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: heading.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              'Br ${total.toStringAsFixed(2)}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: heading,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.softGoldFaint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              n > 1
                                  ? 'Each recipient receives the amount shown in their row. The payment step uses this total.'
                                  : 'Full amount goes to this beneficiary.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.softGold,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Split evenly instead:',
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (
                                var qi = 0;
                                qi < _quickTotals.length;
                                qi++
                              ) ...[
                                if (qi > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _applyQuickTotal(_quickTotals[qi]),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      side: BorderSide(
                                        color: heading.withValues(alpha: 0.15),
                                      ),
                                      foregroundColor: heading,
                                    ),
                                    child: Text(
                                      'Br ${_quickTotals[qi].round()}',
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _complete,
                        icon: _submitting
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: context.isDark
                                      ? AppColors.backgroundDark
                                      : Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 22),
                        label: Text(
                          _submitting ? 'Opening…' : 'Complete Donation',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.goldPrimary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.goldPrimary
                              .withValues(alpha: 0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: heading.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
