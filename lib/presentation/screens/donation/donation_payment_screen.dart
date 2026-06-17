import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/services/device_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import 'package:dio/dio.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Donation payment screen: amount selector, payment method image grid, dynamic fields, submit.
class DonationPaymentScreen extends ConsumerStatefulWidget {
  const DonationPaymentScreen({
    super.key,
    required this.organizationId,
    required this.organizationName,
    required this.category,
    this.organizationCampaignId,
    this.campaignId,
    this.campaignCategoryId,
    this.campaignCategoryName,
    this.sadaqaStandalone = false,
  });

  final String organizationId;
  final String organizationName;
  final String category;
  final String? organizationCampaignId;
  final String? campaignId;
  final String? campaignCategoryId;
  final String? campaignCategoryName;

  /// Sadaqa checkout: no organisation — recorded as standalone (see API metadata).
  final bool sadaqaStandalone;

  @override
  ConsumerState<DonationPaymentScreen> createState() =>
      _DonationPaymentScreenState();
}

const List<double> _presetAmounts = [5, 10, 25, 100, 150, 250];

/// Extra metadata fields when exactly one Sadaqa beneficiary is selected (legacy API shape).
Map<String, dynamic> _singleRecipientMetaExtras(SadaqaGiftDraft s) {
  if (s.selectedRecipients.length != 1) return {};
  final r = s.selectedRecipients.first;
  final m = <String, dynamic>{};
  final cat = (r['categoryName'] as String?)?.trim();
  if (cat != null && cat.isNotEmpty) m['recipientCategoryName'] = cat;
  final cause = (r['linkedCause'] as String?)?.trim();
  if (cause != null && cause.isNotEmpty) m['recipientLinkedCause'] = cause;
  final loc = (r['location'] as String?)?.trim();
  if (loc != null && loc.isNotEmpty) m['recipientLocation'] = loc;
  return m;
}

class _DonationPaymentScreenState extends ConsumerState<DonationPaymentScreen> {
  final _amountController = TextEditingController();
  bool _isAnonymous = false;
  bool _isSubmitting = false;
  String? _selectedPaymentMethodId;
  final Map<String, String> _paymentFieldValues = {};
  double? _selectedPresetAmount;
  bool _appliedSadaqaDraft = false;

