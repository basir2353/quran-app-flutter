import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

/// Bottom navigation shown only inside the Sadaqa section (distinct from [MainAppBottomNav]).
///
/// Uses the same colors as [MainAppBottomNav] so Sadaqa matches the app theme.
///
/// Indices: 0 Donate, 1 People, 2 Payments, 3 Chat (scanner entry)
class SadaqaBottomNav extends StatelessWidget {
  const SadaqaBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppColors.surfaceDark : AppColors.bgSurface;
    final selectedColor = AppColors.goldPrimary;
    final unselectedColor = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondary;

    return BottomNavigationBar(
      currentIndex: currentIndex.clamp(0, 3),
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      backgroundColor: barBg,
      selectedItemColor: selectedColor,
      unselectedItemColor: unselectedColor,
      showSelectedLabels: true,
      showUnselectedLabels: true,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.favorite_border_rounded),
          activeIcon: Icon(Icons.favorite_rounded),
          label: 'Donate',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.groups_outlined),
          activeIcon: Icon(Icons.groups_rounded),
          label: 'People',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.receipt_long_outlined),
          activeIcon: Icon(Icons.receipt_long_rounded),
          label: 'Payments',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.chat_bubble_outline_rounded),
          activeIcon: Icon(Icons.chat_rounded),
          label: 'Chat',
        ),
      ],
    );
  }
}
