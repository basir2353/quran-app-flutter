import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/events_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Payment screen for event ticket booking: order summary, payment method selection, pay button.
class EventPaymentScreen extends ConsumerStatefulWidget {
  const EventPaymentScreen({super.key, required this.eventId, this.extra});

  final String eventId;
  final Map<String, dynamic>? extra;

  @override
  ConsumerState<EventPaymentScreen> createState() => _EventPaymentScreenState();
}

class _EventPaymentScreenState extends ConsumerState<EventPaymentScreen> {
  String? _selectedPaymentMethodId;
  final Map<String, String> _paymentFieldValues = {};
  bool _isSubmitting = false;

  String get _ticketTypeId => widget.extra?['ticketTypeId'] as String? ?? '';
  int get _quantity => widget.extra?['quantity'] as int? ?? 1;
  double get _totalPrice => (widget.extra?['totalPrice'] is num)
      ? (widget.extra!['totalPrice'] as num).toDouble()
      : 0.0;
  Map<String, dynamic> get _event =>
      (widget.extra?['event'] as Map<String, dynamic>?) ?? {};
  Map<String, dynamic> get _ticket =>
      (widget.extra?['ticket'] as Map<String, dynamic>?) ?? {};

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

  Future<void> _submitPayment() async {
    final methods = ref.read(eventPaymentMethodsProvider).valueOrNull ?? [];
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
    final success = await ref
        .read(bookingNotifierProvider.notifier)
        .bookTicket(
          eventId: widget.eventId,
          ticketTypeId: _ticketTypeId,
          quantity: _quantity,
          paymentMethod: paymentMethod,
          paymentMethodFields: paymentMethodFields,
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      final booking = ref.read(bookingNotifierProvider).booking;
      if (booking != null) {
        _showSuccessAndGoToTickets(booking);
      }
    } else {
      final error = ref.read(bookingNotifierProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Payment failed. Please try again.')),
      );
    }
  }

  void _showSuccessAndGoToTickets(Map<String, dynamic> booking) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: AppColors.goldPrimary,
          size: 48,
        ),
        title: const Text('Payment Successful'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Your ticket has been booked and paid.'),
            const SizedBox(height: 12),
            Text(
              'Ticket code: ${booking['ticketCode'] ?? ''}',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your QR code is in My Tickets.',
              style: Theme.of(ctx).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(bookingNotifierProvider.notifier).reset();
              context.go('/events/my-tickets');
            },
            child: const Text('View My Tickets'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final paymentMethodsAsync = ref.watch(eventPaymentMethodsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Order summary card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgSubtle.withOpacity(0.4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.goldFaint),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _event['name'] as String? ?? 'Event',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.confirmation_number,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _ticket['ticketName'] as String? ?? 'Ticket',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '× $_quantity',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 20, color: AppColors.goldFaint),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total to pay',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        'Br ${_totalPrice.toStringAsFixed(2)}',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Select payment method
            Text(
              'Select Payment Method',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            paymentMethodsAsync.when(
              data: (methods) => _buildMethodGrid(context, methods),
              loading: () => _buildMethodGridShimmer(context),
              error: (_, __) => _buildMethodGrid(context, []),
            ),

            // Dynamic payment fields for selected method
            paymentMethodsAsync.when(
              data: (methods) => _paymentFieldsSection(context, methods),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

            const SizedBox(height: 24),

            // Pay button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submitPayment,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Pay Br ${_totalPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 24),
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
              'name': 'Pay with App',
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

    return Column(children: [...list.map((m) => _buildMethodCard(context, m))]);
  }

  Widget _buildMethodCard(BuildContext context, Map<String, dynamic> method) {
    final colorScheme = Theme.of(context).colorScheme;
    final id = method['id'] as String? ?? '';
    final name = method['name'] as String? ?? id;
    final logoUrl = method['logoUrl'] as String? ?? '';
    final isSelected = _selectedPaymentMethodId == id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isSelected
            ? AppColors.bgSubtle.withOpacity(0.5)
            : AppColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedPaymentMethodId = id;
              _paymentFieldValues.clear();
            });
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                if (logoUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: logoUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.contain,
                      errorWidget: (_, __, ___) => Icon(
                        Icons.credit_card,
                        size: 32,
                        color: colorScheme.primary,
                      ),
                    ),
                  )
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.payment,
                      size: 28,
                      color: colorScheme.primary,
                    ),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle,
                    color: colorScheme.primary,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMethodGridShimmer(BuildContext context) {
    return Column(
      children: List.generate(
        3,
        (i) => Container(
          height: 72,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(14),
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
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        ...fields.map((f) {
          final key = _fieldKey(f);
          final label = f['label'] as String? ?? key;
          final type = (f['type'] as String?)?.toLowerCase() ?? 'text';
          final required = f['required'] == true;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              obscureText: type == 'password',
              keyboardType: type == 'number'
                  ? TextInputType.number
                  : type == 'email'
                  ? TextInputType.emailAddress
                  : TextInputType.text,
              onChanged: (v) => setState(() => _paymentFieldValues[key] = v),
              decoration: InputDecoration(
                labelText: label + (required ? ' *' : ''),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
              ),
            ),
          );
        }),
      ],
    );
  }
}
