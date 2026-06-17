import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/navigation/app_router_holder.dart';
import 'package:quran_app/config/router.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/adhan_reschedule_wrapper.dart';

class QuranApp extends ConsumerWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final onboardingCompleted = ref.watch(onboardingCompletedProvider);

    if (onboardingCompleted == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    // AuthGateScreen (at /auth-gate) handles the actual token validation
    final router = createAppRouter(showOnboarding: !onboardingCompleted);
    AppRouterHolder.router = router;

    return MaterialApp.router(
      title: 'Quran App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: _RootBackHandler(
            child: AdhanRescheduleWrapper(child: child ?? const SizedBox()),
          ),
        );
      },
    );
  }
}

/// Intercepts the Android device back button when the navigator stack is empty.
///
/// Many flows navigate with `context.go(...)`, which replaces the route stack
/// instead of pushing. Without this handler, pressing back on those destinations
/// would close the app. We instead route back to `/home`, or show a short
/// "Press back again to exit" prompt when already at the root.
class _RootBackHandler extends StatefulWidget {
  const _RootBackHandler({required this.child});

  final Widget child;

  @override
  State<_RootBackHandler> createState() => _RootBackHandlerState();
}

class _RootBackHandlerState extends State<_RootBackHandler> {
  DateTime? _lastBackPress;

  static const _rootLocations = <String>{'/home', '/', '/auth-gate', '/login'};

  Future<void> _handlePop(bool didPop, Object? result) async {
    if (didPop) return;

    final router = AppRouterHolder.router;
    if (router == null) {
      await SystemNavigator.pop();
      return;
    }

    // Defer to the nearest navigator if it still has routes to pop.
    if (router.canPop()) {
      router.pop();
      return;
    }

    final location =
        router.routerDelegate.currentConfiguration.uri.path;

    if (_rootLocations.contains(location)) {
      final now = DateTime.now();
      if (_lastBackPress != null &&
          now.difference(_lastBackPress!) < const Duration(seconds: 2)) {
        await SystemNavigator.pop();
        return;
      }
      _lastBackPress = now;

      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    router.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePop,
      child: widget.child,
    );
  }
}
