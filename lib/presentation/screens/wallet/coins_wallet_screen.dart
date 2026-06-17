import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/navigation/app_route_observer.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/presentation/providers/coin_packages_provider.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

/// Shows current [coinBalance] and packages to buy more (when enabled on the server).
/// Packages are always loaded from the API so admin portal changes appear after refresh
/// or when returning to this screen / app.
class CoinsWalletScreen extends ConsumerStatefulWidget {
  const CoinsWalletScreen({super.key});

  @override
  ConsumerState<CoinsWalletScreen> createState() => _CoinsWalletScreenState();
}

class _CoinsWalletScreenState extends ConsumerState<CoinsWalletScreen>
    with RouteAware, WidgetsBindingObserver {
  bool _routeSubscribed = false;
  bool _wasBackgrounded = false;

  void _subscribeRouteAware() {
    if (_routeSubscribed) return;
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      appRouteObserver.subscribe(this, route);
      _routeSubscribed = true;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _subscribeRouteAware();
  }

  @override
  void dispose() {
    if (_routeSubscribed) {
      appRouteObserver.unsubscribe(this);
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Returning from checkout (or any route pushed on top) — fetch latest catalog.
  @override
  void didPopNext() {
    ref.invalidate(coinPackagesProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      ref.invalidate(coinPackagesProvider);
    }
  }

  void _openPackPayment(Map<String, dynamic> pack) {
    context.push('/coins/payment', extra: <String, dynamic>{'package': pack});
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(authUserProvider);
    final packagesAsync = ref.watch(coinPackagesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final balance = userAsync.maybeWhen(
      data: (u) => (u?['coinBalance'] as num?)?.toInt() ?? 0,
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const Text('Coins'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(authUserProvider);
          ref.invalidate(coinPackagesProvider);
          await ref.read(coinPackagesProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? const [AppColors.surfaceDark, AppColors.backgroundDark2]
                      : const [AppColors.bgSubtle, AppColors.softGoldFaint],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark
                      ? AppColors.dividerDark
                      : AppColors.goldPrimary.withValues(alpha: 0.10),
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.22)
                        : AppColors.goldPrimary.withValues(alpha: 0.08),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                    spreadRadius: -10,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppColors.goldPrimary,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Available balance',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  userAsync.maybeWhen(
                    loading: () => const SizedBox(
                      height: 36,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.goldPrimary,
                          ),
                        ),
                      ),
                    ),
                    orElse: () => Text(
                      '$balance',
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'coins',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.softGold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Buy more coins',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            packagesAsync.maybeWhen(
              data: (d) => Text(
                d.simulatedEnabled
                    ? 'Choose a pack to pay with the same methods as donations (card, bank, etc.). Dev shortcut: POST /api/user/coins/purchase when simulated purchase is enabled on the server.'
                    : 'Choose a pack to pay with the same methods as donations. Coins are added after you complete payment.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: context.textSecondary,
                ),
              ),
              orElse: () => Text(
                'Loading packs…',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: context.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            packagesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  e.toString().replaceAll('Exception:', '').trim(),
                  style: TextStyle(color: context.textSecondary, fontSize: 13),
                ),
              ),
              data: (data) {
                final packs = data.packages;
                if (packs.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No coin packs are available right now.',
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  );
                }
                return Column(
                  children: packs.map((p) {
                    final id = p['id']?.toString() ?? '';
                    final title = p['title']?.toString() ?? 'Pack';
                    final desc = p['description']?.toString() ?? '';
                    final price = p['priceLabel']?.toString() ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: id.isEmpty ? null : () => _openPackPayment(p),
                          child: Ink(
                            decoration: premiumCardDecoration(
                              color: context.surfaceColor,
                              radius: 20,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.softGold.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.monetization_on_rounded,
                                      color: AppColors.softGold,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          desc,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: context.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          price,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.goldPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.goldPrimary.withValues(
                                      alpha: 0.75,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
