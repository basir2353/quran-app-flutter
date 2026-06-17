import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/sadaqa_recipient_groups_provider.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Confetti particle model
// ─────────────────────────────────────────────────────────────────────────────

class _Particle {
  final double x;
  final double startY; // –0.3 … 0 (above screen)
  final double speed; // relative fall speed multiplier
  final Color color;
  final double size;
  final int shape; // 0=heart, 1=circle, 2=rect, 3=diamond
  final double startRotation;
  final double rotSpeed;
  final double swayAmplitude;
  final double swayOffset;

  const _Particle({
    required this.x,
    required this.startY,
    required this.speed,
    required this.color,
    required this.size,
    required this.shape,
    required this.startRotation,
    required this.rotSpeed,
    required this.swayAmplitude,
    required this.swayOffset,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

class DonationSuccessScreen extends ConsumerStatefulWidget {
  const DonationSuccessScreen({
    super.key,
    required this.amount,
    required this.currency,
    required this.recipientName,
    this.courseEnrollment = false,
    this.coinPurchase = false,
    this.coinsAdded,
    this.sadaqaRecurring = false,
    this.recurringScheduleSummary,
    this.sadaqaRecipientsForGroupSave,
  });

  final double amount;
  final String currency;
  final String recipientName;

  /// When true, copy & actions target E-Learning (course paid + enrolled).
  final bool courseEnrollment;

  /// When true, copy & actions target the coin wallet (LMS).
  final bool coinPurchase;
  final int? coinsAdded;

  /// Sadaqa flow completed as a recurring plan (schedule in [recurringScheduleSummary]).
  final bool sadaqaRecurring;
  final String? recurringScheduleSummary;

  /// When set, user can save these beneficiaries as a named group on this device.
  final List<Map<String, dynamic>>? sadaqaRecipientsForGroupSave;

  @override
  ConsumerState<DonationSuccessScreen> createState() =>
      _DonationSuccessScreenState();
}

class _DonationSuccessScreenState extends ConsumerState<DonationSuccessScreen>
    with TickerProviderStateMixin {
  // Checkmark animations
  late final AnimationController _circleCtrl;
  late final AnimationController _checkCtrl;
  late final AnimationController _rippleCtrl;
  late final AnimationController _contentCtrl;

  late final Animation<double> _circleAnim;
  late final Animation<double> _checkAnim;
  late final Animation<double> _rippleAnim;
  late final Animation<double> _rippleOpacity;
  late final Animation<double> _contentFade;
  late final Animation<Offset> _contentSlide;

  // Confetti animation (looping)
  late final AnimationController _confettiCtrl;

  late final List<_Particle> _particles;

  static const _confettiColors = [
    AppColors.goldPrimary,
    AppColors.goldDeep,
    AppColors.softGold,
    AppColors.bgSubtle,
    AppColors.softGoldFaint,
  ];

  @override
  void initState() {
    super.initState();

    // Checkmark animation chain
    _circleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _contentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _circleAnim = CurvedAnimation(parent: _circleCtrl, curve: Curves.easeOut);
    _checkAnim = CurvedAnimation(
      parent: _checkCtrl,
      curve: Curves.easeOutCubic,
    );
    _rippleAnim = CurvedAnimation(parent: _rippleCtrl, curve: Curves.easeOut);
    _rippleOpacity = Tween<double>(
      begin: 0.5,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _rippleCtrl, curve: Curves.easeOut));
    _contentFade = CurvedAnimation(parent: _contentCtrl, curve: Curves.easeOut);
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _contentCtrl, curve: Curves.easeOut));

    _circleCtrl.forward().whenComplete(() {
      _checkCtrl.forward().whenComplete(() {
        _rippleCtrl.forward();
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _contentCtrl.forward();
        });
      });
    });

    // Confetti looping animation – each loop takes 3.5 s
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    )..repeat();

    // Generate particles
    final rng = math.Random(42);
    _particles = List.generate(60, (i) {
      return _Particle(
        x: rng.nextDouble(),
        startY: -rng.nextDouble() * 0.6, // stagger start above screen
        speed: 0.6 + rng.nextDouble() * 0.8,
        color: _confettiColors[rng.nextInt(_confettiColors.length)],
        size: 7 + rng.nextDouble() * 10,
        shape: rng.nextInt(4),
        startRotation: rng.nextDouble() * math.pi * 2,
        rotSpeed: (rng.nextDouble() - 0.5) * 4,
        swayAmplitude: 0.02 + rng.nextDouble() * 0.04,
        swayOffset: rng.nextDouble() * math.pi * 2,
      );
    });
  }

  @override
  void dispose() {
    _circleCtrl.dispose();
    _checkCtrl.dispose();
    _rippleCtrl.dispose();
    _contentCtrl.dispose();
    _confettiCtrl.dispose();
    super.dispose();
  }

  String _formatAmount() {
    final symbol = _currencySymbol(widget.currency);
    final v = widget.amount;
    final formatted = v == v.truncateToDouble()
        ? v.toInt().toString()
        : v.toStringAsFixed(2);
    final parts = formatted.split('.');
    final intPart = parts[0];
    final buf = StringBuffer(symbol);
    for (int i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
      buf.write(intPart[i]);
    }
    if (parts.length > 1) buf.write('.${parts[1]}');
    return buf.toString();
  }

  String _currencySymbol(String code) {
    switch (code.toUpperCase()) {
      case 'GBP':
        return '£';
      case 'ETB':
        return 'Br ';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'SAR':
        return '﷼';
      default:
        return '$code ';
    }
  }

  Future<void> _showSaveRecipientGroupDialog() async {
    final list = widget.sadaqaRecipientsForGroupSave;
    if (list == null || list.isEmpty) return;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _NameSadaqaGroupDialog(),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await ref
        .read(sadaqaRecipientGroupsProvider.notifier)
        .addGroup(name, list.map((e) => Map<String, dynamic>.from(e)).toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved “$name”. Choose it next time under Sadaqa → Donate.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.backgroundColor;
    final textPrimary = context.textPrimary;
    final textSecondary = context.textSecondary;
    final primary = context.primaryColor;
    final primaryLight = primary.withValues(alpha: 0.12);

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          // ── Confetti layer (behind everything) ─────────────────────────
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _confettiCtrl,
              builder: (context, _) {
                return CustomPaint(
                  painter: _ConfettiPainter(
                    particles: _particles,
                    progress: _confettiCtrl.value,
                  ),
                );
              },
            ),
          ),

          // ── Main content ────────────────────────────────────────────────
          SafeArea(
            child: Column(
              children: [
                // Title row
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        widget.coinPurchase
                            ? 'Payment complete'
                            : widget.courseEnrollment
                            ? 'Enrollment complete'
                            : 'Thank you for help',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          icon: const Icon(Icons.close_rounded),
                          color: textSecondary,
                          onPressed: () {
                            if (widget.coinPurchase) {
                              context.go('/coins');
                            } else if (widget.courseEnrollment) {
                              context.go('/e-learning?tab=my-courses');
                            } else {
                              context.go('/home');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // ── Animated circle + checkmark ──────────────────────
                      SizedBox(
                        width: 180,
                        height: 180,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _circleAnim,
                            _checkAnim,
                            _rippleAnim,
                          ]),
                          builder: (context, _) {
                            return CustomPaint(
                              painter: _SuccessPainter(
                                circleProgress: _circleAnim.value,
                                checkProgress: _checkAnim.value,
                                rippleProgress: _rippleAnim.value,
                                rippleOpacity: _rippleOpacity.value,
                                primary: primary,
                                primaryLight: primaryLight,
                                bgColor: bg,
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 42),

                      // ── Animated text content ─────────────────────────────
                      FadeTransition(
                        opacity: _contentFade,
                        child: SlideTransition(
                          position: _contentSlide,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(22),
                              decoration: premiumCardDecoration(radius: 26),
                              child: Column(
                                children: [
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: textPrimary,
                                        height: 1.35,
                                      ),
                                      children: widget.coinPurchase
                                          ? [
                                              const TextSpan(text: 'You paid '),
                                              TextSpan(text: _formatAmount()),
                                              const TextSpan(text: '\nfor '),
                                              TextSpan(
                                                text:
                                                    '«${widget.recipientName}»',
                                              ),
                                              if (widget.coinsAdded != null &&
                                                  widget.coinsAdded! > 0)
                                                TextSpan(
                                                  text:
                                                      '\n${widget.coinsAdded} coins added to your wallet.',
                                                ),
                                            ]
                                          : widget.courseEnrollment
                                          ? [
                                              const TextSpan(text: 'You paid '),
                                              TextSpan(text: _formatAmount()),
                                              const TextSpan(
                                                text: '\nfor course ',
                                              ),
                                              TextSpan(
                                                text:
                                                    '«${widget.recipientName}»',
                                              ),
                                            ]
                                          : widget.sadaqaRecurring
                                          ? [
                                              const TextSpan(
                                                text:
                                                    'Your recurring donation of ',
                                              ),
                                              TextSpan(text: _formatAmount()),
                                              const TextSpan(text: '\nfor '),
                                              TextSpan(
                                                text:
                                                    '«${widget.recipientName}»',
                                              ),
                                              if (widget.recurringScheduleSummary !=
                                                      null &&
                                                  widget
                                                      .recurringScheduleSummary!
                                                      .isNotEmpty)
                                                TextSpan(
                                                  text:
                                                      '\n(${widget.recurringScheduleSummary})',
                                                  style: TextStyle(
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.w600,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                            ]
                                          : [
                                              const TextSpan(text: 'We sent '),
                                              TextSpan(text: _formatAmount()),
                                              const TextSpan(text: '\nto '),
                                              TextSpan(
                                                text:
                                                    '«${widget.recipientName}»',
                                              ),
                                            ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    widget.coinPurchase
                                        ? 'Thank you. You can use coins for instructor study materials in E-Learning.'
                                        : widget.courseEnrollment
                                        ? 'You\'re enrolled! Open My Courses to start learning.\nMay Allah bless your studies.'
                                        : widget.sadaqaRecurring
                                        ? 'Your plan is saved with the schedule you chose.\nMay Allah accept your sadaqah and bless you with abundant reward.'
                                        : 'May Allah accept your sadaqah and\nbless you with abundant reward.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: textSecondary,
                                      height: 1.55,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Save Sadaqa group (optional) ─────────────────────────
                if (widget.sadaqaRecipientsForGroupSave != null &&
                    widget.sadaqaRecipientsForGroupSave!.isNotEmpty)
                  FadeTransition(
                    opacity: _contentFade,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => _showSaveRecipientGroupDialog(),
                          icon: const Icon(Icons.group_add_outlined, size: 20),
                          label: const Text('Save recipients as a group'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primary,
                            side: BorderSide(
                              color: primary.withValues(alpha: 0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // ── Done button ───────────────────────────────────────────
                FadeTransition(
                  opacity: _contentFade,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () {
                          if (widget.coinPurchase) {
                            context.go('/coins');
                          } else if (widget.courseEnrollment) {
                            context.go('/e-learning?tab=my-courses');
                          } else {
                            context.go('/home');
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Done',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Owns its [TextEditingController] so the controller is not disposed while the
/// dialog route is still tearing down (avoids framework assertions).
class _NameSadaqaGroupDialog extends StatefulWidget {
  const _NameSadaqaGroupDialog();

  @override
  State<_NameSadaqaGroupDialog> createState() => _NameSadaqaGroupDialogState();
}

class _NameSadaqaGroupDialogState extends State<_NameSadaqaGroupDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Name this group'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(
          hintText: 'e.g. Monthly family support',
          border: OutlineInputBorder(),
        ),
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (_) => _trySave(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _trySave, child: const Text('Save')),
      ],
    );
  }

  void _trySave() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Confetti painter
// ─────────────────────────────────────────────────────────────────────────────

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.particles, required this.progress});

  final List<_Particle> particles;
  final double progress; // 0–1, looping

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      // y travels from startY (negative, above screen) to 1.1 (below screen)
      final rawY = p.startY + (1.1 - p.startY) * (progress * p.speed);
      // Wrap so particles recycle at the bottom
      final y = ((rawY % 1.4) + 1.4) % 1.4; // 0..1.4
      if (y > 1.1) continue; // off screen — skip draw

      final px =
          (p.x +
              math.sin(progress * math.pi * 2 * p.speed + p.swayOffset) *
                  p.swayAmplitude) *
          size.width;
      final py = y * size.height;
      final rot = p.startRotation + progress * p.rotSpeed * math.pi * 2;

      final paint = Paint()..color = p.color.withValues(alpha: 0.88);

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(rot);

      switch (p.shape) {
        case 0: // heart
          _drawHeart(canvas, paint, p.size);
        case 1: // circle
          canvas.drawCircle(Offset.zero, p.size / 2, paint);
        case 2: // rectangle
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 1.2,
                height: p.size * 0.7,
              ),
              const Radius.circular(2),
            ),
            paint,
          );
        case 3: // diamond
          _drawDiamond(canvas, paint, p.size);
        default:
          canvas.drawCircle(Offset.zero, p.size / 2, paint);
      }

      canvas.restore();
    }
  }

  void _drawHeart(Canvas canvas, Paint paint, double size) {
    final s = size * 0.45;
    final path = Path();
    path.moveTo(0, s * 0.35);
    path.cubicTo(-s * 0.05, 0, -s * 0.9, 0, -s * 0.9, -s * 0.55);
    path.cubicTo(-s * 0.9, -s * 1.1, 0, -s * 1.1, 0, -s * 0.55);
    path.cubicTo(0, -s * 1.1, s * 0.9, -s * 1.1, s * 0.9, -s * 0.55);
    path.cubicTo(s * 0.9, 0, s * 0.05, 0, 0, s * 0.35);
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawDiamond(Canvas canvas, Paint paint, double size) {
    final s = size / 2;
    final path = Path()
      ..moveTo(0, -s)
      ..lineTo(s * 0.6, 0)
      ..lineTo(0, s)
      ..lineTo(-s * 0.6, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}

// ─────────────────────────────────────────────────────────────────────────────
// Checkmark painter (unchanged logic, theme-aware colors)
// ─────────────────────────────────────────────────────────────────────────────

class _SuccessPainter extends CustomPainter {
  const _SuccessPainter({
    required this.circleProgress,
    required this.checkProgress,
    required this.rippleProgress,
    required this.rippleOpacity,
    required this.primary,
    required this.primaryLight,
    required this.bgColor,
  });

  final double circleProgress;
  final double checkProgress;
  final double rippleProgress;
  final double rippleOpacity;
  final Color primary;
  final Color primaryLight;
  final Color bgColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.38;

    // 1. Ripple rings
    if (rippleProgress > 0) {
      final r1 = radius + rippleProgress * 32;
      canvas.drawCircle(
        center,
        r1,
        Paint()
          ..color = primary.withValues(alpha: rippleOpacity * 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.drawCircle(
        center,
        r1 + 14,
        Paint()
          ..color = primary.withValues(alpha: rippleOpacity * 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // 2. Background disk
    if (circleProgress > 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = primaryLight
          ..style = PaintingStyle.fill,
      );

      // Progress arc outline
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * circleProgress,
        false,
        Paint()
          ..color = primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Checkmark path (drawn progressively)
    if (checkProgress > 0 && circleProgress > 0.5) {
      final r = radius * 0.55;
      final p1 = Offset(center.dx - r * 0.55, center.dy);
      final p2 = Offset(center.dx - r * 0.05, center.dy + r * 0.5);
      final p3 = Offset(center.dx + r * 0.65, center.dy - r * 0.55);

      final totalLen = (p2 - p1).distance + (p3 - p2).distance;
      final drawn = totalLen * checkProgress;
      final seg1 = (p2 - p1).distance;

      final checkPaint = Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (drawn <= seg1) {
        final t = drawn / seg1;
        path.lineTo(p1.dx + (p2.dx - p1.dx) * t, p1.dy + (p2.dy - p1.dy) * t);
      } else {
        path.lineTo(p2.dx, p2.dy);
        final t = ((drawn - seg1) / (p3 - p2).distance).clamp(0.0, 1.0);
        path.lineTo(p2.dx + (p3.dx - p2.dx) * t, p2.dy + (p3.dy - p2.dy) * t);
      }
      canvas.drawPath(path, checkPaint);
    }
  }

  @override
  bool shouldRepaint(_SuccessPainter old) =>
      old.circleProgress != circleProgress ||
      old.checkProgress != checkProgress ||
      old.rippleProgress != rippleProgress ||
      old.rippleOpacity != rippleOpacity ||
      old.primary != primary ||
      old.primaryLight != primaryLight;
}
