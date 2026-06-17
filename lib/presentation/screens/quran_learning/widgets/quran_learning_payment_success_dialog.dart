import 'dart:async';

import 'package:flutter/material.dart';

import 'package:quran_app/core/theme/app_colors.dart';

/// Animated success moment after Quran Learning course checkout; auto-dismisses then caller may `pop(true)`.
Future<void> showQuranLearningCoursePaymentSuccess(
  BuildContext context, {
  required String courseTitle,
  required String amountFormatted,
  required bool isFree,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    useRootNavigator: true,
    builder: (ctx) => _QuranLearningPaymentSuccessBody(
      courseTitle: courseTitle,
      amountFormatted: amountFormatted,
      isFree: isFree,
    ),
  );
}

class _QuranLearningPaymentSuccessBody extends StatefulWidget {
  const _QuranLearningPaymentSuccessBody({
    required this.courseTitle,
    required this.amountFormatted,
    required this.isFree,
  });

  final String courseTitle;
  final String amountFormatted;
  final bool isFree;

  @override
  State<_QuranLearningPaymentSuccessBody> createState() =>
      _QuranLearningPaymentSuccessBodyState();
}

class _QuranLearningPaymentSuccessBodyState
    extends State<_QuranLearningPaymentSuccessBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;
  late final Animation<double> _checkOpacity;
  late final Animation<double> _textOpacity;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _scale = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.elasticOut));
    _checkOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0, 0.45, curve: Curves.easeOut),
      ),
    );
    _textOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0.35, 1, curve: Curves.easeOut),
      ),
    );
    unawaited(_c.forward());
    unawaited(_autoClose());
  }

  Future<void> _autoClose() async {
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    if (nav.canPop()) nav.pop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.primaryColor;
    const successGreen = Color(0xFF2E7D32);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final onCard = context.textPrimary;
    final muted = context.textSecondary;

    return PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              return Transform.scale(
                scale: _scale.value,
                child: Opacity(
                  opacity: _checkOpacity.value.clamp(0.0, 1.0),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 32,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.45 : 0.12,
                          ),
                          blurRadius: 32,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                successGreen,
                                successGreen.withValues(alpha: 0.85),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: successGreen.withValues(alpha: 0.45),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 52,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Opacity(
                          opacity: _textOpacity.value.clamp(0.0, 1.0),
                          child: Column(
                            children: [
                              Text(
                                widget.isFree
                                    ? 'You\'re in!'
                                    : 'Payment successful',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: onCard,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.isFree
                                    ? 'Your course is ready.'
                                    : 'Thank you — your enrollment is confirmed.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.35,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: primary.withValues(
                                    alpha: isDark ? 0.12 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      widget.courseTitle,
                                      textAlign: TextAlign.center,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: onCard,
                                      ),
                                    ),
                                    if (!widget.isFree) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        widget.amountFormatted,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
