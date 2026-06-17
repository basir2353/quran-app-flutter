import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_auth_service.dart';

/// Full-screen checkout for a single paid Culuma lesson.
/// Payment methods are the same as the admin portal (Community Admin → Payment / donations payment-methods API).
class CulumaLessonPaymentScreen extends ConsumerStatefulWidget {
  const CulumaLessonPaymentScreen({
    super.key,
    required this.culumaId,
    required this.lessonId,
    required this.lessonTitle,
    required this.priceLabel,
  });

  final String culumaId;
  final String lessonId;
  final String lessonTitle;
  final String priceLabel;

  @override
  ConsumerState<CulumaLessonPaymentScreen> createState() =>
      _CulumaLessonPaymentScreenState();
}

class _CulumaLessonPaymentScreenState
    extends ConsumerState<CulumaLessonPaymentScreen> {
  static const Color _selectionBlue = Color(0xFF2563EB);
  static const Color _payGreen = Color(0xFF2E7D32);

  String? _selectedMethodId;
  final Map<String, String> _paymentFieldValues = {};
  final _referenceNoteCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _referenceNoteCtrl.dispose();
    super.dispose();
  }

  bool _methodIsActive(Map<String, dynamic> m) {
    if (m['isActive'] == false) return false;
    final s = m['status']?.toString().trim() ?? '';
    if (s.isEmpty) return true;
    return s.toLowerCase() == 'active';
  }

  List<Map<String, dynamic>> _activeMethods(List<Map<String, dynamic>> rows) {
    return rows
        .where(_methodIsActive)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  String _fieldKey(Map<String, dynamic> f) {
    final id = f['id'] as String?;
    if (id != null && id.isNotEmpty) return id;
    return f['label'] as String? ?? '';
  }

  List<Map<String, dynamic>> _fieldsForSelected(
    List<Map<String, dynamic>> methods,
  ) {
    if (_selectedMethodId == null || methods.isEmpty) return [];
    for (final m in methods) {
      if ((m['id']?.toString()) == _selectedMethodId) {
        final fields = m['fields'];
        if (fields is! List) return [];
        return fields.cast<Map<String, dynamic>>();
      }
    }
    return [];
  }

  bool _selectedLooksLikeCard(List<Map<String, dynamic>> methods) {
    if (_selectedMethodId == null) return false;
    for (final m in methods) {
      if ((m['id']?.toString()) != _selectedMethodId) continue;
      final type = (m['type']?.toString() ?? '').toLowerCase();
      if (type.contains('card') ||
          type.contains('credit') ||
          type.contains('debit')) {
        return true;
      }
      final fields = m['fields'];
      if (fields is! List || fields.isEmpty) return false;
      for (final f in fields) {
        if (f is! Map) continue;
        final label = (f['label'] as String? ?? '').toLowerCase();
        if (label.contains('card') && label.contains('number')) return true;
        if (label.contains('cvv') || label.contains('cvc')) return true;
      }
    }
    return false;
  }

  IconData _fallbackIconForMethod(Map<String, dynamic> m) {
    final type = (m['type']?.toString() ?? '').toLowerCase();
    if (type.contains('bank')) return Icons.account_balance_rounded;
    if (type.contains('mobile') ||
        type.contains('tele') ||
        type.contains('birr')) {
      return Icons.phone_android_rounded;
    }
    if (type.contains('card') || type.contains('credit'))
      return Icons.credit_card_rounded;
    return Icons.payments_outlined;
  }

  String _buildReference() {
    final id = _selectedMethodId ?? '';
    final note = _referenceNoteCtrl.text.trim();
    final parts = <String>['method:$id'];
    if (_paymentFieldValues.isNotEmpty) {
      parts.add('fields:${jsonEncode(_paymentFieldValues)}');
    }
    if (note.isNotEmpty) parts.add('note:$note');
    return parts.join(';');
  }

  Future<void> _submit() async {
    final methods = _activeMethods(
      ref.read(donationPaymentMethodsProvider).valueOrNull ?? const [],
    );
    if (methods.isNotEmpty &&
        (_selectedMethodId == null || _selectedMethodId!.isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a payment method.')));
      return;
    }
    final fields = _fieldsForSelected(methods);
    for (final f in fields) {
      if (f['required'] == true) {
        final key = _fieldKey(f);
        if ((_paymentFieldValues[key] ?? '').trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Please fill in ${f['label'] ?? 'required field'}.',
              ),
            ),
          );
          return;
        }
      }
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final storage = ref.read(authStorageProvider);
      final svc = QuranLearningAuthService(storage: storage);
      final token = await svc.getStoredToken();
      if (token != null && token.isNotEmpty) svc.setAuthToken(token);

      final rawRef = _buildReference();
      final noteOnly = _referenceNoteCtrl.text.trim().isEmpty;
      final reference =
          (rawRef == 'method:' && noteOnly && _paymentFieldValues.isEmpty)
          ? null
          : (rawRef.isEmpty ? null : rawRef);
      await purchaseCulumaCourseItem(
        svc.dio,
        widget.culumaId,
        widget.lessonId,
        reference: reference,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Purchase failed: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.15,
        color: context.textSecondary.withValues(alpha: 0.85),
        decoration: TextDecoration.none,
      ),
    );
  }

  Widget _methodGrid(BuildContext context, List<Map<String, dynamic>> methods) {
    if (methods.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No payment methods are published yet. Ask your admin to add them under Payment in the portal. You can still add a note and confirm if your team records payment manually.',
          style: TextStyle(
            color: context.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      );
    }

    if (_selectedMethodId == null ||
        !methods.any((m) => m['id']?.toString() == _selectedMethodId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selectedMethodId = methods.first['id']?.toString());
      });
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.45,
      ),
      itemCount: methods.length,
      itemBuilder: (context, i) {
        final m = methods[i];
        final id = m['id']?.toString() ?? '';
        final name = m['name']?.toString() ?? 'Method';
        final logoUrl = m['logoUrl']?.toString() ?? '';
        final sel = _selectedMethodId == id;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                _selectedMethodId = id;
                _paymentFieldValues.clear();
              });
            },
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sel
                    ? _selectionBlue.withValues(alpha: 0.06)
                    : context.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: sel
                      ? _selectionBlue
                      : context.dividerColor.withValues(alpha: 0.35),
                  width: sel ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (logoUrl.isNotEmpty)
                    Expanded(
                      child: Center(
                        child: CachedNetworkImage(
                          imageUrl: logoUrl,
                          fit: BoxFit.contain,
                          height: 36,
                          placeholder: (context, url) => Icon(
                            _fallbackIconForMethod(m),
                            color: sel ? _selectionBlue : context.textSecondary,
                            size: 32,
                          ),
                          errorWidget: (context, url, error) => Icon(
                            _fallbackIconForMethod(m),
                            color: sel ? _selectionBlue : context.textSecondary,
                            size: 32,
                          ),
                        ),
                      ),
                    )
                  else
                    Icon(
                      _fallbackIconForMethod(m),
                      color: sel ? _selectionBlue : context.textSecondary,
                      size: 30,
                    ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: sel ? _selectionBlue : context.textPrimary,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fieldRows(BuildContext context, List<Map<String, dynamic>> fields) {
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _fieldTile(context, f)),
                const SizedBox(width: 12),
                Expanded(child: _fieldTile(context, f2)),
              ],
            ),
          );
          i += 2;
          continue;
        }
      }
      widgets.add(_fieldTile(context, f));
      i++;
    }
    final separated = widgets
        .expand((w) => [w, const SizedBox(height: 12)])
        .toList();
    if (separated.isNotEmpty) separated.removeLast();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: separated,
    );
  }

  Widget _fieldTile(BuildContext context, Map<String, dynamic> f) {
    final key = _fieldKey(f);
    final label = f['label'] as String? ?? key;
    final type = (f['type'] as String?)?.toLowerCase() ?? 'text';
    final placeholder = f['placeholder'] as String? ?? '';
    final required = f['required'] == true;
    final isCardNumber =
        label.toLowerCase().contains('card') &&
        label.toLowerCase().contains('number');

    return TextField(
      key: ValueKey(key),
      obscureText: type == 'password',
      keyboardType: type == 'number'
          ? TextInputType.number
          : type == 'email'
          ? TextInputType.emailAddress
          : TextInputType.text,
      onChanged: (v) => setState(() => _paymentFieldValues[key] = v),
      style: TextStyle(color: context.textPrimary, fontSize: 15),
      decoration: InputDecoration(
        labelText: label + (required ? ' *' : ''),
        hintText: placeholder.isNotEmpty ? placeholder : null,
        prefixIcon: isCardNumber
            ? Icon(
                Icons.credit_card_rounded,
                color: context.textSecondary.withValues(alpha: 0.7),
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: context.dividerColor.withValues(alpha: 0.45),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _selectionBlue, width: 1.4),
        ),
        filled: true,
        fillColor: context.isDark ? context.surfaceColor : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }

  Widget _detailsBlock(
    BuildContext context,
    List<Map<String, dynamic>> methods,
  ) {
    final fields = _fieldsForSelected(methods);
    final heading = fields.isEmpty
        ? null
        : (_selectedLooksLikeCard(methods)
              ? 'CARD DETAILS'
              : 'PAYMENT DETAILS');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading != null) ...[
          const SizedBox(height: 22),
          _sectionHeader(context, heading),
          const SizedBox(height: 12),
          _fieldRows(context, fields),
        ],
        const SizedBox(height: 18),
        TextField(
          controller: _referenceNoteCtrl,
          maxLines: 2,
          style: TextStyle(color: context.textPrimary),
          decoration: InputDecoration(
            labelText: 'Receipt / reference note (optional)',
            hintText: 'Transaction id, phone number used to pay, etc.',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: context.dividerColor.withValues(alpha: 0.45),
              ),
            ),
            filled: true,
            fillColor: context.isDark ? context.surfaceColor : Colors.white,
          ),
        ),
        if (fields.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 15,
                color: context.textSecondary.withValues(alpha: 0.75),
              ),
              const SizedBox(width: 6),
              Text(
                '256-bit SSL Encrypted',
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecondary.withValues(alpha: 0.75),
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageBg = context.isDark
        ? context.backgroundColor
        : const Color(0xFFFAFAFA);
    final methodsAsync = ref.watch(donationPaymentMethodsProvider);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        foregroundColor: context.textPrimary,
        title: Text(
          'Payment',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ),
      body: methodsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load payment methods.',
              style: TextStyle(color: context.textPrimary),
            ),
          ),
        ),
        data: (rows) {
          final methods = _activeMethods(rows);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(
                widget.lessonTitle,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.priceLabel,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: _payGreen,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 24),
              _sectionHeader(context, 'PAYMENT METHOD'),
              const SizedBox(height: 12),
              _methodGrid(context, methods),
              _detailsBlock(context, methods),
              const SizedBox(height: 28),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _payGreen,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _payGreen.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.verified_user_rounded, size: 22),
                  label: Text(
                    _busy ? 'Processing…' : 'Pay ${widget.priceLabel}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(
                    'Back to course',
                    style: TextStyle(
                      color: context.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
