import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

String? _extractYoutubeId(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final u = Uri.tryParse(s);
  if (u == null || !u.hasScheme) return null;
  final host = u.host.toLowerCase();
  if (host == 'youtu.be' && u.pathSegments.isNotEmpty) {
    return u.pathSegments.first;
  }
  if (host.contains('youtube.com')) {
    if (u.pathSegments.length >= 2 && u.pathSegments[0] == 'embed') {
      return u.pathSegments[1];
    }
    if (u.pathSegments.isNotEmpty &&
        u.pathSegments[0] == 'shorts' &&
        u.pathSegments.length >= 2) {
      return u.pathSegments[1];
    }
    final v = u.queryParameters['v'];
    if (v != null && v.isNotEmpty) return v;
  }
  return null;
}

String? _extractVimeoId(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final u = Uri.tryParse(s);
  if (u == null || !u.hasScheme) return null;
  if (!u.host.toLowerCase().contains('vimeo.com')) return null;
  final segs = u.pathSegments.where((e) => e.isNotEmpty).toList();
  if (segs.isEmpty) return null;
  if (segs.length >= 2 && segs[0] == 'video') {
    return RegExp(r'^\d+$').hasMatch(segs[1]) ? segs[1] : null;
  }
  final last = segs.last;
  return RegExp(r'^\d+$').hasMatch(last) ? last : null;
}

bool _looksLikeDirectVideoUrl(String url) {
  final lower = url.split('?').first.toLowerCase();
  return lower.endsWith('.mp4') ||
      lower.endsWith('.webm') ||
      lower.endsWith('.m3u8') ||
      lower.endsWith('.mov');
}

/// Plays admin-configured course promo URLs: YouTube / Vimeo embeds, direct MP4, or generic HTTPS in WebView.
class LmsPromoVideoSection extends StatefulWidget {
  const LmsPromoVideoSection({super.key, required this.url});

  final String url;

  @override
  State<LmsPromoVideoSection> createState() => _LmsPromoVideoSectionState();
}

class _LmsPromoVideoSectionState extends State<LmsPromoVideoSection> {
  WebViewController? _web;
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;
  bool _loading = true;
  _PromoMode _mode = _PromoMode.loading;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final resolved = resolveImageUrl(widget.url) ?? widget.url.trim();
    if (resolved.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No video URL';
        });
      }
      return;
    }

    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _loading = false;
          _mode = _PromoMode.fallbackLink;
        });
      }
      return;
    }

    final yt = _extractYoutubeId(resolved);
    if (yt != null) {
      final embed = Uri.parse(
        'https://www.youtube.com/embed/$yt?playsinline=1',
      );
      _web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..loadRequest(embed);
      if (mounted) {
        setState(() {
          _loading = false;
          _mode = _PromoMode.web;
        });
      }
      return;
    }

    final vm = _extractVimeoId(resolved);
    if (vm != null) {
      final embed = Uri.parse('https://player.vimeo.com/video/$vm');
      _web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..loadRequest(embed);
      if (mounted) {
        setState(() {
          _loading = false;
          _mode = _PromoMode.web;
        });
      }
      return;
    }

    if (_looksLikeDirectVideoUrl(resolved)) {
      final uri = Uri.tryParse(resolved);
      if (uri == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Invalid video URL';
          });
        }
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
          _mode = _PromoMode.chewie;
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
      return;
    }

    try {
      final uri = Uri.parse(resolved);
      if (uri.scheme != 'https' && uri.scheme != 'http') {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Use an http(s) video link';
          });
        }
        return;
      }
      _web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..loadRequest(uri);
      if (mounted) {
        setState(() {
          _loading = false;
          _mode = _PromoMode.web;
        });
      }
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

  Future<void> _openExternal() async {
    final u = Uri.tryParse(resolveImageUrl(widget.url) ?? widget.url);
    if (u == null) return;
    final ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open link')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          _error!,
          style: TextStyle(fontSize: 13, color: context.textSecondary),
        ),
      );
    }

    if (_mode == _PromoMode.fallbackLink) {
      return OutlinedButton.icon(
        onPressed: _openExternal,
        icon: const Icon(Icons.play_circle_outline_rounded, size: 22),
        label: const Text('Open promo video'),
      );
    }

    if (_mode == _PromoMode.chewie && _chewie != null && _video != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: _video!.value.aspectRatio > 0
              ? _video!.value.aspectRatio
              : 16 / 9,
          child: Chewie(controller: _chewie!),
        ),
      );
    }

    if (_mode == _PromoMode.web && _web != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: WebViewWidget(controller: _web!),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

enum _PromoMode { loading, web, chewie, fallbackLink }
