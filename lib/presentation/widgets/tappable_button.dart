import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class TappableButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets? padding;
  final BoxDecoration? decoration;
  final double scaleFactor;

  const TappableButton({
    super.key,
    required this.onTap,
    required this.child,
    this.padding,
    this.decoration,
    this.scaleFactor = 0.95,
  });

  @override
  State<TappableButton> createState() => _TappableButtonState();
}

class _TappableButtonState extends State<TappableButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: widget.scaleFactor,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() => _isPressed = true);
    _controller.forward();
  }

  void _onTapUp(TapUpDetails details) {
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  void _onTapCancel() {
    setState(() => _isPressed = false);
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              padding: widget.padding,
              decoration: widget.decoration?.copyWith(
                color: _isPressed
                    ? (widget.decoration?.color ?? AppColors.bgSurface)
                          .withValues(alpha: 0.7)
                    : widget.decoration?.color,
              ),
              child: widget.child,
            ),
          );
        },
      ),
    );
  }
}

class IconButtonWithEffect extends StatefulWidget {
  final VoidCallback? onTap;
  final IconData icon;
  final double size;
  final Color? iconColor;
  final Color? backgroundColor;
  final double padding;
  final double borderRadius;
  final bool showBorder;

  const IconButtonWithEffect({
    super.key,
    required this.onTap,
    required this.icon,
    this.size = 20,
    this.iconColor,
    this.backgroundColor,
    this.padding = 10,
    this.borderRadius = 12,
    this.showBorder = true,
  });

  @override
  State<IconButtonWithEffect> createState() => _IconButtonWithEffectState();
}

class _IconButtonWithEffectState extends State<IconButtonWithEffect> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.backgroundColor ?? context.surfaceColor;
    final borderColor = context.dividerColor;
    final iconColor = widget.iconColor ?? context.textSecondary;

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: EdgeInsets.all(widget.padding),
          decoration: BoxDecoration(
            color: _isPressed ? bgColor.withValues(alpha: 0.7) : bgColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: widget.showBorder
                ? Border.all(
                    color: _isPressed
                        ? AppColors.goldPrimary.withValues(alpha: 0.3)
                        : borderColor,
                  )
                : null,
            boxShadow: [
              if (Theme.of(context).brightness == Brightness.light)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.055),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                  spreadRadius: -10,
                ),
            ],
          ),
          child: Icon(widget.icon, color: iconColor, size: widget.size),
        ),
      ),
    );
  }
}

class CardWithEffect extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final double borderRadius;
  final Color? backgroundColor;
  final bool showBorder;
  final List<BoxShadow>? boxShadow;

  const CardWithEffect({
    super.key,
    required this.onTap,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 20,
    this.backgroundColor,
    this.showBorder = true,
    this.boxShadow,
  });

  @override
  State<CardWithEffect> createState() => _CardWithEffectState();
}

class _CardWithEffectState extends State<CardWithEffect> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.backgroundColor ?? context.surfaceColor;
    final borderColor = context.dividerColor;

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          margin: widget.margin,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: _isPressed ? bgColor.withValues(alpha: 0.8) : bgColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: widget.showBorder
                ? Border.all(
                    color: _isPressed
                        ? AppColors.goldPrimary.withValues(alpha: 0.3)
                        : borderColor,
                  )
                : null,
            boxShadow:
                widget.boxShadow ??
                [
                  if (Theme.of(context).brightness == Brightness.light)
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.055),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                      spreadRadius: -10,
                    ),
                ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
