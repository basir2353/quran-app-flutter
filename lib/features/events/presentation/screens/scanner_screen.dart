import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../providers/events_provider.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );

  bool _isProcessing = false;
  _ScanResult? _lastResult;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    // Extract ticketCode from QR payload (JSON or plain string)
    // The backend encodes JSON: { "ticketCode": "...", "eventId": "...", "userId": "..." }
    String ticketCode = rawValue;
    if (rawValue.startsWith('{')) {
      try {
        final decoded = jsonDecode(rawValue) as Map<String, dynamic>;
        if (decoded.containsKey('ticketCode')) {
          ticketCode = decoded['ticketCode'] as String;
        }
      } catch (_) {
        // Fall back to raw value
      }
    }

    setState(() => _isProcessing = true);
    await _scannerController.stop();

    try {
      final result = await ref
          .read(scannerLoginProvider.notifier)
          .scan(ticketCode);
      final valid = result['valid'] as bool? ?? false;
      final message = result['message'] as String? ?? '';

      setState(() {
        _lastResult = _ScanResult(
          valid: valid,
          message: message,
          ticketCode: ticketCode,
          booking: valid ? result['booking'] as Map<String, dynamic>? : null,
        );
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _lastResult = const _ScanResult(
          valid: false,
          message: 'Scan failed. Try again.',
          ticketCode: '',
        );
        _isProcessing = false;
      });
    }
  }

  void _resumeScanning() {
    setState(() {
      _lastResult = null;
      _isProcessing = false;
    });
    _scannerController.start();
  }

  @override
  Widget build(BuildContext context) {
    final scannerState = ref.watch(scannerLoginProvider);

    if (!scannerState.isLoggedIn) {
      // Redirect to login if not authenticated
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.go('/scanner/login'),
      );
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final eventName =
        (scannerState.scannerInfo?['event']?['name'] as String?) ?? 'Event';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          children: [
            const Text('Scan Ticket', style: TextStyle(fontSize: 16)),
            Text(
              eventName,
              style: const TextStyle(fontSize: 12, color: AppColors.textHint),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ref.read(scannerLoginProvider.notifier).logout();
              context.go('/scanner/login');
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Camera view
          if (_lastResult == null)
            MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
              overlayBuilder: (context, constraints) => _ScannerOverlay(),
            ),

          // Result overlay
          if (_lastResult != null)
            _ResultOverlay(result: _lastResult!, onScanAgain: _resumeScanning),

          // Processing indicator
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Verifying ticket…',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Scan result model ──────────────────────────────────────────────────────
class _ScanResult {
  const _ScanResult({
    required this.valid,
    required this.message,
    required this.ticketCode,
    this.booking,
  });
  final bool valid;
  final String message;
  final String ticketCode;
  final Map<String, dynamic>? booking;
}

// ─── Scanner viewfinder overlay ────────────────────────────────────────────
class _ScannerOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Dark overlay with hole
        ColorFiltered(
          colorFilter: const ColorFilter.mode(Colors.black54, BlendMode.srcOut),
          child: Stack(
            children: [
              Container(color: Colors.transparent),
              Center(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Corner borders
        Center(
          child: SizedBox(
            width: 260,
            height: 260,
            child: CustomPaint(painter: _CornerPainter()),
          ),
        ),
        // Instruction text
        Positioned(
          bottom: 100,
          left: 0,
          right: 0,
          child: Column(
            children: [
              const Icon(
                Icons.qr_code_scanner,
                color: Colors.white70,
                size: 28,
              ),
              const SizedBox(height: 8),
              Text(
                'Align QR code within the frame',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.goldPrimary
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const cornerLength = 30.0;
    const r = 20.0;

    // Top-left
    canvas.drawLine(
      const Offset(r, 0),
      const Offset(r + cornerLength, 0),
      paint,
    );
    canvas.drawLine(
      const Offset(0, r),
      const Offset(0, r + cornerLength),
      paint,
    );
    // Top-right
    canvas.drawLine(
      Offset(size.width - r, 0),
      Offset(size.width - r - cornerLength, 0),
      paint,
    );
    canvas.drawLine(
      Offset(size.width, r),
      Offset(size.width, r + cornerLength),
      paint,
    );
    // Bottom-left
    canvas.drawLine(
      Offset(0, size.height - r),
      Offset(0, size.height - r - cornerLength),
      paint,
    );
    canvas.drawLine(
      Offset(r, size.height),
      Offset(r + cornerLength, size.height),
      paint,
    );
    // Bottom-right
    canvas.drawLine(
      Offset(size.width, size.height - r),
      Offset(size.width, size.height - r - cornerLength),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - r, size.height),
      Offset(size.width - r - cornerLength, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}

// ─── Scan result full-screen overlay ───────────────────────────────────────
class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({required this.result, required this.onScanAgain});
  final _ScanResult result;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bgColor = result.valid
        ? const Color(0xFF1B5E20)
        : const Color(0xFFB71C1C);
    final iconData = result.valid ? Icons.check_circle : Icons.cancel;
    final booking = result.booking;

    return Container(
      color: bgColor,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(iconData, size: 96, color: Colors.white),
                const SizedBox(height: 24),
                Text(
                  result.message,
                  style: textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (booking != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _DetailRow('Event', booking['event'] as String? ?? ''),
                        _DetailRow(
                          'Ticket',
                          booking['ticketType'] as String? ?? '',
                        ),
                        _DetailRow('Qty', '${booking['quantity'] ?? 1}'),
                        _DetailRow(
                          'Code',
                          booking['ticketCode'] as String? ?? '',
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 36),
                ElevatedButton.icon(
                  onPressed: onScanAgain,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan Next Ticket'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: bgColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
