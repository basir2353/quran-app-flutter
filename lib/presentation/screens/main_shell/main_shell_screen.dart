import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/presentation/screens/home/home_screen.dart';
import 'package:quran_app/presentation/screens/main_shell/main_shell_tab_provider.dart';
import 'package:quran_app/presentation/screens/settings/settings_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_screen.dart';
import 'package:quran_app/presentation/screens/campaign/campaign_screen.dart';
import 'package:quran_app/features/events/presentation/screens/events_list_screen.dart';
import 'package:quran_app/presentation/widgets/main_app_bottom_nav.dart';

/// Main shell: bottom navigation on phones, [NavigationRail] on tablets (width ≥ 600).
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  static const List<Widget> _screens = [
    HomeScreen(),
    DonationScreen(),
    CampaignScreen(),
    EventsListScreen(),
    SettingsScreen(),
  ];

  static const List<NavigationRailDestination> _railDestinations = [
    NavigationRailDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: Text('Home'),
    ),
    NavigationRailDestination(
      icon: Icon(Icons.volunteer_activism_outlined),
      selectedIcon: Icon(Icons.volunteer_activism_rounded),
      label: Text('Donations'),
    ),
    NavigationRailDestination(
      icon: Icon(Icons.campaign_outlined),
      selectedIcon: Icon(Icons.campaign_rounded),
      label: Text('Campaign'),
    ),
    NavigationRailDestination(
      icon: Icon(Icons.event_outlined),
      selectedIcon: Icon(Icons.event_rounded),
      label: Text('Events'),
    ),
    NavigationRailDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
      label: Text('Profile'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabIndex = ref.watch(mainShellTabIndexProvider).clamp(0, 4);
    final useRail = context.responsive.isTabletOrWider;

    final tokenAsync = ref.watch(authTokenProvider);
    final userAsync = ref.watch(authUserProvider);
    final token = tokenAsync.valueOrNull;
    final hasToken = token != null && token.isNotEmpty;
    final hasUser = userAsync.valueOrNull != null;
    final showCoinsFab = hasToken || hasUser;
    final coinBalance = userAsync.maybeWhen(
      data: (u) => (u?['coinBalance'] as num?)?.toInt(),
      orElse: () => null,
    );

    final bottomInset = MediaQuery.of(context).padding.bottom;

    /// Clears the nav pill (~58) + outer padding (6) + small gap; safe area is inside the nav.
    const floatingNavHeight = 58.0 + 6.0 + 10.0;

    final coinsBottom = useRail ? bottomInset + 8.0 : bottomInset + floatingNavHeight + 8;

    final bodyStack = Stack(
      children: [
        IndexedStack(index: tabIndex, children: _screens),
        if (showCoinsFab && tabIndex != 2)
          Positioned(
            right: 12,
            bottom: coinsBottom,
            child: Material(
              elevation: 4,
              shadowColor: AppColors.softGold.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              color: isDark ? AppColors.surfaceDark : AppColors.softGoldFaint,
              child: InkWell(
                onTap: () => context.push('/coins'),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                splashColor: AppColors.softGold.withValues(alpha: 0.10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    border: Border.all(
                      color: isDark
                          ? AppColors.dividerDark
                          : AppColors.softGold.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.softGold.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.monetization_on_rounded,
                          size: 20,
                          color: AppColors.softGold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Coins',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.goldDark,
                            ),
                          ),
                          Text(
                            userAsync.isLoading
                                ? '…'
                                : '${coinBalance ?? 0}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.softGold,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        extendBody: !useRail,
        body: useRail
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NavigationRail(
                    extended: context.responsive.isExpanded,
                    selectedIndex: tabIndex,
                    onDestinationSelected: (index) {
                      ref.read(mainShellTabIndexProvider.notifier).state = index;
                    },
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    indicatorColor: AppColors.goldPrimary.withValues(alpha: 0.18),
                    selectedIconTheme: const IconThemeData(
                      color: AppColors.goldPrimary,
                    ),
                    unselectedIconTheme: IconThemeData(
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                    selectedLabelTextStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                    unselectedLabelTextStyle: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                    destinations: _railDestinations,
                    labelType: context.responsive.isExpanded
                        ? NavigationRailLabelType.all
                        : NavigationRailLabelType.selected,
                  ),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: Theme.of(context).dividerColor,
                  ),
                  Expanded(child: bodyStack),
                ],
              )
            : bodyStack,
        bottomNavigationBar: useRail
            ? null
            : MainAppBottomNav(
                currentIndex: tabIndex,
                onTap: (index) {
                  ref.read(mainShellTabIndexProvider.notifier).state = index;
                },
              ),
      ),
    );
  }
}
