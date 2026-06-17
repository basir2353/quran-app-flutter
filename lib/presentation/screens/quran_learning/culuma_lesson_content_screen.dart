import 'dart:typed_data';

import 'package:chewie/chewie.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';

/// In-app viewer for a single Culuma course lesson (no external browser).
class CulumaLessonContentScreen extends StatefulWidget {
  const CulumaLessonContentScreen({
    super.key,
    required this.title,
    required this.contentType,
    required this.dio,
    this.contentUrl,
    this.textContent,
  });

  final String title;
  final String contentType;
  final Dio dio;
  final String? contentUrl;
  final String? textContent;

  @override
  State<CulumaLessonContentScreen> createState() =>
      _CulumaLessonContentScreenState();
}

class _CulumaLessonContentScreenState extends State<CulumaLessonContentScreen> {
  Future<Map<String, String>> _authHeaders() async {
    final token = await AuthStorage().getAnyQuranLearningToken();
    if (token == null || token.isEmpty) return {};
    return {'Authorization': 'Bearer $token'};
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.contentType.toLowerCase();
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: context.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
          ),
        ),
      ),
      body: switch (t) {
        'text' => _TextLessonBody(text: widget.textContent ?? ''),
        'image' => _NetworkImageBody(
          dio: widget.dio,
          url: resolveCulumaMediaUrl(widget.contentUrl),
        ),
        'pdf' => _PdfLessonBody(
          dio: widget.dio,
          url: resolveCulumaMediaUrl(widget.contentUrl),
        ),
        'video' => _VideoLessonBody(
          url: resolveCulumaMediaUrl(widget.contentUrl),
          headersLoader: _authHeaders,
        ),
        'audio' => _AudioLessonBody(
          url: resolveCulumaMediaUrl(widget.contentUrl),
          headersLoader: _authHeaders,
        ),
        _ => _UnsupportedBody(contentType: widget.contentType),
      },
    );
  }
}

class _TextLessonBody extends StatelessWidget {
  const _TextLessonBody({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SelectableText(
        text,
        style: TextStyle(
          color: context.textPrimary,
          height: 1.55,
          fontSize: 16,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _UnsupportedBody extends StatelessWidget {
  const _UnsupportedBody({required this.contentType});
  final String contentType;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'This lesson type (“$contentType”) is not supported for in-app viewing yet.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.textSecondary,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _NetworkImageBody extends StatefulWidget {
  const _NetworkImageBody({required this.dio, required this.url});
  final Dio dio;
  final String url;

  @override
  State<_NetworkImageBody> createState() => _NetworkImageBodyState();
}

class _NetworkImageBodyState extends State<_NetworkImageBody> {
  Uint8List? _bytes;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final u = widget.url.trim();
    if (u.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final res = await widget.dio.get<List<int>>(
        u,
        options: Options(
          responseType: ResponseType.bytes,
          validateStatus: (s) => s != null && s < 500,
        ),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) throw Exception('Empty image');
      if (!mounted) return;
      setState(() {
        _bytes = Uint8List.fromList(raw);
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
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_bytes == null) {
      return const Center(child: Text('No image.'));
    }
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 4,
      child: Center(child: Image.memory(_bytes!, fit: BoxFit.contain)),
    );
  }
}

class _PdfLessonBody extends StatefulWidget {
  const _PdfLessonBody({required this.dio, required this.url});
  final Dio dio;
  final String url;

  @override
  State<_PdfLessonBody> createState() => _PdfLessonBodyState();
}

class _PdfLessonBodyState extends State<_PdfLessonBody> {
  PdfControllerPinch? _pdf;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final u = widget.url.trim();
    if (u.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final res = await widget.dio.get<List<int>>(
        u,
        options: Options(responseType: ResponseType.bytes),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) throw Exception('Empty PDF');
      final bytes = Uint8List.fromList(raw);
      if (!mounted) return;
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
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    final c = _pdf;
    if (c == null) {
      return const Center(child: Text('No PDF.'));
    }
    return PdfViewPinch(controller: c);
  }
}

class _VideoLessonBody extends StatefulWidget {
  const _VideoLessonBody({required this.url, required this.headersLoader});
  final String url;
  final Future<Map<String, String>> Function() headersLoader;

  @override
  State<_VideoLessonBody> createState() => _VideoLessonBodyState();
}

class _VideoLessonBodyState extends State<_VideoLessonBody> {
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
    final u = widget.url.trim();
    if (u.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final uri = Uri.tryParse(u);
    if (uri == null) {
      if (mounted) setState(() => _error = 'Invalid URL');
      return;
    }
    try {
      final headers = await widget.headersLoader();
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
      return const Center(child: CircularProgressIndicator());
    }
    return ColoredBox(
      color: Colors.black,
      child: Chewie(controller: _chewie!),
    );
  }
}

class _AudioLessonBody extends StatefulWidget {
  const _AudioLessonBody({required this.url, required this.headersLoader});
  final String url;
  final Future<Map<String, String>> Function() headersLoader;

  @override
  State<_AudioLessonBody> createState() => _AudioLessonBodyState();
}

class _AudioLessonBodyState extends State<_AudioLessonBody> {
  final AudioPlayer _player = AudioPlayer();
  String? _error;
  bool _loading = true;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final u = widget.url.trim();
    if (u.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final headers = await widget.headersLoader();
      await _player.setUrl(u, headers: headers.isEmpty ? null : headers);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _ready = true;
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
    _player.dispose();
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
    if (_loading || !_ready) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.headphones_rounded, size: 64, color: context.primaryColor),
          const SizedBox(height: 24),
          StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snap) {
              final playing = snap.data?.playing ?? false;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    iconSize: 48,
                    onPressed: () {
                      if (playing) {
                        _player.pause();
                      } else {
                        _player.play();
                      }
                    },
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          StreamBuilder<Duration?>(
            stream: _player.positionStream,
            initialData: Duration.zero,
            builder: (context, posSnap) {
              final pos = posSnap.data ?? Duration.zero;
              final dur = _player.duration ?? Duration.zero;
              final totalMs = dur.inMilliseconds <= 0 ? 1 : dur.inMilliseconds;
              final frac = pos.inMilliseconds / totalMs;
              return Column(
                children: [
                  Slider(
                    value: frac.clamp(0.0, 1.0),
                    onChanged: (v) {
                      final ms = (v * totalMs).round();
                      _player.seek(Duration(milliseconds: ms));
                    },
                  ),
                  Text(
                    '${_fmt(pos)} / ${_fmt(dur)}',
                    style: TextStyle(
                      color: context.textSecondary,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$m:$s';
    }
    return '$m:$s';
  }
}