  /// Kept for submit so Sadaqa metadata is sent after the draft provider is cleared.
  SadaqaGiftDraft? _sadaqaDraftSnapshot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_appliedSadaqaDraft) return;
    final draft = ref.read(sadaqaGiftDraftProvider);
    if (draft == null) return;
    _appliedSadaqaDraft = true;
    _sadaqaDraftSnapshot = draft;
    final a = draft.amount;
    _amountController.text = a == a.roundToDouble()
        ? a.toStringAsFixed(0)
        : a.toStringAsFixed(2);
    if (_presetAmounts.contains(a)) {
      _selectedPresetAmount = a;
    } else {
      _selectedPresetAmount = null;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(sadaqaGiftDraftProvider.notifier).state = null;
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _getFieldsForSelectedMethod(
    List<Map<String, dynamic>> methods,
  ) {
    if (_selectedPaymentMethodId == null || methods.isEmpty) return [];
    for (final m in methods) {
      if ((m['id'] as String?) == _selectedPaymentMethodId) {
        final fields = m['fields'];
        if (fields is! List) return [];
        return fields.cast<Map<String, dynamic>>();
      }
    }
    return [];
  }

  String _fieldKey(Map<String, dynamic> f) {
    final id = f['id'] as String?;
    if (id != null && id.isNotEmpty) return id;
    return f['label'] as String? ?? '';
  }

  Future<void> _submitDonation() async {
    final amountText = _amountController.text.trim();
    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }
    final methods = ref.read(donationPaymentMethodsProvider).valueOrNull ?? [];
    final fields = _getFieldsForSelectedMethod(methods);
    for (final f in fields) {
      if (f['required'] == true) {
        final key = _fieldKey(f);
        final value = (_paymentFieldValues[key] ?? '').trim();
        if (value.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Please fill in ${f['label'] ?? 'required field'}'),
            ),
          );
          return;
        }
      }
    }
    final paymentMethod = _selectedPaymentMethodId ?? 'app';
    final paymentMethodFields = _paymentFieldValues.isEmpty
        ? null
        : Map<String, String>.from(_paymentFieldValues);
    setState(() => _isSubmitting = true);
    try {
      final service = ref.read(donationServiceProvider);
      final sadaqa = _sadaqaDraftSnapshot;
      final Map<String, dynamic>? sadaqaMeta;
      final String? donationType;
      final String? recurringCycle;
      if (widget.sadaqaStandalone) {
        // Always send metadata + type so standalone Sadaqa is accepted without organisationId,
        // even if the draft provider was cleared before submit.
        donationType = (sadaqa?.recurring ?? false) ? 'recurring' : 'one-time';
        recurringCycle = (sadaqa?.recurring ?? false)
            ? (sadaqa?.recurringFrequency ?? 'monthly')
            : null;
        sadaqaMeta = <String, dynamic>{
          'source': 'sadaqa',
          'standalone': true,
          if (widget.category.isNotEmpty) 'donationCategory': widget.category,
          if (sadaqa != null && sadaqa.recurringFrequency != null)
            'recurringFrequency': sadaqa.recurringFrequency,
          if (sadaqa != null && sadaqa.distributionMethod != null)
            'distributionMethod': sadaqa.distributionMethod,
          if (sadaqa != null && sadaqa.amountPerDay != null)
            'amountPerDay': sadaqa.amountPerDay,
          if (sadaqa != null && sadaqa.numberOfDays != null)
            'numberOfDays': sadaqa.numberOfDays,
          if (sadaqa != null && sadaqa.recipientIds.length == 1)
            'recipientId': sadaqa.recipientIds.first,
          if (sadaqa != null && sadaqa.recipientIds.length > 1)
            'recipientIds': sadaqa.recipientIds,
          if (sadaqa != null &&
              sadaqa.recipientAmounts != null &&
              sadaqa.recipientAmounts!.length == sadaqa.recipientIds.length &&
              sadaqa.recipientIds.length > 1)
            'recipientAmounts': sadaqa.recipientAmounts,
          if (sadaqa != null &&
              sadaqa.selectedRecipients.isNotEmpty &&
              sadaqa.recipientIds.isNotEmpty)
            'recipientNames': sadaqa.selectedRecipients
                .map((r) => (r['name'] as String?)?.trim())
                .whereType<String>()
                .where((n) => n.isNotEmpty)
                .join(', '),
          if (sadaqa != null) ..._singleRecipientMetaExtras(sadaqa),
        };
      } else if (sadaqa != null) {
        donationType = sadaqa.recurring ? 'recurring' : 'one-time';
        recurringCycle = sadaqa.recurring
            ? (sadaqa.recurringFrequency ?? 'monthly')
            : null;
        sadaqaMeta = <String, dynamic>{
          'source': 'sadaqa',
          if (widget.category.isNotEmpty) 'donationCategory': widget.category,
          if (sadaqa.recurringFrequency != null)
            'recurringFrequency': sadaqa.recurringFrequency,
          if (sadaqa.distributionMethod != null)
            'distributionMethod': sadaqa.distributionMethod,
          if (sadaqa.amountPerDay != null) 'amountPerDay': sadaqa.amountPerDay,
          if (sadaqa.numberOfDays != null) 'numberOfDays': sadaqa.numberOfDays,
          if (sadaqa.recipientIds.length == 1)
            'recipientId': sadaqa.recipientIds.first,
          if (sadaqa.recipientIds.length > 1)
            'recipientIds': sadaqa.recipientIds,
          if (sadaqa.recipientAmounts != null &&
              sadaqa.recipientAmounts!.length == sadaqa.recipientIds.length &&
              sadaqa.recipientIds.length > 1)
            'recipientAmounts': sadaqa.recipientAmounts,
          if (sadaqa.selectedRecipients.isNotEmpty &&
              sadaqa.recipientIds.isNotEmpty)
            'recipientNames': sadaqa.selectedRecipients
                .map((r) => (r['name'] as String?)?.trim())
                .whereType<String>()
                .where((n) => n.isNotEmpty)
                .join(', '),
          ..._singleRecipientMetaExtras(sadaqa),
        };
      } else {
        sadaqaMeta = null;
        donationType = null;
        recurringCycle = null;
      }
      await service.submitDonation(
        organizationId: widget.sadaqaStandalone
            ? null
            : (widget.campaignId != null ? '' : widget.organizationId),
        amount: amount,
        isAnonymous: _isAnonymous,
        paymentMethod: paymentMethod,
        paymentMethodFields: paymentMethodFields,
        organizationCampaignId: widget.organizationCampaignId,
        campaignId: widget.campaignId,
        campaignCategoryId: widget.campaignCategoryId,
        type: donationType,
        recurringCycle: recurringCycle,
        metadata: sadaqaMeta,
      );
      if (!widget.sadaqaStandalone) {
        ref.invalidate(donationOrganizationsProvider);
        ref.invalidate(
          donationOrganizationsByCategoryProvider(widget.category),
        );
        ref.invalidate(donationOrganizationProvider(widget.organizationId));
        if (widget.organizationCampaignId != null &&
            widget.organizationCampaignId!.isNotEmpty) {
          ref.invalidate(
            donationCampaignsForOrganizationProvider(widget.organizationId),
          );
        }
      }
      if (mounted) {
        final successRecipient = widget.sadaqaStandalone
            ? (_sadaqaDraftSnapshot != null &&
                      _sadaqaDraftSnapshot!.selectedRecipients.isNotEmpty
                  ? (_sadaqaDraftSnapshot!.selectedRecipients.length == 1
                        ? _sadaqaDraftSnapshot!.displayRecipientLabel
                        : '${_sadaqaDraftSnapshot!.selectedRecipients.length} recipients')
                  : 'Sadaqa')
            : (widget.organizationName.isNotEmpty
                  ? widget.organizationName
                  : (widget.campaignCategoryName ?? 'this cause'));
        sl<DeviceNotificationService>().showDonationSuccess(
          amount: amount,
          recipientName: successRecipient,
          currency: 'Br ',
        );
        final sadaqa = _sadaqaDraftSnapshot;
        final recurring = sadaqa?.recurring == true;
        final scheduleSummary = sadaqa != null
            ? _recurringScheduleSummary(sadaqa)
            : null;
        context.go(
          '/donation/success',
          extra: {
            'amount': amount,
            'currency': 'ETB',
            'recipientName': successRecipient,
            'sadaqaRecurring': recurring,
            if (scheduleSummary != null && scheduleSummary.isNotEmpty)
              'recurringSchedule': scheduleSummary,
            if (widget.sadaqaStandalone &&
                sadaqa != null &&
                sadaqa.selectedRecipients.isNotEmpty)
              'sadaqaGroupSaveRecipients': sadaqa.selectedRecipients
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(),
          },
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(dioErrorMessage(e))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _freqLabel(String? f) {
    switch (f) {
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      default:
        return 'Monthly';
    }
  }

  String _distLabel(SadaqaGiftDraft s) {
    switch (s.distributionMethod) {
      case 'dailySpread':
        final a = s.amountPerDay;
        final d = s.numberOfDays;
        if (a != null && d != null) {
          return 'Daily spread (Br $a/day × $d days)';
        }
        return 'Daily spread';
      case 'weeklySpread':
        return 'Weekly spread';
      case 'instant':
      default:
        return 'First payment now';
    }
  }

  String? _recurringScheduleSummary(SadaqaGiftDraft s) {
    if (!s.recurring) return null;
    return '${_freqLabel(s.recurringFrequency)} · ${_distLabel(s)}';
  }

  Widget _buildSadaqaRecipientBanner(BuildContext context) {
    final d = _sadaqaDraftSnapshot;
    if (d == null || d.selectedRecipients.isEmpty) {
      return const SizedBox.shrink();
    }
    final name = d.displayRecipientLabel.trim();
    if (name.isEmpty) return const SizedBox.shrink();
    final sub = d.selectedRecipients.length > 1
        ? 'Equal split · one-time payment'
        : d.primaryRecipientDetailLine;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: context.dividerColor.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.volunteer_activism_outlined,
              color: context.primaryColor,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.selectedRecipients.length > 1
                        ? 'Beneficiaries'
                        : 'Beneficiary',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: context.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sub,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSadaqaRecurringPlanBanner(BuildContext context) {
    final d = _sadaqaDraftSnapshot;
    if (d == null || !d.recurring) return const SizedBox.shrink();
    final summary = _recurringScheduleSummary(d);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: context.primaryColor.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.repeat_rounded, color: context.primaryColor, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recurring donation',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  if (summary != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      summary,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paymentMethodsAsync = ref.watch(donationPaymentMethodsProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: Text(widget.sadaqaStandalone ? 'Sadaqa' : 'Make a Donation'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.popOrGoHome(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PremiumFlowHeader(
              title: widget.sadaqaStandalone
                  ? 'Sadaqa contribution'
                  : widget.organizationName,
              subtitle: widget.sadaqaStandalone
                  ? 'Recorded separately as Sadaqa only.'
                  : (widget.category.isNotEmpty
                        ? widget.category
                        : 'Secure donation checkout'),
              icon: widget.sadaqaStandalone
                  ? Icons.auto_awesome_outlined
                  : Icons.lock_outline_rounded,
            ),
            _buildSadaqaRecipientBanner(context),
            _buildSadaqaRecurringPlanBanner(context),
            const SizedBox(height: 24),

            // ── Amount (editable for normal donation, fixed receipt for Sadaqa) ───────────
            PremiumSectionTitle(
              title: widget.sadaqaStandalone
                  ? 'Amount receipt'
                  : 'Choose amount',
              subtitle: widget.sadaqaStandalone
                  ? 'This amount comes from your Sadaqa setup.'
                  : 'Select a preset or enter a custom amount.',
            ),
            const SizedBox(height: 12),
            if (!widget.sadaqaStandalone) ...[
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.2,
                children: _presetAmounts.map((amount) {
                  final isSelected = _selectedPresetAmount == amount;
                  return Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () {
                        if (_selectedPresetAmount == amount) {
                          setState(() {
                            _selectedPresetAmount = null;
                            _amountController.clear();
                          });
                        } else {
                          setState(() {
                            _selectedPresetAmount = amount;
                            _amountController.text = amount.toStringAsFixed(
                              amount.truncateToDouble() == amount ? 0 : 2,
                            );
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? context.primaryColor.withValues(alpha: 0.10)
                              : context.surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: isSelected
                              ? Border.all(
                                  color: context.primaryColor,
                                  width: 2,
                                )
                              : Border.all(color: AppColors.goldFaint),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.035),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          formatAppMoney(amount, kAppDefaultCurrency),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? context.primaryColor
                                : context.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _amountController,
              readOnly: widget.sadaqaStandalone,
              onChanged: widget.sadaqaStandalone
                  ? null
                  : (_) => setState(() => _selectedPresetAmount = null),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: context.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: widget.sadaqaStandalone
                    ? 'Amount is fixed from your Sadaqa receipt'
                    : 'Enter custom amount',
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: Text(
                    'Br',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondary,
                    ),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 0,
                  minHeight: 0,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: context.surfaceColor,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 28),

            // ── Payment method card grid ──────────────────────────────
            const PremiumSectionTitle(
              title: 'Select payment method',
              subtitle: 'Choose a secure payment option.',
            ),
            const SizedBox(height: 14),
            paymentMethodsAsync.when(
              data: (methods) => _buildMethodGrid(context, methods),
              loading: () => _buildMethodGridShimmer(context),
              error: (_, __) => _buildMethodGrid(context, []),
            ),

            // ── Dynamic payment fields (e.g. card number, cvv) ────────
            paymentMethodsAsync.when(
              data: (methods) => _paymentFieldsSection(context, methods),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

            const SizedBox(height: 20),

            // ── Anonymous toggle ──────────────────────────────────────
            Container(
              decoration: premiumCardDecoration(radius: 18),
              child: Row(
                children: [
                  Checkbox(
                    value: _isAnonymous,
                    onChanged: (v) => setState(() => _isAnonymous = v ?? false),
                    activeColor: context.primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _isAnonymous = !_isAnonymous),
                    child: Text(
                      'Give anonymously',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // ── Donate Now button ─────────────────────────────────────
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _submitDonation,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.favorite_border_rounded, size: 22),
                label: Text(
                  _isSubmitting
                      ? 'Submitting...'
                      : widget.sadaqaStandalone
                      ? (_sadaqaDraftSnapshot?.recurring == true
                            ? 'Confirm Sadaqa plan'
                            : 'Complete Sadaqa')
                      : (_sadaqaDraftSnapshot?.recurring == true
                            ? 'Confirm plan'
                            : 'Donate Now'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: context.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ── Payment method 2-column card grid ────────────────────────────────

  Widget _buildMethodGrid(
    BuildContext context,
    List<Map<String, dynamic>> methods,
  ) {
    final list = methods.isEmpty
        ? <Map<String, dynamic>>[
            {
              'id': 'app',
              'name': 'In-app',
              'type': 'In-app',
              'logoUrl': '',
              'fields': <dynamic>[],
            },
          ]
        : methods;

    // Auto-select first method if nothing is selected yet
    if (_selectedPaymentMethodId == null && list.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedPaymentMethodId == null) {
          setState(
            () => _selectedPaymentMethodId = list.first['id'] as String?,
          );
        }
      });
    }

    // Group methods by type to show section headers
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final m in list) {
      final type = m['type'] as String? ?? 'Other';
      grouped.putIfAbsent(type, () => []).add(m);
    }

    final sections = <Widget>[];
    grouped.forEach((type, methodsInGroup) {
      if (grouped.length > 1) {
        sections.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              type,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
              ),
            ),
          ),
        );
      }
      // Build 2-column grid for this group
      final rows = <Widget>[];
      for (int i = 0; i < methodsInGroup.length; i += 2) {
        final left = methodsInGroup[i];
        final right = i + 1 < methodsInGroup.length
            ? methodsInGroup[i + 1]
            : null;
        rows.add(
          Row(
            children: [
              Expanded(child: _buildMethodCard(context, left)),
              const SizedBox(width: 12),
              Expanded(
                child: right != null
                    ? _buildMethodCard(context, right)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
        if (i + 2 < methodsInGroup.length) {
          rows.add(const SizedBox(height: 12));
        }
      }
      sections.addAll(rows);
      sections.add(const SizedBox(height: 16));
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections,
    );
  }

  Widget _buildMethodCard(BuildContext context, Map<String, dynamic> method) {
    final id = method['id'] as String? ?? '';
    final name = method['name'] as String? ?? id;
    final logoUrl = method['logoUrl'] as String? ?? '';
    final isSelected = _selectedPaymentMethodId == id;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentMethodId = id;
          _paymentFieldValues.clear();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 80,
        decoration: BoxDecoration(
          color: isSelected
              ? context.primaryColor.withValues(alpha: 0.08)
              : context.surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? context.primaryColor : AppColors.goldFaint,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isSelected ? context.primaryColor : Colors.black)
                  .withValues(alpha: isSelected ? 0.12 : 0.035),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: logoUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: logoUrl,
                  fit: BoxFit.contain,
                  placeholder: (_, __) =>
                      _methodCardFallback(context, name, isSelected),
                  errorWidget: (_, __, ___) =>
                      _methodCardFallback(context, name, isSelected),
                )
              : _methodCardFallback(context, name, isSelected),
        ),
      ),
    );
  }

  Widget _methodCardFallback(
    BuildContext context,
    String name,
    bool isSelected,
  ) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        name,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isSelected ? context.primaryColor : context.textPrimary,
        ),
      ),
    );
  }

  Widget _buildMethodGridShimmer(BuildContext context) {
    return Column(
      children: List.generate(
        2,
        (row) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: List.generate(
              2,
              (col) => Expanded(
                child: Container(
                  height: 80,
                  margin: EdgeInsets.only(left: col == 1 ? 12 : 0),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.goldFaint),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Dynamic payment fields ──────────────────────────────────────────

  Widget _paymentFieldsSection(
    BuildContext context,
    List<Map<String, dynamic>> methods,
  ) {
    final fields = _getFieldsForSelectedMethod(methods);
    if (fields.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Text(
          'Payment details',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: context.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Fill in the details for your selected payment method.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: context.textPrimary.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        // Detect card-style fields for side-by-side layout
        _buildFieldRows(context, fields),
      ],
    );
  }

  Widget _buildFieldRows(
    BuildContext context,
    List<Map<String, dynamic>> fields,
  ) {
    final widgets = <Widget>[];
    int i = 0;
    while (i < fields.length) {
      final f = fields[i];
      final label = (f['label'] as String? ?? '').toLowerCase();
      // Put expiry + cvv side by side
      final isExpiry =
          label.contains('expir') ||
          label.contains('expiry') ||
          label.contains('mm');
      if (isExpiry && i + 1 < fields.length) {
        final f2 = fields[i + 1];
        final label2 = (f2['label'] as String? ?? '').toLowerCase();
        final isCvv =
            label2.contains('cvv') ||
            label2.contains('cvc') ||
            label2.contains('security');
        if (isCvv) {
          widgets.add(
            Row(
              children: [
                Expanded(child: _fieldWidget(context, f)),
                const SizedBox(width: 12),
                Expanded(child: _fieldWidget(context, f2)),
              ],
            ),
          );
          i += 2;
          continue;
        }
      }
      widgets.add(_fieldWidget(context, f));
      i++;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets.expand((w) => [w, const SizedBox(height: 12)]).toList()
        ..removeLast(),
    );
  }

  Widget _fieldWidget(BuildContext context, Map<String, dynamic> f) {
    final key = _fieldKey(f);
    final label = f['label'] as String? ?? key;
    final type = (f['type'] as String?)?.toLowerCase() ?? 'text';
    final placeholder = f['placeholder'] as String? ?? '';
    final required = f['required'] == true;
    return TextField(
      key: ValueKey(key),
      obscureText: type == 'password',
      keyboardType: type == 'number'
          ? TextInputType.number
          : type == 'email'
          ? TextInputType.emailAddress
          : TextInputType.text,
      onChanged: (v) => setState(() => _paymentFieldValues[key] = v),
      decoration: InputDecoration(
        labelText: label + (required ? ' *' : ''),
        hintText: placeholder.isNotEmpty ? placeholder : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: context.surfaceColor,
        contentPadding: const EdgeInsets.all(18),
      ),
      style: TextStyle(color: context.textPrimary),
    );
  }
}
