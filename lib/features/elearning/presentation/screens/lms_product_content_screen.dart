import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import '../providers/lms_providers.dart';

/// In-app viewer for purchased LMS products (PDF, image, video). No external browser.
class LmsProductContentScreen extends ConsumerStatefulWidget {
  const LmsProductContentScreen({
    super.key,
    required this.title,
    required this.url,
    this.mimeType,
    this.fileName,
  });

  final String title;
  final String url;
  final String? mimeType;
  final String? fileName;

  static String materialKind(String? mime, String? name) {
    final m = (mime ?? '').toLowerCase().trim();
    final f = (name ?? '').toLowerCase().trim();
    if (m.startsWith('video/') ||
        f.endsWith('.mp4') ||
        f.endsWith('.webm') ||
        f.endsWith('.mov') ||
        f.endsWith('.m4v')) {
      return 'video';
    }
    if (m.startsWith('image/') ||
        f.endsWith('.png') ||
        f.endsWith('.jpg') ||
        f.endsWith('.jpeg') ||
        f.endsWith('.gif') ||
        f.endsWith('.webp') ||
        f.endsWith('.bmp')) {
      return 'image';
    }
    return 'pdf';
  }

  @override
  ConsumerState<LmsProductContentScreen> createState() =>
      _LmsProductContentScreenState();
}

class _LmsProductContentScreenState
    extends ConsumerState<LmsProductContentScreen> {
  /// Filled when PDF finishes loading (used for save without re-fetching).
  Uint8List? _pdfBytes;
  bool _saveBusy = false;

  String _safeMaterialBaseName() {
    String? stem;
    final fn = widget.fileName?.trim();
    if (fn != null && fn.isNotEmpty) {
      stem = p.basename(fn);
      final dot = stem.lastIndexOf('.');
      if (dot > 0) stem = stem.substring(0, dot);
    }
    stem ??= widget.title.trim();
    if (stem.isEmpty) stem = 'material';
    var s = stem.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    s = s.replaceAll(RegExp(r'\s+'), '_');
    if (s.length > 80) s = s.substring(0, 80);
    return s.isEmpty ? 'material_${DateTime.now().millisecondsSinceEpoch}' : s;
  }

  String? _extensionFromFileName() {
    final fn = widget.fileName?.trim();
    if (fn == null || fn.isEmpty) return null;
    final base = p.basename(fn);
    final dot = base.lastIndexOf('.');
    if (dot <= 0 || dot == base.length - 1) return null;
    return base.substring(dot).toLowerCase();
  }

  String _defaultExtensionForKind(String kind) {
    switch (kind) {
      case 'video':
        return '.mp4';
      case 'image':
        return '.jpg';
      default:
        return '.pdf';
    }
  }

  Future<void> _saveToAppFolder(String kind, String resolvedUrl) async {
    if (_saveBusy) return;
    setState(() => _saveBusy = true);
    try {
      Uint8List bytes;
      if (kind == 'pdf') {
        final b = _pdfBytes;
        if (b == null || b.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('PDF is still loading.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }
        bytes = b;
      } else {
        final svc = ref.read(lmsServiceProvider);
        bytes = await svc.fetchPdfBytes(resolvedUrl);
        if (bytes.isEmpty) throw Exception('Empty file');
      }

      final root = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(root.path, 'lms_products'));
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }

      final ext = _extensionFromFileName() ?? _defaultExtensionForKind(kind);
      final base = _safeMaterialBaseName();
      var outName = '$base$ext';
      var outPath = p.join(folder.path, outName);
      var n = 0;
      while (await File(outPath).exists()) {
        n++;
        outName = '${base}_$n$ext';
        outPath = p.join(folder.path, outName);
      }
      await File(outPath).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved as “$outName” in app storage.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not download: ${e.toString().replaceAll('Exception:', '').trim()}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saveBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolved = resolveImageUrl(widget.url) ?? widget.url;
    final kind = LmsProductContentScreen.materialKind(
      widget.mimeType,
      widget.fileName,
    );

    final canDownloadPdf = kind == 'pdf' && _pdfBytes != null;
    final showDownload = kind != 'pdf' || canDownloadPdf;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (showDownload)
            IconButton(
              tooltip: 'Download',
              onPressed: _saveBusy
                  ? null
                  : () => _saveToAppFolder(kind, resolved),
              icon: _saveBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    )
                  : const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: switch (kind) {
        'image' => _ProductImageBody(url: resolved),
        'video' => _ProductVideoBody(url: resolved),
        _ => _ProductPdfBody(
          url: resolved,
          fileNameHint: widget.fileName,
          onBytesLoaded: (b) {
            if (mounted) setState(() => _pdfBytes = b);
          },
        ),
      },
    );
  }
}

