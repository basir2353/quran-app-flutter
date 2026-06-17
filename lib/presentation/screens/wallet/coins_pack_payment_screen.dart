import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/elearning/lms_currency.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Checkout for a coin pack — same payment method grid + fields as [DonationPaymentScreen].
class CoinsPackPaymentScreen extends ConsumerStatefulWidget {
  const CoinsPackPaymentScreen({super.key, required this.package});

  final Map<String, dynamic> package;

  @override
  ConsumerState<CoinsPackPaymentScreen> createState() =>
      _CoinsPackPaymentScreenState();
}

class _CoinsPackPaymentScreenState
    extends ConsumerState<CoinsPackPaymentScreen> {
  bool _isAnonymous = false;
  bool _isSubmitting = false;
  String? _selectedPaymentMethodId;
  final Map<String, String> _paymentFieldValues = {};

  String get _packId => widget.package['id']?.toString() ?? '';

  String get _title => widget.package['title']?.toString() ?? 'Coin pack';

  int get _coins => (widget.package['coins'] as num?)?.toInt() ?? 0;

  double get _priceAmount {
    final n = widget.package['priceAmount'];
    if (n is num) return n.toDouble();
    return _parsePriceFromLabel(widget.package['priceLabel']?.toString() ?? '');
  }

  String get _currency =>
      (widget.package['currency']?.toString() ?? 'ETB').trim().toUpperCase();

  static double _parsePriceFromLabel(String label) {
    final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(label);
    if (m != null) return double.tryParse(m.group(1)!) ?? 0;
    return 0;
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

  Future<void> _submit() async {
    if (_packId.isEmpty) return;
    final methods = ref.read(donationPaymentMethodsProvider).valueOrNull ?? [];
    final fields = _getFieldsForSelectedMethod(methods);
    for (final f in fields) {
      if (f['required'] == true) {
        final key = _fieldKey(f);
        if ((_paymentFieldValues[key] ?? '').trim().isEmpty) {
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
      final svc = ref.read(authServiceProvider);
      await svc.submitCoinPackageCheckout(
        packageId: _packId,
        paymentMethod: paymentMethod,
        paymentMethodFields: paymentMethodFields,
        isAnonymous: _isAnonymous,
      );
      ref.invalidate(authUserProvider);
      if (!mounted) return;
      context.go(
        '/donation/success',
        extra: <String, dynamic>{
          'amount': _priceAmount,
          'currency': _currency,
          'recipientName': _title,
          'coinPurchase': true,
          'coinsAdded': _coins,
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paymentMethodsAsync = ref.watch(donationPaymentMethodsProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Pay for coins'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/coins');
            }
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PremiumFlowHeader(
              title: _title,
              subtitle:
                  '$_coins coins · ${widget.package['description'] ?? ''}',
              icon: Icons.monetization_on_outlined,
            ),
            const SizedBox(height: 20),
            const PremiumSectionTitle(title: 'Amount'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: premiumCardDecoration(
                color: context.surfaceColor,
                borderColor: AppColors.softGold.withValues(alpha: 0.25),
                radius: 18,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.monetization_on_rounded,
                    color: AppColors.softGold,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _currency == 'ETB'
                          ? formatLmsCourseFeeEt(_priceAmount)
                          : '${_currency} ${_priceAmount == _priceAmount.roundToDouble() ? _priceAmount.toInt() : _priceAmount}',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const PremiumSectionTitle(
              title: 'Select payment method',
              subtitle: 'Use the same secure methods as donations.',
            ),
            const SizedBox(height: 14),
            paymentMethodsAsync.when(
              data: (methods) => _buildMethodGrid(context, methods),
              loading: () => _buildMethodGridShimmer(context),
              error: (_, __) => _buildMethodGrid(context, []),
            ),
            paymentMethodsAsync.when(
              data: (methods) => _paymentFieldsSection(context, methods),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 20),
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
                      'Pay anonymously',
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
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.payment_rounded, size: 22),
                label: Text(
                  _isSubmitting ? 'Processing…' : 'Complete payment',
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

  Widget _buildMethodGrid(
    BuildContext context,
    List<Map<String, dynamic>> methods,
  ) {
    final list = methods.isEmpty
        ? <Map<String, dynamic>>[
            {
              'id': 'app',
              'name': 'Pay',
              'type': 'Pay',
              'logoUrl': '',
              'fields': <dynamic>[],
            },
          ]
        : methods;

    if (_selectedPaymentMethodId == null && list.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedPaymentMethodId == null) {
          setState(
            () => _selectedPaymentMethodId = list.first['id'] as String?,
          );
        }
      });
    }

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
