import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../utils/price_parser.dart';
import '../providers/events_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class MyTicketsScreen extends ConsumerWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(myTicketsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tickets'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(myTicketsProvider),
          ),
        ],
      ),
      body: ticketsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                'Failed to load tickets',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              TextButton(
                onPressed: () => ref.invalidate(myTicketsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (bookings) {
          if (bookings.isEmpty) {
            final cs = Theme.of(context).colorScheme;
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: 64,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No tickets yet',
                    style: TextStyle(
                      fontSize: 18,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Book an event to see your tickets here.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: bookings.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return _TicketCard(booking: bookings[index]);
            },
          );
        },
      ),
    );
  }
}

class _TicketCard extends StatefulWidget {
  const _TicketCard({required this.booking});
  final Map<String, dynamic> booking;

  @override
  State<_TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends State<_TicketCard> {
  bool _showQr = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final event = widget.booking['event'] as Map<String, dynamic>? ?? {};
    final ticketType =
        widget.booking['ticketType'] as Map<String, dynamic>? ?? {};
    final ticketCode = widget.booking['ticketCode'] as String? ?? '';
    final qrCode = widget.booking['qrCode'] as String? ?? '';
    final paymentStatus =
        widget.booking['paymentStatus'] as String? ?? 'pending';
    final quantity = widget.booking['quantity'] as int? ?? 1;
    final totalPriceValue = parsePrice(widget.booking['totalPrice']);
    final createdAt = DateTime.tryParse(
      widget.booking['createdAt'] as String? ?? '',
    );
    final startDate = DateTime.tryParse(event['startDate'] as String? ?? '');

    // Decode the base64 QR code PNG for display, or use the ticketCode string to generate
    final qrData = _extractQrData(qrCode) ?? ticketCode;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top: event + ticket info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _statusColor(paymentStatus).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _statusLabel(paymentStatus),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _statusColor(paymentStatus),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (createdAt != null)
                      Text(
                        DateFormat('d MMM yyyy').format(createdAt),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  event['name'] as String? ?? 'Event',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      ticketType['ticketName'] as String? ?? 'Ticket',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.people_outline,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'x$quantity',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (startDate != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('EEE, d MMM yyyy · HH:mm').format(startDate),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
                if ((event['location'] as String?)?.isNotEmpty == true) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          event['location'] as String,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Dashed divider
          _DashedDivider(color: AppColors.goldFaint),

          // Bottom: ticket code + QR toggle
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ticket Code',
                            style: TextStyle(
                              fontSize: 11,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ticketCode,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          totalPriceValue == 0.0
                              ? 'Free'
                              : 'Br ${totalPriceValue.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Toggle QR button
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showQr = !_showQr),
                  icon: Icon(_showQr ? Icons.visibility_off : Icons.qr_code_2),
                  label: Text(_showQr ? 'Hide QR Code' : 'Show QR Code'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 42),
                  ),
                ),

                const SizedBox(height: 8),

                // Share ticket & Save as PDF
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _shareTicket(context),
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('Share Ticket'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _saveTicketAsPdf(context),
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text('Save as PDF'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                      ),
                    ),
                  ],
                ),

                // QR Code display
                if (_showQr) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.goldFaint),
                    ),
                    child: Column(
                      children: [
                        QrImageView(
                          data: qrData,
                          version: QrVersions.auto,
                          size: 200,
                          backgroundColor: AppColors.bgBase,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Present this QR code at the entrance',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _shareTicket(BuildContext context) {
    final event = widget.booking['event'] as Map<String, dynamic>? ?? {};
    final ticketType =
        widget.booking['ticketType'] as Map<String, dynamic>? ?? {};
    final ticketCode = widget.booking['ticketCode'] as String? ?? '';
    final quantity = widget.booking['quantity'] as int? ?? 1;
    final totalPriceValue = parsePrice(widget.booking['totalPrice']);
    final startDate = DateTime.tryParse(event['startDate'] as String? ?? '');
    final location = event['location'] as String? ?? '';
    final eventName = event['name'] as String? ?? 'Event';
    final ticketName = ticketType['ticketName'] as String? ?? 'Ticket';

    final buffer = StringBuffer();
    buffer.writeln('Event: $eventName');
    buffer.writeln('Ticket: $ticketName × $quantity');
    if (startDate != null) {
      buffer.writeln(
        'Date: ${DateFormat('EEE, d MMM yyyy · HH:mm').format(startDate)}',
      );
    }
    if (location.isNotEmpty) buffer.writeln('Location: $location');
    buffer.writeln('Ticket Code: $ticketCode');
    buffer.writeln(
      'Total: ${totalPriceValue == 0.0 ? 'Free' : 'Br ${totalPriceValue.toStringAsFixed(2)}'}',
    );
    buffer.writeln('');
    buffer.writeln('Present this QR code at the entrance.');

    Share.share(buffer.toString(), subject: 'My ticket: $eventName');
  }

  Future<void> _saveTicketAsPdf(BuildContext context) async {
    final event = widget.booking['event'] as Map<String, dynamic>? ?? {};
    final ticketType =
        widget.booking['ticketType'] as Map<String, dynamic>? ?? {};
    final ticketCode = widget.booking['ticketCode'] as String? ?? '';
    final qrCode = widget.booking['qrCode'] as String? ?? '';
    final quantity = widget.booking['quantity'] as int? ?? 1;
    final totalPriceValue = parsePrice(widget.booking['totalPrice']);
    final paymentStatus =
        widget.booking['paymentStatus'] as String? ?? 'pending';
    final startDate = DateTime.tryParse(event['startDate'] as String? ?? '');
    final location = event['location'] as String? ?? '';
    final eventName = event['name'] as String? ?? 'Event';
    final ticketName = ticketType['ticketName'] as String? ?? 'Ticket';
    final qrData = _extractQrData(qrCode) ?? ticketCode;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Generating PDF…'),
        duration: Duration(seconds: 1),
      ),
    );

    try {
      final pdf = pw.Document();
      final qrImage = await _qrDataToPdfImage(qrData, 180);
      final statusLabel = _statusLabel(paymentStatus);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a6,
          margin: const pw.EdgeInsets.all(24),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  eventName,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Row(
                  children: [
                    pw.Text(
                      '$ticketName × $quantity',
                      style: const pw.TextStyle(fontSize: 12),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('E6F4EA'),
                        borderRadius: pw.BorderRadius.circular(12),
                      ),
                      child: pw.Text(
                        statusLabel,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                ),
                if (startDate != null) ...[
                  pw.SizedBox(height: 6),
                  pw.Text(
                    '${DateFormat('EEE, d MMM yyyy · HH:mm').format(startDate)}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
                if (location.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Location: $location',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
                pw.SizedBox(height: 12),
                pw.Text(
                  'Ticket Code: $ticketCode',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.Text(
                  totalPriceValue == 0.0
                      ? 'Total: Free'
                      : 'Total: Br ${totalPriceValue.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 11),
                ),
                pw.SizedBox(height: 16),
                if (qrImage != null)
                  pw.Center(child: pw.Image(qrImage, width: 180, height: 180)),
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    'Present this QR code at the entrance',
                    style: pw.TextStyle(
                      fontSize: 9,
                      color: PdfColor.fromHex('6B7280'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );

      final outputDir = await getTemporaryDirectory();
      final fileName =
          'ticket_${ticketCode.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}.pdf';
      final file = File('${outputDir.path}/$fileName');
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'My ticket: $eventName',
        text: 'Ticket for $eventName. Ticket code: $ticketCode',
      );

      if (context.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('PDF ready. You can save or share it.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not create PDF: $e')),
        );
      }
    }
  }

  Future<pw.ImageProvider?> _qrDataToPdfImage(String data, double size) async {
    try {
      final painter = QrPainter(
        data: data,
        version: QrVersions.auto,
        gapless: true,
      );
      final byteData = await painter.toImageData(size);
      if (byteData == null) return null;
      return pw.MemoryImage(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  /// Extract the ticketCode string from the stored QR code data URL (base64 PNG)
  /// or from the JSON payload that was encoded into the QR.
  String? _extractQrData(String qrCode) {
    if (qrCode.isEmpty) return null;
    // The QR data stored in DB is the JSON string that was encoded into the QR
    // The qrCode field is a base64 PNG data URL — we use the ticketCode directly
    // so just return null to fall back to ticketCode
    return null;
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'paid':
        return AppColors.goldPrimary;
      case 'free':
        return AppColors.goldPrimary;
      default:
        return AppColors.softGold;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'paid':
        return 'Paid';
      case 'free':
        return 'Free';
      default:
        return 'Pending Payment';
    }
  }
}

/// Dashed horizontal divider
class _DashedDivider extends StatelessWidget {
  const _DashedDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedLinePainter(color: color),
      size: const Size(double.infinity, 1),
      child: const SizedBox(height: 1, width: double.infinity),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 8.0;
    const dashSpace = 5.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dashWidth, 0), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
