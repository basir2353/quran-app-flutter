import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:quran_app/features/donation/domain/sadaqa_recipient_group.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/donation/presentation/providers/sadaqa_recipient_groups_provider.dart';

/// Home → Sadaqa: amounts, custom input, recurring frequency, distribution method, then org list.
class SadaqaGiveScreen extends ConsumerStatefulWidget {
  const SadaqaGiveScreen({super.key});

  @override
  ConsumerState<SadaqaGiveScreen> createState() => _SadaqaGiveScreenState();
}

class _SadaqaGiveScreenState extends ConsumerState<SadaqaGiveScreen> {
  static const List<double> _gridAmounts = [1, 5, 10, 25, 50, 100];

  final _customAmountController = TextEditingController();
  final _amountPerDayController = TextEditingController(text: '5');
  final _numberOfDaysController = TextEditingController(text: '10');

  bool _isRecurring = true;
  double? _quickSelection = 5;

  /// `daily` | `weekly` | `monthly`
  String _recurringFrequency = 'monthly';

  /// `instant` | `dailySpread` | `weeklySpread`
  String _distribution = 'instant';

  bool _sadaqaNavInFlight = false;

  /// When [sadaqaRecipientGroupsProvider] is non-empty, user can pick a saved set.
  bool _useSavedGroupUi = false;
  String? _selectedSavedGroupId;

