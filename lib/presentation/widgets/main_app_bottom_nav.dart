import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_radius.dart';

/// Floating bottom bar with frosted glass — minimal chrome, clear active state.
class MainAppBottomNav extends StatelessWidget {
  const MainAppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const Color _premiumGreen = Color(0xFF2E7D32);
  static const Color _premiumBg = Color(0xFFF8FAF7);
  static const Color _premiumTextSecondary = Color(0xFF6B7280);

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Home',
    ),
    _NavItem(
      icon: Icons.volunteer_activism_outlined,
      activeIcon: Icons.volunteer_activism_rounded,
      label: 'Donations',
    ),
    _NavItem(
      icon: Icons.campaign_outlined,
      activeIcon: Icons.campaign_rounded,
      label: 'Campaign',
    ),
    _NavItem(
      icon: Icons.event_outlined,
      activeIcon: Icons.event_rounded,
      label: 'Events',
    ),
    _NavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final homeStrip = safeBottom > 0 ? safeBottom : 8.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              gradient: isDark
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xE81E293B),
                        const Color(0xF52D3B4D),
                      ],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.82),
                        Colors.white.withValues(alpha: 0.96),
                      ],
                    ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.07),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                  spreadRadius: -8,
                ),
                BoxShadow(
                  color: _premiumGreen.withValues(alpha: isDark ? 0.04 : 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                  spreadRadius: -10,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 58,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(_items.length, (i) {
                      final item = _items[i];
                      final isActive =
                          i == currentIndex.clamp(0, _items.length - 1);
                      return Expanded(
                        child: _NavButton(
                          item: item,
                          isActive: isActive,
                          isDark: isDark,
                          onTap: () => onTap(i),
                        ),
                      );
                    }),
                  ),
                ),
                SizedBox(height: homeStrip),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatefulWidget {
  const _NavButton({
    required this.item,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  final _NavItem item;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  @override
  State<_NavButton> createState() => _NavButtonState();
}

class _NavButtonState extends State<_NavButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _t;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      lowerBound: 0.0,
      upperBound: 1.0,
      value: widget.isActive ? 1.0 : 0.0,
    );
    _t = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(_NavButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const activeColor = MainAppBottomNav._premiumGreen;
    final inactiveColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.42)
        : MainAppBottomNav._premiumTextSecondary.withValues(alpha: 0.74);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        splashColor: activeColor.withValues(alpha: 0.10),
        highlightColor: activeColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 32,
                child: AnimatedBuilder(
                  animation: _t,
                  builder: (context, child) {
                    final v = _t.value;
                    final t = Curves.easeOut.transform(v);
                    final useFilled = v > 0.5;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: 0.85 + 0.15 * v,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.isDark
                                  ? activeColor.withValues(alpha: 0.10 * v)
                                  : MainAppBottomNav._premiumBg.withValues(
                                      alpha: 0.95 * v,
                                    ),
                              border: Border.all(
                                color: activeColor.withValues(alpha: 0.08 * v),
                              ),
                            ),
                          ),
                        ),
                        Icon(
                          useFilled ? widget.item.activeIcon : widget.item.icon,
                          size: 22,
                          color: Color.lerp(inactiveColor, activeColor, t),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 1),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: widget.isActive
                      ? FontWeight.w600
                      : FontWeight.w500,
                  letterSpacing: widget.isActive ? 0.05 : 0,
                  color: widget.isActive ? activeColor : inactiveColor,
                ),
                child: Text(widget.item.label, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}
