import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/branding/app_branding.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  final VoidCallback onInitialized;

  const SplashScreen({super.key, required this.onInitialized});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  String _statusMessage = 'Loading...';
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _scaleAnimation = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      final startTime = DateTime.now();
      const minSplashDuration = Duration(seconds: 2);

      setState(() => _statusMessage = 'Initializing database...');

      await ref.read(appBrandingProvider.future);
      await ref.read(dataInitializationProvider.future);

      setState(() => _statusMessage = 'Ready!');

      final elapsed = DateTime.now().difference(startTime);
      if (elapsed < minSplashDuration) {
        await Future.delayed(minSplashDuration - elapsed);
      }

      widget.onInitialized();
    } catch (e) {
      setState(() {
        _hasError = true;
        _statusMessage = 'Error: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branding = ref.watch(appBrandingProvider);
    final remoteUrl = branding.maybeWhen(
      data: (b) => b.resolvedMobileLogoUrl,
      orElse: () => null,
    );

    Widget splashArt() {
      if (remoteUrl != null && remoteUrl.isNotEmpty) {
        return CachedNetworkImage(
          imageUrl: remoteUrl,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          fadeInDuration: Duration.zero,
          placeholder: (context, _) => Image.asset(
            AssetPaths.splashScreen,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
          ),
          errorWidget: (context, url, _) => Image.asset(
            AssetPaths.splashScreen,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
          ),
        );
      }
      return Image.asset(
        AssetPaths.splashScreen,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        gaplessPlayback: true,
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: splashArt(),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: _hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _statusMessage,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 13,
                              shadows: const [
                                Shadow(blurRadius: 8, color: Color(0xCCFFFFFF)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () {
                              setState(() {
                                _hasError = false;
                                _statusMessage = 'Retrying...';
                              });
                              _initializeApp();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.goldPrimary,
                              foregroundColor: AppColors.textPrimary,
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: AppColors.goldDeep,
                              backgroundColor: AppColors.goldFaint.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _statusMessage,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              shadows: const [
                                Shadow(blurRadius: 6, color: Color(0xE6FEFCF8)),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
