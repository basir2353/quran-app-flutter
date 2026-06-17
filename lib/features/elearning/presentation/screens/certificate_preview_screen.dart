import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import '../providers/lms_providers.dart';

/// Writes PDF [bytes] to a temp file and opens the share sheet (always as `application/pdf`).
Future<void> shareCertificatePdfBytes(
  List<int> bytes,
  String courseTitle,
) async {
  if (bytes.isEmpty) return;
  final dir = await getTemporaryDirectory();
  var base = courseTitle.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  base = base.replaceAll(RegExp(r'\s+'), '_');
  if (base.isEmpty) base = 'certificate';
  if (base.length > 80) base = base.substring(0, 80);
  final path =
      '${dir.path}/${base}_${DateTime.now().millisecondsSinceEpoch}.pdf';
  final file = File(path);
  await file.writeAsBytes(bytes);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      text: 'Certificate: $courseTitle',
    ),
  );
}

/// Full-screen certificate view: PDF preview (pinch-zoom) with share as PDF.
class CertificatePreviewScreen extends ConsumerStatefulWidget {
  const CertificatePreviewScreen({
    super.key,
    required this.enrollmentId,
    required this.courseTitle,
  });

  final String enrollmentId;
  final String courseTitle;

  @override
  ConsumerState<CertificatePreviewScreen> createState() =>
      _CertificatePreviewScreenState();
}

class _CertificatePreviewScreenState
    extends ConsumerState<CertificatePreviewScreen> {
  PdfControllerPinch? _pdf;
  Uint8List? _bytes;
  String? _error;
  bool _loading = true;
  bool _shareBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.enrollmentId.trim();
    if (id.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Missing enrollment.';
        });
      }
      return;
    }
    try {
      final service = ref.read(lmsServiceProvider);
      final bytes = await service.downloadCertificatePdf(id);
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'Empty certificate.';
        });
        return;
      }
      final u8 = Uint8List.fromList(bytes);
      setState(() {
        _bytes = u8;
        _pdf = PdfControllerPinch(document: PdfDocument.openData(u8));
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceAll('Exception:', '').trim();
      });
    }
  }

  Future<void> _onShare() async {
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty) return;
    setState(() => _shareBusy = true);
    try {
      await shareCertificatePdfBytes(bytes, widget.courseTitle);
    } finally {
      if (mounted) setState(() => _shareBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1a1a1a),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2a2a2a),
        foregroundColor: Colors.white,
        title: Text(
          widget.courseTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (_bytes != null && _bytes!.isNotEmpty)
            IconButton(
              onPressed: _shareBusy ? null : _onShare,
              icon: _shareBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.share_rounded),
              tooltip: 'Share as PDF',
            ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Colors.red.shade300,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, height: 1.35),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _load();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final pdf = _pdf;
    if (pdf == null) {
      return const Center(
        child: Text(
          'Nothing to display',
          style: TextStyle(color: Colors.white54),
        ),
      );
    }
    return ColoredBox(
      color: const Color(0xFF2c2c2c),
      child: PdfViewPinch(controller: pdf, scrollDirection: Axis.vertical),
    );
  }
}
