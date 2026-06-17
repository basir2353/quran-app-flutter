import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/features/elearning/lms_currency.dart';
import 'package:quran_app/features/elearning/presentation/providers/lms_providers.dart';

/// Course checkout: fixed course fee + payment method fields, then enroll.
class CourseEnrollmentPaymentScreen extends ConsumerStatefulWidget {
  const CourseEnrollmentPaymentScreen({
    super.key,
    required this.courseId,
    required this.enrollmentData,
  });

  final String courseId;
  final Map<String, dynamic> enrollmentData;

  @override
  ConsumerState<CourseEnrollmentPaymentScreen> createState() =>
      _CourseEnrollmentPaymentScreenState();
}

class _CourseEnrollmentPaymentScreenState
    extends ConsumerState<CourseEnrollmentPaymentScreen> {
  String? _selectedPaymentMethodId;
  final Map<String, String> _paymentFieldValues = {};
  bool _isSubmitting = false;

  double get _minFee {
    final f = widget.enrollmentData['enrollmentFee'];
    if (f is num) return f.toDouble();
    return kLmsDefaultEnrollmentFeeEtb;
  }

  bool get _isFreeCourse => _minFee <= 0;

  String get _courseTitle =>
      widget.enrollmentData['courseTitle']?.toString() ?? 'Course';

  String get _learnerName =>
      widget.enrollmentData['learnerName']?.toString().trim() ?? '';

  String get _learnerEmail =>
      widget.enrollmentData['learnerEmail']?.toString().trim() ?? '';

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

  /// Builds payload for `enrollmentResponses` so portal / admin detail shows uploads & notes.
  Map<String, dynamic>? _enrollmentResponsesPayload() {
    final extra = widget.enrollmentData;
    final existing = extra['enrollmentResponses'];
    final merged = <String, dynamic>{};
    if (existing is Map) {
      for (final e in existing.entries) {
        merged[e.key.toString()] = e.value;
      }
    }
    final urls = extra['uploadUrls'];
    if (urls is List && urls.isNotEmpty) {
      merged['uploadUrls'] = urls.map((e) => e.toString()).toList();
    }
    final uploads = extra['uploads']?.toString().trim();
    if (uploads != null && uploads.isNotEmpty) {
      merged['uploads'] = uploads;
    }
    final notes = extra['notes']?.toString().trim();
    if (notes != null && notes.isNotEmpty) {
      merged['notes'] = notes;
    }
    final phone = extra['learnerPhone']?.toString().trim();
    if (phone != null && phone.isNotEmpty) {
      merged['phone'] = phone;
    }
    if (merged.isEmpty) return null;
    return merged;
  }

  Future<void> _payAndEnroll() async {
    final amount = _isFreeCourse ? 0.0 : _minFee;
    if (!_isFreeCourse) {
      final methods =
          ref.read(donationPaymentMethodsProvider).valueOrNull ?? [];
      final fields = _getFieldsForSelectedMethod(methods);
      for (final f in fields) {
        if (f['required'] == true) {
          final key = _fieldKey(f);
          if ((_paymentFieldValues[key] ?? '').trim().isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Please fill in ${f['label'] ?? 'required field'}',
                ),
              ),
            );
            return;
          }
        }
      }
    }
    if (_learnerName.isEmpty || _learnerEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Missing learner details. Go back.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final lms = ref.read(lmsServiceProvider);
      final enrollment = await lms.enroll(
        courseId: widget.courseId,
        studentName: _learnerName,
        studentEmail: _learnerEmail,
        enrollmentResponses: _enrollmentResponsesPayload(),
      );
      if (!mounted) return;
      if (enrollment['alreadyEnrolled'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are already enrolled in this course.'),
          ),
        );
        context.go('/e-learning?tab=my-courses');
        return;
      }
      ref.invalidate(myEnrollmentsProvider);
      ref.invalidate(courseCatalogProvider);
      await ref.read(myEnrollmentsProvider.future);
      if (!mounted) return;
      context.go(
        '/donation/success',
        extra: <String, dynamic>{
          'amount': amount,
          'currency': 'ETB',
          'recipientName': _courseTitle,
          'courseEnrollment': true,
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
        title: const Text('Course payment'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _courseTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isFreeCourse
                  ? 'E-Learning · Free course'
                  : 'E-Learning · min. ${formatLmsCourseFeeEt(_minFee)}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.primaryColor),
            ),
            const SizedBox(height: 24),
            if (!_isFreeCourse) ...[
              Text(
                'Course amount',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: context.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: context.primaryColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Course fee',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      formatLmsCourseFeeEt(_minFee),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: context.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Select Payment Method',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: context.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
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
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: context.primaryColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  'This is a free course. Tap "Enroll now" below to join instantly.',
                  style: TextStyle(
                    color: context.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _payAndEnroll,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.school_outlined, size: 22),
                label: Text(
                  _isSubmitting
                      ? 'Processing...'
                      : (_isFreeCourse ? 'Enroll now' : 'Pay & enroll'),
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
              'type': 'Other',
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
      for (int i = 0; i < methodsInGroup.length; i += 2) {
        final left = methodsInGroup[i];
        final right = i + 1 < methodsInGroup.length
            ? methodsInGroup[i + 1]
            : null;
        sections.add(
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
          sections.add(const SizedBox(height: 12));
        }
      }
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? context.primaryColor : AppColors.goldFaint,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: context.primaryColor.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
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
                    borderRadius: BorderRadius.circular(14),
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
