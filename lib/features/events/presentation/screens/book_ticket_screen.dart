import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../utils/price_parser.dart';
import '../providers/events_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class BookTicketScreen extends ConsumerStatefulWidget {
  const BookTicketScreen({super.key, required this.eventId, this.extra});
  final String eventId;
  final Map<String, dynamic>? extra;

  @override
  ConsumerState<BookTicketScreen> createState() => _BookTicketScreenState();
}

class _BookTicketScreenState extends ConsumerState<BookTicketScreen> {
  int _quantity = 1;

  Map<String, dynamic> get _ticket =>
      (widget.extra?['ticket'] as Map<String, dynamic>?) ?? {};
  Map<String, dynamic> get _event =>
      (widget.extra?['event'] as Map<String, dynamic>?) ?? {};

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bookingState = ref.watch(bookingNotifierProvider);

    final price = parsePrice(_ticket['price']);
    final maxPerUser = _ticket['maxPerUser'] as int? ?? 10;
    final available =
        (_ticket['totalTickets'] as int? ?? 0) -
        (_ticket['soldTickets'] as int? ?? 0);
    final maxAllowed = available < maxPerUser ? available : maxPerUser;
    final totalPrice = price * _quantity;

    // After successful booking, navigate to my tickets
    ref.listen(bookingNotifierProvider, (_, next) {
      if (next.booking != null && !next.isLoading) {
        _showSuccessDialog(next.booking!);
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Book Ticket'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event + ticket info card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgSubtle.withOpacity(0.5),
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
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.confirmation_number,
                        size: 16,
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
                        price == 0.0
                            ? 'Free'
                            : 'Br ${price.toStringAsFixed(2)} each',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$available tickets remaining',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Quantity selector
            Text(
              'Quantity',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.goldFaint),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove),
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$_quantity',
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: _quantity < maxAllowed
                        ? () => setState(() => _quantity++)
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Max $maxPerUser per user · $available remaining',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),

            // Order summary
            Text(
              'Order Summary',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.goldFaint),
              ),
              child: Column(
                children: [
                  _SummaryRow(
                    label: '${_ticket['ticketName']} × $_quantity',
                    value: price == 0.0
                        ? 'Free'
                        : 'Br ${(price * _quantity).toStringAsFixed(2)}',
                  ),
                  const Divider(height: 20),
                  _SummaryRow(
                    label: 'Total',
                    value: totalPrice == 0.0
                        ? 'Free'
                        : 'Br ${totalPrice.toStringAsFixed(2)}',
                    bold: true,
                  ),
                ],
              ),
            ),

            // Error message
            if (bookingState.error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bookingState.error!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),

            // Book button: paid → go to payment page; free → confirm then book
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: bookingState.isLoading || available <= 0
                    ? null
                    : () => totalPrice > 0
                          ? _goToPayment(context, totalPrice)
                          : _confirmBooking(context),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: bookingState.isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        totalPrice == 0.0
                            ? 'Confirm Free Booking'
                            : 'Proceed to Payment · Br ${totalPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _goToPayment(BuildContext context, double totalPrice) {
    context.push(
      '/events/${widget.eventId}/payment',
      extra: {
        'eventId': widget.eventId,
        'ticketTypeId': _ticket['id'] as String,
        'quantity': _quantity,
        'event': _event,
        'ticket': _ticket,
        'totalPrice': totalPrice,
      },
    );
  }

  Future<void> _confirmBooking(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Booking'),
        content: Text(
          'Book $_quantity × ${_ticket['ticketName']} ticket${_quantity > 1 ? 's' : ''}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(bookingNotifierProvider.notifier)
          .bookTicket(
            eventId: widget.eventId,
            ticketTypeId: _ticket['id'] as String,
            quantity: _quantity,
          );
    }
  }

  void _showSuccessDialog(Map<String, dynamic> booking) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: AppColors.goldPrimary,
          size: 48,
        ),
        title: const Text('Booking Confirmed!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Your ticket code is:',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                booking['ticketCode'] as String? ?? '',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your QR code is ready in My Tickets.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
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
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: colorScheme.onSurface,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: bold ? colorScheme.primary : colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
