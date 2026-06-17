import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

/// Degrees within which the device is considered pointing at Qiblah (full-color Kaaba).
const double _qiblahAlignThresholdDeg = 10.0;

/// Grayscale color filter matrix (luminance).
const List<double> _grayscaleMatrix = [
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

class QiblahScreen extends ConsumerStatefulWidget {
  const QiblahScreen({super.key});

  @override
  ConsumerState<QiblahScreen> createState() => _QiblahScreenState();
}

class _QiblahScreenState extends ConsumerState<QiblahScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(locationPositionProvider.notifier).requestLocation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final qiblah = ref.watch(qiblahStateProvider);
    final positionAsync = ref.watch(locationPositionProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, r),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    SizedBox(height: r.hp(1)),
                    _buildCompass(context, r, qiblah),
                    SizedBox(height: r.hp(1)),
                    Text(
                      'Rotate your phone to get the correct direction',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: r.sp(14),
                        color: context.textSecondary,
                      ),
                    ),
                    SizedBox(height: r.hp(2)),
                    _buildDistanceCard(context, r, qiblah, positionAsync),
                    SizedBox(height: r.hp(2)),
                    _buildCalibrationGuide(context, r),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Text(
            'Qiblah',
            style: TextStyle(
              fontSize: r.sp(20),
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildCompass(BuildContext context, Responsive r, QiblahState qiblah) {
    const compassSize = 280.0;
    final angle = qiblah.angleToQiblah ?? 0.0;
    const lineLength = 100.0;
    const kaabaSize = 48.0;
    final isAligned =
        (qiblah.angleToQiblah ?? 180).abs() < _qiblahAlignThresholdDeg;

    return SizedBox(
      width: compassSize,
      height: compassSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Compass ring (thicker border for prominence)
          Container(
            width: compassSize,
            height: compassSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldFaint, width: 1),
              color: context.surfaceColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.055),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                  spreadRadius: -12,
                ),
              ],
            ),
            child: CustomPaint(
              painter: _CompassRingPainter(
                textColor: context.textPrimary,
                dividerColor: context.dividerColor,
              ),
            ),
          ),
          // Line from center to Qiblah direction + Kaaba on edge
          Transform.rotate(
            angle: angle * math.pi / 180,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 2,
                  height: lineLength,
                  color: context.textPrimary.withValues(alpha: 0.7),
                ),
                _buildKaabaImage(context, kaabaSize, isAligned),
              ],
            ),
          ),
          // Qiblah needle (device heading indicator)
          Transform.rotate(
            angle: angle * math.pi / 180,
            child: Icon(Icons.navigation, size: 72, color: AppColors.primary),
          ),
          if (!qiblah.hasCompass)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Text(
                'Compass not available',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: r.sp(12),
                  color: context.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildKaabaImage(BuildContext context, double size, bool isAligned) {
    final image = Image.asset(
      AssetPaths.kaaba,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        Icons.place,
        size: size,
        color: isAligned ? context.primaryColor : context.textSecondary,
      ),
    );
    if (isAligned) {
      return image;
    }
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
      child: image,
    );
  }

  Widget _buildDistanceCard(
    BuildContext context,
    Responsive r,
    QiblahState qiblah,
    AsyncValue<Position?> positionAsync,
  ) {
    String distanceText = '—';
    bool showOpenSettings = false;
    if (qiblah.hasLocation && qiblah.distanceKm != null) {
      final km = qiblah.distanceKm!;
      distanceText = km >= 1
          ? '${km.toStringAsFixed(0)} km'
          : '${(km * 1000).toStringAsFixed(0)} m';
    } else if (qiblah.locationError != null) {
      distanceText = 'Enable location';
      showOpenSettings = true;
    } else if (positionAsync.isLoading) {
      distanceText = 'Getting location…';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.dividerColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    color: context.primaryColor,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Distance to Makkah',
                    style: TextStyle(
                      fontSize: r.sp(16),
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 36),
                child: Text(
                  distanceText,
                  style: TextStyle(
                    fontSize: r.sp(16),
                    color: context.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showOpenSettings) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () {
                  ref.read(locationPositionProvider.notifier).requestLocation();
                },
                icon: Icon(
                  Icons.refresh,
                  size: 18,
                  color: context.primaryColor,
                ),
                label: Text(
                  'Retry',
                  style: TextStyle(color: context.primaryColor),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await openLocationSettings();
                },
                icon: Icon(
                  Icons.settings,
                  size: 18,
                  color: context.primaryColor,
                ),
                label: Text(
                  'Open settings',
                  style: TextStyle(color: context.primaryColor),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCalibrationGuide(BuildContext context, Responsive r) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 20, color: context.primaryColor),
              const SizedBox(width: 8),
              Text(
                'Calibration',
                style: TextStyle(
                  fontSize: r.sp(16),
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'For best accuracy, move your device in a figure-8 pattern in the air. Keep away from metal objects and magnets.',
            style: TextStyle(
              fontSize: r.sp(14),
              height: 1.4,
              color: context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompassRingPainter extends CustomPainter {
  _CompassRingPainter({required this.textColor, required this.dividerColor});

  final Color textColor;
  final Color dividerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 24;

    final tickPaint = Paint()
      ..color = dividerColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 36; i++) {
      final angle = (i * 10) * math.pi / 180;
      final innerR = radius - (i % 3 == 0 ? 12 : 6);
      final outerR = radius;
      canvas.drawLine(
        Offset(
          center.dx + innerR * math.sin(angle),
          center.dy - innerR * math.cos(angle),
        ),
        Offset(
          center.dx + outerR * math.sin(angle),
          center.dy - outerR * math.cos(angle),
        ),
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
