import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/constants/zakat_constants.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/metal_price_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

double _parseAmount(String text) {
  if (text.trim().isEmpty) return 0;
  final normalized = text.trim().replaceAll(',', '.');
  return double.tryParse(normalized) ?? 0;
}

enum NisabBasis { gold, silver }

class ZakatCalculatorScreen extends ConsumerStatefulWidget {
  const ZakatCalculatorScreen({super.key});

  @override
  ConsumerState<ZakatCalculatorScreen> createState() =>
      _ZakatCalculatorScreenState();
}

class _ZakatCalculatorScreenState extends ConsumerState<ZakatCalculatorScreen> {
  final _cashController = TextEditingController();
  final _goldController = TextEditingController();
  final _silverController = TextEditingController();
  final _otherController = TextEditingController();
  final _nisabController = TextEditingController();

  String _selectedCurrency = 'ETB';
  NisabBasis _nisabBasis = NisabBasis.gold;
  double _lastTotalWealth = 0;
  double _lastNisabThreshold = 0;
  bool _lastAboveNisab = false;
  double _lastZakatDue = 0;

  bool _nisabEditedByUser = false;
  bool _updatingNisabFromLive = false;

  InputDecoration? _cachedInputDecoration;
  bool? _lastDark;

  @override
  void initState() {
    super.initState();
    // Start empty; live price or fallback will fill when provider resolves
    _nisabController.addListener(() {
      if (_updatingNisabFromLive) return;
      _nisabEditedByUser = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_lastDark != dark) {
      _lastDark = dark;
      final ctx = context;
      _cachedInputDecoration = InputDecoration(
        filled: true,
        fillColor: ctx.surfaceColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: ctx.dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: ctx.dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: ctx.textSecondary, fontSize: 14),
        labelStyle: TextStyle(color: ctx.textSecondary),
      );
    }
  }

  @override
  void dispose() {
    _cashController.dispose();
    _goldController.dispose();
    _silverController.dispose();
    _otherController.dispose();
    _nisabController.dispose();
    super.dispose();
  }

  void _calculate() {
    FocusScope.of(context).unfocus();
    final totalWealth =
        _parseAmount(_cashController.text) +
        _parseAmount(_goldController.text) +
        _parseAmount(_silverController.text) +
        _parseAmount(_otherController.text);
    final nisabThreshold = _parseAmount(_nisabController.text);
    final aboveNisab = nisabThreshold > 0 && totalWealth >= nisabThreshold;
    final zakatDue = aboveNisab ? totalWealth * ZakatConstants.zakatRate : 0.0;
    setState(() {
      _lastTotalWealth = totalWealth;
      _lastNisabThreshold = nisabThreshold;
      _lastAboveNisab = aboveNisab;
      _lastZakatDue = zakatDue;
    });
  }