class _ProductImageBody extends StatefulWidget {
  const _ProductImageBody({required this.url});
  final String url;

  @override
  State<_ProductImageBody> createState() => _ProductImageBodyState();
}

class _ProductImageBodyState extends State<_ProductImageBody> {
  Map<String, String>? _headers;

  @override
  void initState() {
    super.initState();
    _loadHeaders();
  }

  Future<void> _loadHeaders() async {
    final token = await AuthStorage().getToken();
    if (!mounted) return;
    setState(() {
      if (token != null && token.isNotEmpty) {
        _headers = {'Authorization': 'Bearer $token'};
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 4,
      child: Center(
        child: CachedNetworkImage(
          imageUrl: widget.url,
          httpHeaders: _headers,
          fit: BoxFit.contain,
          placeholder: (_, _) => const Padding(
            padding: EdgeInsets.all(48),
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          errorWidget: (_, _, _) => Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load image.',
              style: TextStyle(color: context.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductVideoBody extends StatefulWidget {
  const _ProductVideoBody({required this.url});
  final String url;

  @override
  State<_ProductVideoBody> createState() => _ProductVideoBodyState();
}

class _ProductVideoBodyState extends State<_ProductVideoBody> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) {
      if (mounted) setState(() => _error = 'Invalid video URL');
      return;
    }
    try {
      final token = await AuthStorage().getToken();
      final headers = <String, String>{};
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final v = VideoPlayerController.networkUrl(uri, httpHeaders: headers);
      await v.initialize();
      if (!mounted) {
        await v.dispose();
        return;
      }
      final ar = v.value.aspectRatio;
      _video = v;
      _chewie = ChewieController(
        videoPlayerController: v,
        autoPlay: false,
        looping: false,
        aspectRatio: ar > 0 ? ar : 16 / 9,
        showControls: true,
      );
      setState(() {
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_loading || _chewie == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _video!.value.aspectRatio > 0
            ? _video!.value.aspectRatio
            : 16 / 9,
        child: Chewie(controller: _chewie!),
      ),
    );
  }
}

class _ProductPdfBody extends ConsumerStatefulWidget {
  const _ProductPdfBody({
    required this.url,
    this.fileNameHint,
    this.onBytesLoaded,
  });
  final String url;
  final String? fileNameHint;
  final ValueChanged<Uint8List>? onBytesLoaded;

  @override
  ConsumerState<_ProductPdfBody> createState() => _ProductPdfBodyState();
}

class _ProductPdfBodyState extends ConsumerState<_ProductPdfBody> {
  PdfControllerPinch? _pdf;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final svc = ref.read(lmsServiceProvider);
      final bytes = await svc.fetchPdfBytes(widget.url);
      if (bytes.isEmpty) throw Exception('Empty PDF');
      if (!mounted) return;
      widget.onBytesLoaded?.call(bytes);
      setState(() {
        _pdf = PdfControllerPinch(document: PdfDocument.openData(bytes));
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textSecondary),
          ),
        ),
      );
    }
    if (_loading || _pdf == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    return PdfViewPinch(controller: _pdf!, scrollDirection: Axis.vertical);
  }
}
