import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/network/auth_api_config.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_payment_success_dialog.dart';

class QuranLearningCourseCheckoutScreen extends ConsumerStatefulWidget {
  const QuranLearningCourseCheckoutScreen({
    super.key,
    required this.courseTitle,
    required this.courseSubtitle,
    required this.priceLabel,
    required this.isFree,
  });

  final String courseTitle;
  final String courseSubtitle;
  final String priceLabel;
  final bool isFree;

  @override
  ConsumerState<QuranLearningCourseCheckoutScreen> createState() =>
      _QuranLearningCourseCheckoutScreenState();
}

class _QuranLearningCourseCheckoutScreenState
    extends ConsumerState<QuranLearningCourseCheckoutScreen> {
  int _selectedPlan = 0;
  String? _selectedMethodId;
  final _nameCtrl = TextEditingController();
  final _cardCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  final _cvvCtrl = TextEditingController();

  List<Map<String, dynamic>> _paymentPlans = [];
  bool _paymentPlansLoading = true;

  static List<Map<String, dynamic>> _defaultPaymentPlans() => [
    {
      'id': 'one_time',
      'title': 'One-Time Payment',
      'subtitle': 'Pay once, access forever',
      'fractionPerInstallment': 1.0,
      'amountSuffix': '',
    },
    {
      'id': 'monthly_4',
      'title': 'Monthly',
      'subtitle': '4 monthly installments',
      'fractionPerInstallment': 0.25,
      'amountSuffix': '/mo',
    },
    {
      'id': 'quarterly_2',
      'title': 'Quarterly',
      'subtitle': '2 quarterly payments',
      'fractionPerInstallment': 0.5,
      'amountSuffix': '/qtr',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadPaymentPlans();
  }

  Future<void> _loadPaymentPlans() async {
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: AuthApiConfig.baseUrl,
          connectTimeout: const Duration(milliseconds: 7000),
          receiveTimeout: const Duration(milliseconds: 7000),
          headers: const {'Accept': 'application/json'},
        ),
      );
      final res = await dio.get<Map<String, dynamic>>(
        '/api/quran-learning/signup-settings',
      );
      final data = res.data ?? <String, dynamic>{};
      final raw = data['checkoutPaymentPlans'];
      final list = <Map<String, dynamic>>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final m = Map<String, dynamic>.from(item);
          final id = m['id']?.toString().trim() ?? '';
          final title = m['title']?.toString().trim() ?? '';
          final subtitle = m['subtitle']?.toString().trim() ?? '';
          final fracRaw = m['fractionPerInstallment'];
          final frac = fracRaw is num ? fracRaw.toDouble() : double.nan;
          if (id.isEmpty || title.isEmpty || subtitle.isEmpty) continue;
          if (!frac.isFinite || frac <= 0 || frac > 1) continue;
          list.add({
            'id': id,
            'title': title,
            'subtitle': subtitle,
            'fractionPerInstallment': frac,
            'amountSuffix': m['amountSuffix']?.toString() ?? '',
          });
        }
      }
      if (!mounted) return;
      setState(() {
        _paymentPlans = list.isNotEmpty ? list : _defaultPaymentPlans();
        _selectedPlan = _selectedPlan.clamp(0, _paymentPlans.length - 1);
        _paymentPlansLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _paymentPlans = _defaultPaymentPlans();
        _selectedPlan = 0;
        _paymentPlansLoading = false;
      });
    }
  }

  String _planAmountLabel(double courseTotal, Map<String, dynamic> plan) {
    final raw = plan['fractionPerInstallment'];
    final frac = raw is num ? raw.toDouble() : 1.0;
    final per = courseTotal > 0 ? courseTotal * frac : 0.0;
    final suffix = plan['amountSuffix']?.toString() ?? '';
    return '\$${per.toStringAsFixed(2)}$suffix';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cardCtrl.dispose();
    _expCtrl.dispose();
    _cvvCtrl.dispose();
    super.dispose();
  }

  double _parseAmount(String input) {
    final raw = input.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(raw) ?? 0;
  }

  Future<void> _completeCheckout() async {
    final amount = widget.isFree ? 0.0 : _parseAmount(widget.priceLabel);
    final methodsLoaded =
        ref.read(donationPaymentMethodsProvider).valueOrNull ??
        const <Map<String, dynamic>>[];
    final activeMethods = methodsLoaded
        .where((m) => (m['isActive'] ?? true) == true)
        .map((m) => Map<String, dynamic>.from(m))
        .toList();

    if (!widget.isFree &&
        activeMethods.isNotEmpty &&
        ((_selectedMethodId ?? '').isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a payment method.')));
      return;
    }

    final amountLabel = widget.isFree
        ? 'Free'
        : '\$${amount.toStringAsFixed(2)}';

    await showQuranLearningCoursePaymentSuccess(
      context,
      courseTitle: widget.courseTitle,
      amountFormatted: amountLabel,
      isFree: widget.isFree,
    );
    if (!mounted) return;
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final paymentMethodsAsync = ref.watch(donationPaymentMethodsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.primaryColor;
    final bg = context.backgroundColor;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.goldFaint;

    final amount = widget.isFree ? 0.0 : _parseAmount(widget.priceLabel);
    final methodsLoaded =
        paymentMethodsAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    String selectedMethodType = '';
    if ((_selectedMethodId ?? '').isNotEmpty) {
      for (final m in methodsLoaded) {
        if ((m['id']?.toString() ?? '') == _selectedMethodId) {
          selectedMethodType = (m['type']?.toString() ?? '').toLowerCase();
          break;
        }
      }
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
        title: const Text(
          'Secure Checkout',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBanner(primary: primary),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Order summary',
              border: border,
              background: cardBg,
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.mic_none_rounded,
                      color: primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.courseTitle,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.courseSubtitle,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Payment plan',
              border: border,
              background: cardBg,
              child: _paymentPlansLoading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : Column(
                      children: [
                        if (widget.isFree)
                          _PlanTile(
                            selected: true,
                            title: 'Free enrollment',
                            subtitle: 'Instant access',
                            amountLabel: 'Free',
                            onTap: () {},
                          )
                        else
                          for (var i = 0; i < _paymentPlans.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _PlanTile(
                              selected: _selectedPlan == i,
                              title:
                                  _paymentPlans[i]['title']?.toString() ??
                                  'Plan',
                              subtitle:
                                  _paymentPlans[i]['subtitle']?.toString() ??
                                  '',
                              amountLabel: _planAmountLabel(
                                amount,
                                _paymentPlans[i],
                              ),
                              onTap: () => setState(() => _selectedPlan = i),
                            ),
                          ],
                        if (!widget.isFree) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: context.textSecondary,
                                ),
                              ),
                              Text(
                                '\$${amount.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Payment method',
              border: border,
              background: cardBg,
              child: paymentMethodsAsync.when(
                data: (rows) {
                  final methods = rows
                      .where((m) => (m['isActive'] ?? true) == true)
                      .map((m) => Map<String, dynamic>.from(m))
                      .toList();
                  if (methods.isEmpty) {
                    return Text(
                      'No payment methods configured in admin portal.',
                      style: TextStyle(color: context.textSecondary),
                    );
                  }
                  if (_selectedMethodId == null ||
                      !methods.any(
                        (m) => m['id']?.toString() == _selectedMethodId,
                      )) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      setState(
                        () =>
                            _selectedMethodId = methods.first['id']?.toString(),
                      );
                    });
                  }
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.65,
                        ),
                    itemCount: methods.length,
                    itemBuilder: (context, i) {
                      final m = methods[i];
                      final name = m['name']?.toString() ?? 'Method';
                      final type = (m['type']?.toString() ?? '').toLowerCase();
                      final icon = type.contains('bank')
                          ? Icons.account_balance_rounded
                          : type.contains('mobile')
                          ? Icons.phone_android_rounded
                          : Icons.credit_card_rounded;
                      final id = m['id']?.toString() ?? name;
                      return _MethodTile(
                        selected: _selectedMethodId == id,
                        icon: icon,
                        title: name,
                        onTap: () => setState(() => _selectedMethodId = id),
                      );
                    },
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => Text(
                  'Could not load payment methods.',
                  style: TextStyle(color: context.textSecondary),
                ),
              ),
            ),
            if ((_selectedMethodId ?? '').isNotEmpty &&
                selectedMethodType.contains('card')) ...[
              const SizedBox(height: 14),
              _SectionCard(
                title: 'Card details',
                border: border,
                background: cardBg,
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Name on card',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _cardCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Card number',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _expCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Expiry date',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _cvvCtrl,
                            decoration: const InputDecoration(labelText: 'CVV'),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await _completeCheckout();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.verified_user_rounded),
                label: Text(
                  widget.isFree
                      ? 'Enroll now'
                      : 'Pay \$${amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 20 > 16 ? 16 : 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBanner extends StatelessWidget {
  const _TopBanner({required this.primary});

  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, primary.withValues(alpha: 0.88)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            'Complete Enrollment',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 36 > 20 ? 20 : 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "You're one step away from starting your journey",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.border,
    required this.background,
    required this.child,
  });

  final String title;
  final Color border;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 16 > 12 ? 12 : 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.amountLabel,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String amountLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primary : const Color(0xFFDCD8D0),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? primary : context.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              amountLabel,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primary : const Color(0xFFDCD8D0),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: selected ? primary : context.textSecondary),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 15 > 13 ? 13 : 13,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