  void _onCurrencyChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedCurrency = value;
      _nisabEditedByUser = false;
      // Leave nisab empty so live price can fill it; fallback is applied if API fails (see ref.listen)
      _updatingNisabFromLive = true;
      _nisabController.text = '';
      _updatingNisabFromLive = false;
    });
  }

  void _onNisabBasisChanged(NisabBasis basis) {
    if (_nisabBasis == basis) return;
    setState(() {
      _nisabBasis = basis;
      // Allow live prices to overwrite the nisab again when basis changes.
      _nisabEditedByUser = false;
    });
  }

  int? _computeLiveNisabForDisplay(MetalPrices? prices) {
    if (prices == null) return null;
    final perTola = _nisabBasis == NisabBasis.gold
        ? prices.goldPricePerTola
        : prices.silverPricePerTola;
    final tolaCount = _nisabBasis == NisabBasis.gold
        ? ZakatConstants.nisabGoldTola
        : ZakatConstants.nisabSilverTola;
    final liveNisab = perTola * tolaCount;
    return liveNisab > 0 ? liveNisab.round() : null;
  }

  void _maybeApplyLiveNisab(AsyncValue<MetalPrices?> metalPricesAsync) {
    final prices = metalPricesAsync.valueOrNull;
    if (prices == null || _nisabEditedByUser) return;

    final liveNisabRound = _computeLiveNisabForDisplay(prices);
    if (liveNisabRound == null) return;

    final newText = liveNisabRound.toString();
    if (_nisabController.text == newText) return;

    _updatingNisabFromLive = true;
    _nisabController.text = newText;
    _updatingNisabFromLive = false;
    // Force rebuild so the TextField shows the new value
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final inputDecoration =
        _cachedInputDecoration ?? _buildInputDecoration(context);

    // Fetch live metal prices for current currency
    final metalPricesAsync = ref.watch(metalPricesProvider(_selectedCurrency));
    _maybeApplyLiveNisab(metalPricesAsync);

    // When API returns null (failed), fill with static fallback so user isn't stuck with empty
    ref.listen<AsyncValue<MetalPrices?>>(
      metalPricesProvider(_selectedCurrency),
      (prev, next) {
        if (!next.isLoading &&
            next.valueOrNull == null &&
            mounted &&
            !_nisabEditedByUser) {
          final nisab =
              ZakatConstants.defaultNisabByCurrency[_selectedCurrency] ?? 0;
          if (nisab > 0) {
            _updatingNisabFromLive = true;
            _nisabController.text = nisab.toStringAsFixed(0);
            _updatingNisabFromLive = false;
            setState(() {});
          }
        }
      },
    );

    final liveNisabValue = _computeLiveNisabForDisplay(
      metalPricesAsync.valueOrNull,
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, r),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: r.hp(1)),
                    _buildCurrencySelector(context, r),
                    SizedBox(height: r.hp(1)),
                    _buildNisabBasisToggle(context, r),
                    SizedBox(height: r.hp(1)),
                    _buildWealthSection(
                      context,
                      r,
                      inputDecoration,
                      liveNisabValue,
                      metalPricesAsync.isLoading,
                    ),
                    SizedBox(height: r.hp(1.5)),
                    _buildNisabNote(context, r),
                    SizedBox(height: r.hp(1)),
                    _buildCalculateButton(context, r),
                    SizedBox(height: r.hp(1.5)),
                    _buildResultCard(
                      context,
                      r,
                      totalWealth: _lastTotalWealth,
                      nisabThreshold: _lastNisabThreshold,
                      aboveNisab: _lastAboveNisab,
                      zakatDue: _lastZakatDue,
                      currency: _selectedCurrency,
                    ),
                    const SizedBox(height: 280),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration(BuildContext context) {
    return InputDecoration(
      filled: true,
      fillColor: context.surfaceColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.dividerColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.dividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: context.textSecondary, fontSize: 14),
      labelStyle: TextStyle(color: context.textSecondary),
    );
  }

  Widget _buildHeader(BuildContext context, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Text(
            'Zakat Calculator',
            style: TextStyle(
              fontSize: r.sp(20),
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildCurrencySelector(BuildContext context, Responsive r) {
    final currencies = ZakatConstants.defaultNisabByCurrency.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Currency',
          style: TextStyle(
            fontSize: r.sp(14),
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedCurrency,
          decoration: InputDecoration(
            filled: true,
            fillColor: context.surfaceColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.dividerColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          dropdownColor: context.surfaceColor,
          style: TextStyle(fontSize: 16, color: context.textPrimary),
          items: currencies
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: _onCurrencyChanged,
        ),
        const SizedBox(height: 4),
        Text(
          'Nisab is based on 7.5 tola gold or 52.5 tola chaandi (silver). Choose basis below.',
          style: TextStyle(fontSize: r.sp(11), color: context.textSecondary),
        ),
      ],
    );
  }

  Widget _buildNisabBasisToggle(BuildContext context, Responsive r) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nisab basis',
          style: TextStyle(
            fontSize: r.sp(14),
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _onNisabBasisChanged(NisabBasis.gold),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _nisabBasis == NisabBasis.gold
                        ? AppColors.primary
                        : context.surfaceColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _nisabBasis == NisabBasis.gold
                          ? AppColors.primary
                          : context.dividerColor,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      'Gold',
                      style: TextStyle(
                        fontSize: r.sp(13),
                        fontWeight: FontWeight.w600,
                        color: _nisabBasis == NisabBasis.gold
                            ? Colors.white
                            : context.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _onNisabBasisChanged(NisabBasis.silver),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _nisabBasis == NisabBasis.silver
                        ? AppColors.primary
                        : context.surfaceColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _nisabBasis == NisabBasis.silver
                          ? AppColors.primary
                          : context.dividerColor,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      'Silver',
                      style: TextStyle(
                        fontSize: r.sp(13),
                        fontWeight: FontWeight.w600,
                        color: _nisabBasis == NisabBasis.silver
                            ? Colors.white
                            : context.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCalculateButton(BuildContext context, Responsive r) {
    return TappableButton(
      onTap: _calculate,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            'Calculate Zakat',
            style: TextStyle(
              fontSize: r.sp(16),
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWealthSection(
    BuildContext context,
    Responsive r,
    InputDecoration baseDecoration,
    int? liveNisabValue,
    bool isLoadingPrices,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your wealth ($_selectedCurrency)',
          style: TextStyle(
            fontSize: r.sp(14),
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildNumberField(
          context,
          controller: _cashController,
          label: 'Cash & savings',
          hint: '0',
          baseDecoration: baseDecoration,
        ),
        const SizedBox(height: 12),
        _buildNumberField(
          context,
          controller: _goldController,
          label: 'Gold (value)',
          hint: '0',
          baseDecoration: baseDecoration,
        ),
        const SizedBox(height: 12),
        _buildNumberField(
          context,
          controller: _silverController,
          label: 'Silver (value)',
          hint: '0',
          baseDecoration: baseDecoration,
        ),
        const SizedBox(height: 12),
        _buildNumberField(
          context,
          controller: _otherController,
          label: 'Other assets',
          hint: '0',
          baseDecoration: baseDecoration,
        ),
        const SizedBox(height: 16),
        Text(
          'Nisab threshold ($_selectedCurrency)',
          style: TextStyle(
            fontSize: r.sp(12),
            fontWeight: FontWeight.w500,
            color: context.textSecondary,
          ),
        ),
        if (isLoadingPrices)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Fetching live gold/silver price...',
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
          ),
        const SizedBox(height: 6),
        _buildNumberField(
          context,
          controller: _nisabController,
          label: _nisabBasis == NisabBasis.gold
              ? 'Value of 7.5 tola gold'
              : 'Value of 52.5 tola chaandi (silver)',
          hint: liveNisabValue != null
              ? 'Live price'
              : 'Enter or wait for live price',
          baseDecoration: baseDecoration,
        ),
      ],
    );
  }

  Widget _buildNumberField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hint,
    required InputDecoration baseDecoration,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
      style: TextStyle(fontSize: 16, color: context.textPrimary),
      decoration: baseDecoration.copyWith(labelText: label, hintText: hint),
    );
  }

  Widget _buildNisabNote(BuildContext context, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        'Zakat is due only if your wealth is at least the value of 7.5 tola gold or 52.5 tola chaandi (silver). Nisab is pre-filled in $_selectedCurrency; you can edit it.',
        style: TextStyle(
          fontSize: r.sp(12),
          color: context.textSecondary,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildResultCard(
    BuildContext context,
    Responsive r, {
    required double totalWealth,
    required double nisabThreshold,
    required bool aboveNisab,
    required double zakatDue,
    required String currency,
  }) {
    final formatter = NumberFormat.decimalPattern();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Zakat on wealth',
            style: TextStyle(
              fontSize: r.sp(12),
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          _row(
            context,
            r,
            'Total wealth ($currency)',
            formatter.format(totalWealth),
          ),
          const SizedBox(height: 8),
          _row(
            context,
            r,
            'Zakat applicable?',
            (nisabThreshold <= 0 && totalWealth == 0)
                ? 'Tap Calculate to see result'
                : (nisabThreshold <= 0
                      ? 'Enter nisab value above'
                      : (aboveNisab ? 'Yes' : 'No (below nisab value)')),
          ),
          const SizedBox(height: 12),
          Text(
            'Zakat due (2.5%)',
            style: TextStyle(
              fontSize: r.sp(14),
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$currency ${formatter.format(zakatDue)}',
            style: TextStyle(
              fontSize: r.sp(22),
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Responsive r, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: r.sp(14), color: context.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: r.sp(14),
            fontWeight: FontWeight.w600,
            color: context.textPrimary,
          ),
        ),
      ],
    );
  }
}