  BoxDecoration _cardDecoration(BuildContext context, {bool selected = false}) {
    final primary = context.primaryColor;
    return BoxDecoration(
      color: context.surfaceColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: selected
            ? primary.withValues(alpha: 0.85)
            : context.dividerColor.withValues(alpha: 0.45),
        width: selected ? 2 : 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: context.isDark ? 0.22 : 0.05),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  TextStyle _pageTitleStyle(BuildContext context, Color heading) {
    final base =
        Theme.of(context).textTheme.headlineSmall ??
        TextStyle(fontSize: 24, fontWeight: FontWeight.w700);
    return base.copyWith(
      color: heading,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      height: 1.2,
    );
  }

  TextStyle _sectionTitleStyle(BuildContext context, Color heading) {
    final base = Theme.of(context).textTheme.titleMedium;
    return (base ?? const TextStyle(fontSize: 17)).copyWith(
      color: heading,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.2,
      height: 1.25,
    );
  }

  Widget _segmentedRecipientSource({
    required BuildContext context,
    required bool savedSelected,
    required Color heading,
    required Color muted,
    required Color accent,
    required VoidCallback onSelectSaved,
    required VoidCallback onSelectList,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: heading.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: heading.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onSelectSaved,
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: savedSelected
                        ? context.surfaceColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: savedSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.07),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                    border: Border.all(
                      color: savedSelected
                          ? accent.withValues(alpha: 0.35)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.bookmark_added_rounded,
                        size: 18,
                        color: savedSelected ? accent : muted,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Saved group',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: savedSelected ? accent : heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onSelectList,
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: !savedSelected
                        ? context.surfaceColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: !savedSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.07),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                    border: Border.all(
                      color: !savedSelected
                          ? accent.withValues(alpha: 0.35)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.list_alt_rounded,
                        size: 18,
                        color: !savedSelected ? accent : muted,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Choose from list',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: !savedSelected ? accent : heading,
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
    );
  }

  Widget _groupActionButton({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    required Color heading,
    bool destructive = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: destructive
            ? const Color(0xFFE53935).withValues(alpha: 0.12)
            : heading.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 22,
              color: destructive
                  ? const Color(0xFFC62828)
                  : heading.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }

  /// Full-width option: selected = filled primary, white text (app theme).
  BoxDecoration _optionTileDecoration(BuildContext context, bool selected) {
    final primary = context.primaryColor;
    return BoxDecoration(
      color: selected ? primary : context.surfaceColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: selected ? primary : context.dividerColor.withValues(alpha: 0.6),
        width: selected ? 2 : 1,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    final a = _quickSelection;
    if (a != null && a > 0) {
      _customAmountController.text = a == a.roundToDouble()
          ? a.toStringAsFixed(0)
          : a.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _customAmountController.dispose();
    _amountPerDayController.dispose();
    _numberOfDaysController.dispose();
    super.dispose();
  }

  /// Value from the custom field only; null if empty or invalid.
  double? _parseCustomField() {
    final t = _customAmountController.text.trim();
    if (t.isEmpty) return null;
    final cleaned = t.replaceAll(RegExp(r'[^\d.]'), '');
    final v = double.tryParse(cleaned);
    if (v == null || v <= 0) return null;
    return v;
  }

  bool _quickAmountTileSelected(double a) {
    final parsed = _parseCustomField();
    if (parsed != null) {
      return (parsed - a).abs() < 0.0001;
    }
    return _quickSelection == a;
  }

  double? _parseEffectiveAmount() {
    final custom = _customAmountController.text.trim();
    if (custom.isNotEmpty) {
      final cleaned = custom.replaceAll(RegExp(r'[^\d.]'), '');
      final v = double.tryParse(cleaned);
      if (v != null && v > 0) return v;
    }
    return _quickSelection;
  }

  void _onQuickTap(double a) {
    setState(() {
      _quickSelection = a;
      _customAmountController.text = a == a.roundToDouble()
          ? a.toStringAsFixed(0)
          : a.toStringAsFixed(2);
    });
  }

  static Map<String, dynamic> _sadaqaPaymentExtra() => <String, dynamic>{
    'sadaqaStandalone': true,
    'organizationId': '',
    'organizationName': 'Sadaqa',
    'category': '',
  };

  /// Recurring donations are recorded for one beneficiary; keep the first selected.
  List<Map<String, dynamic>> _coerceRecipientsForRecurring(
    List<Map<String, dynamic>> selected,
  ) {
    if (!_isRecurring || selected.length <= 1) return selected;
    return [Map<String, dynamic>.from(selected.first)];
  }

  void _showFloatingNotice(String message) {
    if (!mounted) return;
    final bottom =
        MediaQuery.of(context).padding.bottom + kBottomNavigationBarHeight + 12;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
        duration: const Duration(seconds: 3),
        content: Text(message),
      ),
    );
  }

  Future<void> _continue() async {
    if (_sadaqaNavInFlight) return;

    final recState = ref.read(sadaqaRecipientsPublicProvider);
    if (recState.isLoading) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Loading beneficiaries…')));
      return;
    }
    final recList = recState.valueOrNull?.recipients ?? [];
    var selected = ref.read(sadaqaSelectedRecipientsProvider);
    if (recList.isNotEmpty && selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open the beneficiary list and choose who to support'),
        ),
      );
      return;
    }

    if (_isRecurring && selected.length > 1) {
      final trimmed = _coerceRecipientsForRecurring(selected);
      ref.read(sadaqaSelectedRecipientsProvider.notifier).state = trimmed;
      selected = trimmed;
      _showFloatingNotice(
        'Recurring donation uses one beneficiary — continuing with the first you selected. '
        'Choose one-time to split across several people.',
      );
    }

