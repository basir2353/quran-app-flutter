import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/features/hajj_umrah/presentation/widgets/hajj_flow_shell.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/hajj_umrah/presentation/providers/hajj_providers.dart';

/// Pay for a Hajj/Umrah application when admin set status to awaiting_payment.
class HajjApplicationPaymentScreen extends ConsumerStatefulWidget {
  const HajjApplicationPaymentScreen({super.key, required this.applicationId});

  final String applicationId;

  @override
  ConsumerState<HajjApplicationPaymentScreen> createState() =>
      _HajjApplicationPaymentScreenState();
}

class _HajjApplicationPaymentScreenState
    extends ConsumerState<HajjApplicationPaymentScreen> {
  bool _submitting = false;
  String? _selectedPaymentMethodId;
  final Map<String, String> _paymentFieldValues = {};

  List<Map<String, dynamic>> _fieldsForMethod(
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

  static double? _parseMoney(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().replaceAll(',', ''));
  }

  static Map<String, dynamic>? _normalizePackageMap(dynamic p) {
    if (p == null) return null;
    if (p is Map<String, dynamic>) return p;
    if (p is Map) return Map<String, dynamic>.from(p);
    return null;
  }

  static Map<String, dynamic>? _packageFromCatalog(
    Map<String, dynamic> app,
    List<Map<String, dynamic>>? catalog,
  ) {
    if (catalog == null || catalog.isEmpty) return null;
    final id = app['packageId']?.toString();
    if (id == null || id.isEmpty) return null;
    for (final p in catalog) {
      if (p['id']?.toString() == id) return p;
    }
    return null;
  }

  /// Server [paymentPreview], embedded [package], or catalog lookup by [packageId].
  static double _totalDue(
    Map<String, dynamic> app,
    List<Map<String, dynamic>>? packageCatalog,
  ) {
    final pv = app['paymentPreview'];
    if (pv is Map) {
      final amt = _parseMoney(pv['amount']);
      if (amt != null && amt > 0) return amt;
    }
    final adminDue = _parseMoney(app['paymentAmountDue']);
    if (adminDue != null && adminDue > 0) return adminDue;
    var pkg =
        _normalizePackageMap(app['package']) ??
        _packageFromCatalog(app, packageCatalog);
    if (pkg == null) return 0;
    final unit = _parseMoney(pkg['price']) ?? 0;
    if (unit <= 0) return 0;
    final tc = app['travelerCount'];
    final n = tc is num ? tc.toInt() : int.tryParse(tc?.toString() ?? '1') ?? 1;
    return unit * n.clamp(1, 999);
  }

  /// True when we still need the package list to resolve price (packageId but no nested row yet).
  static bool _waitingForCatalog(
    Map<String, dynamic> app,
    double totalSoFar,
    AsyncValue<List<Map<String, dynamic>>> packagesAsync,
  ) {
    if (totalSoFar > 0) return false;
    if (_normalizePackageMap(app['package']) != null) return false;
    final pv = app['paymentPreview'];
    if (pv is Map && _parseMoney(pv['amount']) != null) return false;
    final ad = _parseMoney(app['paymentAmountDue']);
    if (ad != null && ad > 0) return false;
    final pid = app['packageId']?.toString();
    if (pid == null || pid.isEmpty) return false;
    return packagesAsync.isLoading;
  }

  Future<void> _pay(Map<String, dynamic> app) async {
    var methods = ref.read(donationPaymentMethodsProvider).valueOrNull ?? [];
    if (methods.isEmpty) methods = _fallbackPaymentMethods;
    final fields = _fieldsForMethod(methods);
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

    setState(() => _submitting = true);
    try {
      final svc = ref.read(hajjServiceProvider);
      await svc.submitApplicationPayment(
        applicationId: widget.applicationId,
        paymentMethod: paymentMethod,
        paymentMethodFields: paymentMethodFields,
      );
      ref.invalidate(hajjApplicationDetailProvider(widget.applicationId));
      ref.invalidate(myHajjApplicationsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment recorded. Your application is now approved.'),
          backgroundColor: AppColors.goldPrimary,
        ),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static const List<Map<String, dynamic>> _fallbackPaymentMethods = [
    {
      'id': 'app',
      'name': 'Pay in app',
      'logoUrl': null,
      'fields': <Map<String, dynamic>>[],
    },
  ];

  Map<String, dynamic>? _preview(Map<String, dynamic> app) {
    final pv = app['paymentPreview'];
    if (pv is Map<String, dynamic>) return pv;
    if (pv is Map) return Map<String, dynamic>.from(pv);
    return null;
  }

  String _packageTitle(
    Map<String, dynamic> app,
    List<Map<String, dynamic>>? catalog,
  ) {
    final embedded = _normalizePackageMap(app['package']);
    if (embedded?['name'] != null) return embedded!['name'].toString();
    final fromCat = _packageFromCatalog(app, catalog);
    if (fromCat?['name'] != null) return fromCat!['name'].toString();
    return 'Hajj package';
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(
      hajjApplicationDetailProvider(widget.applicationId),
    );
    final methodsAsync = ref.watch(donationPaymentMethodsProvider);
    final packagesAsync = ref.watch(hajjPackagesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: HajjFlowUi.appBar(context, title: 'Pay for application'),
      body: DecoratedBox(
        decoration: HajjFlowUi.pageBackground(context),
        child: detailAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(e.toString(), textAlign: TextAlign.center),
            ),
          ),
          data: (app) {
            final status = app['status'] as String? ?? '';
            if (status != 'awaiting_payment') {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.info_outline, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        status == 'approved'
                            ? 'This application is already paid and approved.'
                            : 'Payment is not required at this stage.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.pop(),
                        child: const Text('Back'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final catalog = packagesAsync.valueOrNull;
            var total = _totalDue(app, catalog);
            if (_waitingForCatalog(app, total, packagesAsync)) {
              return const Center(child: CircularProgressIndicator());
            }
            if (total <= 0) {
              final noPackage =
                  (app['packageId'] == null ||
                      app['packageId'].toString().isEmpty) &&
                  _normalizePackageMap(app['package']) == null;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: context.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        noPackage
                            ? 'No package is linked to this application. Please contact support.'
                            : 'Could not determine the payment amount. Please contact support.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.textPrimary),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.pop(),
                        child: const Text('Back'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final preview = _preview(app);
            final pkg =
                _normalizePackageMap(app['package']) ??
                _packageFromCatalog(app, catalog);
            final unit = preview != null
                ? (_parseMoney(preview['unitPrice']) ??
                      _parseMoney(pkg?['price']))
                : _parseMoney(pkg?['price']);
            final travelers = preview != null
                ? (preview['travelers'] is num
                      ? (preview['travelers'] as num).toInt()
                      : int.tryParse(preview['travelers']?.toString() ?? '') ??
                            (app['travelerCount'] is num
                                ? (app['travelerCount'] as num).toInt()
                                : int.tryParse(
                                        app['travelerCount']?.toString() ?? '1',
                                      ) ??
                                      1))
                : (app['travelerCount'] is num
                      ? (app['travelerCount'] as num).toInt()
                      : int.tryParse(app['travelerCount']?.toString() ?? '1') ??
                            1);

            return methodsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => _paymentBody(
                context,
                app: app,
                total: total,
                unit: unit,
                travelers: travelers,
                packageTitle: _packageTitle(app, catalog),
                methods: _fallbackPaymentMethods,
              ),
              data: (methods) {
                final list = methods.isEmpty
                    ? _fallbackPaymentMethods
                    : methods;
                if (_selectedPaymentMethodId == null && list.isNotEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    setState(() {
                      _selectedPaymentMethodId = list.first['id'] as String?;
                    });
                  });
                }
                return _paymentBody(
                  context,
                  app: app,
                  total: total,
                  unit: unit,
                  travelers: travelers,
                  packageTitle: _packageTitle(app, catalog),
                  methods: list,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _paymentBody(
    BuildContext context, {
    required Map<String, dynamic> app,
    required double total,
    required int travelers,
    required String packageTitle,
    required List<Map<String, dynamic>> methods,
    double? unit,
  }) {
    final fieldList = _fieldsForMethod(methods);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ResponsiveMaxWidth(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.sm,
          AppSpacing.screenH,
          AppSpacing.xl,
        ),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              packageTitle,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.35,
                color: context.textPrimary,
              ),
            ),
          const SizedBox(height: AppSpacing.smd),
          Material(
            color: isDark ? AppColors.surfaceDark : AppColors.white,
            elevation: 0,
            shadowColor: AppColors.goldDark.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.large),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.smd,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.large),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.goldDark.withValues(
                      alpha: isDark ? 0.2 : 0.06,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (unit != null && unit > 0) ...[
                    _summaryRow(
                      context,
                      'Price per traveler',
                      formatAppMoney(unit, kAppDefaultCurrency),
                    ),
                    const SizedBox(height: 8),
                    _summaryRow(context, 'Travelers', '$travelers'),
                    const Divider(height: 22),
                  ],
                  _summaryRow(
                    context,
                    'Total due',
                    formatAppMoney(total, kAppDefaultCurrency),
                    emphasize: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'All amounts are in Ethiopian Birr (ETB).',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Payment method',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...methods.map((m) {
            final id = m['id'] as String? ?? '';
            final name = m['name']?.toString() ?? id;
            final logo = m['logoUrl'] as String?;
            final sel = _selectedPaymentMethodId == id;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => setState(() => _selectedPaymentMethodId = id),
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  child: Ink(
                    padding: const EdgeInsets.all(AppSpacing.smd),
                    decoration: BoxDecoration(
                      color: sel
                          ? AppColors.goldFaint.withValues(
                              alpha: isDark ? 0.35 : 0.85,
                            )
                          : (isDark ? AppColors.surfaceDark : AppColors.white),
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                      border: Border.all(
                        color: sel
                            ? AppColors.goldPrimary
                            : AppColors.goldFaint.withValues(alpha: 0.85),
                        width: sel ? 2 : 1,
                      ),
                      boxShadow: [
                        if (!sel)
                          BoxShadow(
                            color: AppColors.goldDark.withValues(
                              alpha: isDark ? 0.18 : 0.05,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                      ],
                    ),
                    child: Row(
                      children: [
                        if (logo != null && logo.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: CachedNetworkImage(
                              imageUrl: logo,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Icon(Icons.payment, color: context.primaryColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontWeight: sel
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: context.textPrimary,
                            ),
                          ),
                        ),
                        if (sel)
                          Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.goldPrimary,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          ...fieldList.map((f) {
            final key = _fieldKey(f);
            final label = f['label']?.toString() ?? key;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.smd),
              child: TextField(
                decoration: InputDecoration(
                  labelText: label,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                ),
                onChanged: (v) => _paymentFieldValues[key] = v,
              ),
            );
          }),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _submitting ? null : () => _pay(app),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: _submitting
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text('Pay ${formatAppMoney(total, kAppDefaultCurrency)}'),
          ),
          const SizedBox(height: 24),
        ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    String value, {
    bool emphasize = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: emphasize ? context.textPrimary : context.textSecondary,
            fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
            fontSize: emphasize ? 16 : 14,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
            fontSize: emphasize ? 18 : 14,
          ),
        ),
      ],
    );
  }
}