    final amount = _parseEffectiveAmount();
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter or choose a valid amount')),
      );
      return;
    }

    if (_isRecurring && _distribution == 'dailySpread') {
      final perDay = double.tryParse(_amountPerDayController.text.trim());
      final days = int.tryParse(_numberOfDaysController.text.trim());
      if (perDay == null || perDay <= 0 || days == null || days <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Enter amount per day and number of days for daily spread',
            ),
          ),
        );
        return;
      }
      ref.read(sadaqaGiftDraftProvider.notifier).state = SadaqaGiftDraft(
        amount: amount,
        recurring: true,
        recurringFrequency: _recurringFrequency,
        distributionMethod: _distribution,
        amountPerDay: perDay,
        numberOfDays: days,
        selectedRecipients: List<Map<String, dynamic>>.from(selected),
      );
      _sadaqaNavInFlight = true;
      try {
        if (!mounted) return;
        context.push('/donation/payment', extra: _sadaqaPaymentExtra());
      } finally {
        _sadaqaNavInFlight = false;
      }
      return;
    }

    ref.read(sadaqaGiftDraftProvider.notifier).state = SadaqaGiftDraft(
      amount: amount,
      recurring: _isRecurring,
      recurringFrequency: _isRecurring ? _recurringFrequency : null,
      distributionMethod: _isRecurring ? _distribution : null,
      amountPerDay: null,
      numberOfDays: null,
      selectedRecipients: List<Map<String, dynamic>>.from(selected),
    );

    _sadaqaNavInFlight = true;
    try {
      if (!mounted) return;
      context.push('/donation/payment', extra: _sadaqaPaymentExtra());
    } finally {
      _sadaqaNavInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;

    // Single scroll area inside shell Scaffold (no nested Scaffold) so SnackBars
    // align with the bottom nav instead of a full-width strip above it.
    return Material(
      color: context.backgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                color: heading,
                onPressed: () => context.popOrGoHome(),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Make a Difference',
                    style: _pageTitleStyle(context, heading),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose how you want to give charity',
                    style:
                        Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: muted,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ) ??
                        TextStyle(
                          fontSize: 15,
                          color: muted,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 20),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: context.dividerColor.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    decoration: _cardDecoration(context),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 26,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Sadaqah Journey',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'One-time or recurring — you choose how to give.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildRecipientSummaryRow(
                    context,
                    heading: heading,
                    muted: muted,
                    accent: accent,
                  ),
                  Text(
                    'How do you want to donate?',
                    style: _sectionTitleStyle(context, heading),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => setState(() => _isRecurring = false),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 18,
                              ),
                              decoration: _cardDecoration(
                                context,
                                selected: !_isRecurring,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 26,
                                    color: !_isRecurring ? accent : muted,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'One-time',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                      color: !_isRecurring ? accent : heading,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Single gift now',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: !_isRecurring
                                          ? accent.withValues(alpha: 0.9)
                                          : muted,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() => _isRecurring = true);
                              final sel = ref.read(
                                sadaqaSelectedRecipientsProvider,
                              );
                              if (sel.length > 1) {
                                ref
                                    .read(
                                      sadaqaSelectedRecipientsProvider.notifier,
                                    )
                                    .state = [
                                  Map<String, dynamic>.from(sel.first),
                                ];
                                _showFloatingNotice(
                                  'Recurring uses one beneficiary — kept the first selected. '
                                  'Pick one-time on the left to split your gift.',
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 18,
                              ),
                              decoration: _cardDecoration(
                                context,
                                selected: _isRecurring,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.autorenew_rounded,
                                    size: 26,
                                    color: _isRecurring ? accent : muted,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Recurring',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                      color: _isRecurring ? accent : heading,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Ongoing support',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: _isRecurring
                                          ? accent.withValues(alpha: 0.9)
                                          : muted,
                                      height: 1.3,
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
                  const SizedBox(height: 28),
                  Text(
                    'Quick Amount Selection',
                    style: _sectionTitleStyle(context, heading),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Amount per donation',
                    style: TextStyle(
                      fontSize: 13,
                      color: muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.85,
                    children: _gridAmounts.map((a) {
                      final sel = _quickAmountTileSelected(a);
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _onQuickTap(a),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: context.surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: sel
                                    ? accent
                                    : context.dividerColor.withValues(
                                        alpha: 0.6,
                                      ),
                                width: sel ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              'Br ${a.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: sel ? accent : heading,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Custom Amount',
                    style: _sectionTitleStyle(context, heading),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _customAmountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: heading,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Br — enter amount',
                      hintStyle: TextStyle(color: muted.withValues(alpha: 0.7)),
                      filled: true,
                      fillColor: context.surfaceColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: context.dividerColor.withValues(alpha: 0.6),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: context.dividerColor.withValues(alpha: 0.6),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: accent, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                  if (_isRecurring) ...[
                    const SizedBox(height: 28),
                    Text(
                      'Recurring Frequency',
                      style: _sectionTitleStyle(context, heading),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'How often do you want to donate?',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 14),
                    _freqTile(
                      context,
                      title: 'Daily',
                      subtitle: 'Every day',
                      icon: Icons.schedule_rounded,
                      selected: _recurringFrequency == 'daily',
                      onTap: () =>
                          setState(() => _recurringFrequency = 'daily'),
                    ),
                    const SizedBox(height: 10),
                    _freqTile(
                      context,
                      title: 'Weekly',
                      subtitle: 'Every week',
                      icon: Icons.calendar_view_week_rounded,
                      selected: _recurringFrequency == 'weekly',
                      onTap: () =>
                          setState(() => _recurringFrequency = 'weekly'),
                    ),
                    const SizedBox(height: 10),
                    _freqTile(
                      context,
                      title: 'Monthly',
                      subtitle: 'Every month',
                      icon: Icons.calendar_month_rounded,
                      selected: _recurringFrequency == 'monthly',
                      onTap: () =>
                          setState(() => _recurringFrequency = 'monthly'),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Distribution method',
                      style: _sectionTitleStyle(context, heading),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'How should your donation be distributed?',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 14),
                    _distTile(
                      context,
                      title: 'Instant',
                      subtitle:
                          'Distribute immediately to one or more recipients',
                      icon: Icons.bolt_rounded,
                      selected: _distribution == 'instant',
                      onTap: () => setState(() => _distribution = 'instant'),
                    ),
                    const SizedBox(height: 10),
                    _distTile(
                      context,
                      title: 'Daily spread',
                      subtitle:
                          'Distribute daily to different recipients over time',
                      icon: Icons.access_time_rounded,
                      selected: _distribution == 'dailySpread',
                      onTap: () =>
                          setState(() => _distribution = 'dailySpread'),
                    ),
                    const SizedBox(height: 10),
                    _distTile(
                      context,
                      title: 'Weekly spread',
                      subtitle:
                          'Distribute weekly to multiple different recipients',
                      icon: Icons.groups_2_rounded,
                      selected: _distribution == 'weeklySpread',
                      onTap: () =>
                          setState(() => _distribution = 'weeklySpread'),
                    ),
                    if (_distribution == 'dailySpread') ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.softGold.withValues(
                            alpha: context.isDark ? 0.14 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.softGold.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Daily distribution details',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: heading,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Amount per day',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: _amountPerDayController,
                                        keyboardType: TextInputType.number,
                                        style: TextStyle(
                                          color: heading,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: context.surfaceColor,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: BorderSide(
                                              color: context.dividerColor
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Number of days',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: _numberOfDaysController,
                                        keyboardType: TextInputType.number,
                                        style: TextStyle(
                                          color: heading,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: context.surfaceColor,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: BorderSide(
                                              color: context.dividerColor
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? AppColors.surfaceDark
                          : AppColors.softGoldFaint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.isDark
                            ? AppColors.dividerDark
                            : AppColors.softGold.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How it works',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '1. Set your amount, frequency, and distribution\n'
                          '2. Complete payment — your Sadaqa is recorded separately from organisation donations',
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _sadaqaNavInFlight ? null : () => _continue(),
                      icon: _sadaqaNavInFlight
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: context.isDark
                                    ? AppColors.backgroundDark
                                    : Colors.white,
                              ),
                            )
                          : Icon(
                              _isRecurring
                                  ? Icons.add_rounded
                                  : Icons.volunteer_activism_rounded,
                              size: 22,
                            ),
                      label: Text(
                        _isRecurring ? 'Create donation plan' : 'Donate Now',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: context.isDark
                            ? AppColors.backgroundDark
                            : Colors.white,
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
    );
  }

  String _groupDetailLine(List<SadaqaRecipientGroup> groups, String id) {
    for (final g in groups) {
      if (g.id == id) {
        return '${g.recipients.length} people · split equally on one-time donations';
      }
    }
    return '';
  }

  SadaqaRecipientGroup? _groupById(
    List<SadaqaRecipientGroup> groups,
    String id,
  ) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  void _showGroupMembersSheet(
    BuildContext context, {
    required SadaqaRecipientGroup group,
    required Color heading,
    required Color muted,
  }) {
    final surface = Theme.of(context).colorScheme.surface;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.28,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return ColoredBox(
              color: surface,
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            group.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                        ),
                        Text(
                          '${group.recipients.length} members',
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: group.recipients.length,
                      itemBuilder: (_, i) {
                        final r = group.recipients[i];
                        final name =
                            (r['name'] as String?)?.trim() ?? 'Beneficiary';
                        final cat =
                            (r['categoryName'] as String?)?.trim() ?? '';
                        final loc = (r['location'] as String?)?.trim() ?? '';
                        final sub = [
                          cat,
                          loc,
                        ].where((s) => s.isNotEmpty).join(' · ');
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: heading.withValues(alpha: 0.08),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: heading,
                              ),
                            ),
                          ),
                          title: Text(
                            name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: heading,
                            ),
                          ),
                          subtitle: sub.isEmpty
                              ? null
                              : Text(
                                  sub,
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _runChangeMembersForGroup({
    required SadaqaRecipientGroup group,
    required List<Map<String, dynamic>> apiRecipients,
    required void Function(SadaqaRecipientGroup g) applySavedGroup,
  }) async {
    // Update provider first, then wait for the rebuild it triggers to complete
    // before navigating. Navigating mid-rebuild causes the _dependents.isEmpty assert.
    ref.read(sadaqaSelectedRecipientsProvider.notifier).state =
        mergeRecipientsWithApi(group.recipients, apiRecipients);
    final frame = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!frame.isCompleted) frame.complete();
    });
    await frame.future;
    if (!mounted) return;

    await context.push('/sadaqa/select-recipient');
    if (!mounted) return;

    final sel = ref.read(sadaqaSelectedRecipientsProvider);
    if (sel.isEmpty) return;

    await ref
        .read(sadaqaRecipientGroupsProvider.notifier)
        .updateGroup(group.id, recipients: sel);
    if (!mounted) return;

    final after = ref.read(sadaqaRecipientGroupsProvider);
    final updated = _groupById(after, group.id);
    // Apply saved group THEN setState — never call both inside each other.
    if (updated != null) {
      applySavedGroup(updated);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _showEditGroupDialog({
    required SadaqaRecipientGroup group,
    required List<Map<String, dynamic>> apiRecipients,
    required void Function(SadaqaRecipientGroup g) applySavedGroup,
  }) async {
    final nameCtrl = TextEditingController(text: group.name);
    String? action;
    try {
      action = await showDialog<String?>(
        context: context,
        // Pop above shell so route stack matches GoRouter; reduces overlay conflicts.
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit group'),
          content: SingleChildScrollView(
            child: TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Group name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'members'),
              child: const Text('Change members'),
            ),
            FilledButton(
              onPressed: () {
                final t = nameCtrl.text.trim();
                if (t.isEmpty) return;
                Navigator.pop(ctx, 'save|$t');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      // Let the dialog route finish tearing down before disposing — avoids
      // InheritedElement _dependents assert while TextField is still mounted.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          nameCtrl.dispose();
        });
      });
    }
    if (!mounted || action == null || action == 'cancel') return;
    if (action == 'members') {
      await _runChangeMembersForGroup(
        group: group,
        apiRecipients: apiRecipients,
        applySavedGroup: applySavedGroup,
      );
      return;
    }
    if (action.startsWith('save|')) {
      final name = action.substring(5);
      if (name == group.name) return;
      await ref
          .read(sadaqaRecipientGroupsProvider.notifier)
          .updateGroup(group.id, name: name);
      if (!mounted) return;
      final after = ref.read(sadaqaRecipientGroupsProvider);
      final updated = _groupById(after, group.id);
      // Apply saved group THEN setState — don't nest provider updates inside setState.
      if (updated != null) {
        applySavedGroup(updated);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Widget _buildRecipientSummaryRow(
    BuildContext context, {
    required Color heading,
    required Color muted,
    required Color accent,
  }) {
    final async = ref.watch(sadaqaRecipientsPublicProvider);
    final selected = ref.watch(sadaqaSelectedRecipientsProvider);
    final groups = ref.watch(sadaqaRecipientGroupsProvider);
    return async.when(
      loading: () => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            ),
            const SizedBox(width: 12),
            Text(
              'Loading beneficiaries…',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ],
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (payload) {
        final list = payload.recipients;
        if (list.isEmpty) return const SizedBox.shrink();
        final hasSelection = selected.isNotEmpty;
        final title = !hasSelection
            ? 'Choose a beneficiary'
            : selected.length == 1
            ? ((selected.first['name'] as String?)?.trim() ?? 'Beneficiary')
            : '${selected.length} beneficiaries selected';
        String subtitle = '';
        if (hasSelection) {
          if (selected.length > 1) {
            subtitle = 'Your payment will be divided equally (one-time only)';
          } else {
            final r = selected.first;
            final cat = (r['categoryName'] as String?)?.trim() ?? '';
            final cause = (r['linkedCause'] as String?)?.trim() ?? '';
            final loc = (r['location'] as String?)?.trim() ?? '';
            final parts = <String>[];
            if (cat.isNotEmpty) parts.add(cat);
            if (cause.isNotEmpty) parts.add(cause);
            if (loc.isNotEmpty) parts.add(loc);
            subtitle = parts.join(' · ');
          }
        }

        void applySavedGroup(SadaqaRecipientGroup g) {
          ref.read(sadaqaSelectedRecipientsProvider.notifier).state =
              mergeRecipientsWithApi(g.recipients, list);
        }

        final individualCard = Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('/sadaqa/select-recipient'),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: _cardDecoration(context, selected: hasSelection),
              child: Row(
                children: [
                  Icon(
                    Icons.volunteer_activism_outlined,
                    size: 26,
                    color: accent.withValues(alpha: 0.9),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        if (hasSelection && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: muted),
                ],
              ),
            ),
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Who do you want to support?',
              style: _sectionTitleStyle(context, heading),
            ),
            const SizedBox(height: 8),
            Text(
              groups.isNotEmpty
                  ? 'Use a saved group or open the list to choose beneficiaries from the admin portal.'
                  : 'Open the list to choose a beneficiary added in the admin portal.',
              style: TextStyle(
                fontSize: 13,
                color: muted,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (groups.isNotEmpty) ...[
              const SizedBox(height: 16),
              _segmentedRecipientSource(
                context: context,
                savedSelected: _useSavedGroupUi,
                heading: heading,
                muted: muted,
                accent: accent,
                onSelectSaved: () {
                  final newId = _selectedSavedGroupId ?? groups.first.id;
                  final g = groups.firstWhere((x) => x.id == newId);
                  applySavedGroup(g);
                  setState(() {
                    _useSavedGroupUi = true;
                    _selectedSavedGroupId = newId;
                  });
                },
                onSelectList: () {
                  setState(() => _useSavedGroupUi = false);
                },
              ),
            ],
            const SizedBox(height: 16),
            if (groups.isNotEmpty && _useSavedGroupUi) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: heading.withValues(alpha: 0.1)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: context.isDark ? 0.2 : 0.05,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Saved group',
                        floatingLabelBehavior: FloatingLabelBehavior.auto,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(
                          top: 4,
                          bottom: 0,
                        ),
                        border: InputBorder.none,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: muted,
                          fontSize: 13,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          dropdownColor: context.surfaceColor,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: heading.withValues(alpha: 0.55),
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                          value:
                              _selectedSavedGroupId != null &&
                                  groups.any(
                                    (g) => g.id == _selectedSavedGroupId,
                                  )
                              ? _selectedSavedGroupId
                              : groups.first.id,
                          items: groups
                              .map(
                                (g) => DropdownMenuItem(
                                  value: g.id,
                                  child: Text(
                                    g.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (id) {
                            if (id == null) return;
                            // Apply group (provider update) before setState so the
                            // two don't trigger overlapping rebuilds.
                            final g = groups.firstWhere((x) => x.id == id);
                            applySavedGroup(g);
                            setState(() => _selectedSavedGroupId = id);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _groupActionButton(
                          context: context,
                          icon: Icons.groups_outlined,
                          tooltip: 'View members',
                          heading: heading,
                          onPressed: () {
                            final sid =
                                _selectedSavedGroupId ?? groups.first.id;
                            final g = _groupById(groups, sid);
                            if (g == null) return;
                            _showGroupMembersSheet(
                              context,
                              group: g,
                              heading: heading,
                              muted: muted,
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        _groupActionButton(
                          context: context,
                          icon: Icons.edit_outlined,
                          tooltip: 'Edit group',
                          heading: heading,
                          onPressed: () async {
                            final sid =
                                _selectedSavedGroupId ?? groups.first.id;
                            final g = _groupById(groups, sid);
                            if (g == null) return;
                            await _showEditGroupDialog(
                              group: g,
                              apiRecipients: list,
                              applySavedGroup: applySavedGroup,
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        _groupActionButton(
                          context: context,
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete group',
                          heading: heading,
                          destructive: true,
                          onPressed: () async {
                            final id =
                                _selectedSavedGroupId ??
                                (groups.isNotEmpty ? groups.first.id : null);
                            if (id == null) return;
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete group?'),
                                content: const Text(
                                  'This removes the saved group from this device only.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (ok != true || !mounted) return;
                            await ref
                                .read(sadaqaRecipientGroupsProvider.notifier)
                                .removeGroup(id);
                            if (!mounted) return;
                            // Update provider state OUTSIDE setState to avoid triggering a
                            // nested rebuild that causes the _dependents.isEmpty assertion.
                            ref
                                    .read(
                                      sadaqaSelectedRecipientsProvider.notifier,
                                    )
                                    .state =
                                [];
                            setState(() => _selectedSavedGroupId = null);
                            final after = ref.read(
                              sadaqaRecipientGroupsProvider,
                            );
                            if (after.isNotEmpty) {
                              applySavedGroup(after.first);
                              setState(
                                () => _selectedSavedGroupId = after.first.id,
                              );
                            } else {
                              setState(() => _useSavedGroupUi = false);
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_selectedSavedGroupId != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _groupDetailLine(groups, _selectedSavedGroupId!),
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ] else ...[
              individualCard,
            ],
            if (hasSelection)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    ref.read(sadaqaSelectedRecipientsProvider.notifier).state =
                        [];
                    setState(() => _selectedSavedGroupId = null);
                  },
                  child: const Text('Clear selection'),
                ),
              ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _freqTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final onPrimary = context.isDark ? AppColors.backgroundDark : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: _optionTileDecoration(context, selected),
          child: Row(
            children: [
              Icon(
                icon,
                size: 26,
                color: selected ? onPrimary : accent.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: selected ? onPrimary : heading,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? onPrimary.withValues(alpha: 0.9)
                            : muted,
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

  Widget _distTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return _freqTile(
      context,
      title: title,
      subtitle: subtitle,
      icon: icon,
      selected: selected,
      onTap: onTap,
    );
  }
}
