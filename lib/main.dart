import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/app.dart';
import 'package:quran_app/core/branding/app_branding.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/features/hajj_umrah/data/ethiopia_location_catalog.dart';
import 'package:quran_app/core/services/adhan_notification_service.dart';
import 'package:quran_app/core/services/chat_notification_service.dart';
import 'package:quran_app/core/services/device_notification_service.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/screens/splash/splash_screen.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Quran Learning "stay logged in" off uses an ephemeral JWT; clear it on each cold start.
  await AuthStorage().deleteQuranLearningEphemeralToken();

  // Native Firebase may already have initialized [DEFAULT] (e.g. after hot restart
  // or plugin init); calling initializeApp again throws IllegalStateException.
  // On iOS the GoogleService-Info.plist drives configuration; use matching options.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: Platform.isIOS
          ? const FirebaseOptions(
              apiKey: 'AIzaSyDF2uG7-XcKIf9vryV5ycRTNX0Vwn9Dejs',
              appId: '1:261240317232:ios:081c88457b5fd2a313d4f5',
              messagingSenderId: '261240317232',
              projectId: 'quran-app-1c25c',
              storageBucket: 'quran-app-1c25c.firebasestorage.app',
            )
          : const FirebaseOptions(
              apiKey: 'AIzaSyDkHcJ12cZyjrng9dqidSmmgJut1CLCvxg',
              appId: '1:245347516062:android:2447133447857e2602458f',
              messagingSenderId: '245347516062',
              projectId: 'super-app-71711',
              storageBucket: 'super-app-71711.firebasestorage.app',
            ),
    );
  }

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.backgroundLight,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await initializeDependencies();

  await EthiopiaLocationCatalog.instance.ensureLoaded();

  runApp(const ProviderScope(child: AppWrapper()));

  // Initialize adhan service in the background after app has started
  // so it doesn't block the splash screen from showing
  final adhanService = sl<AdhanNotificationService>();
  adhanService.initialize().catchError((e) {
    debugPrint('[Main] AdhanService init error (non-fatal): $e');
  });

  // Chat tap handler must be registered before DeviceNotificationService.initialize runs.
  sl<ChatNotificationService>();
  final qlChatNotif = sl<QlChatNotificationService>();
  final deviceNotificationService = sl<DeviceNotificationService>();
  final origTapHandler = deviceNotificationService.onNotificationTap;
  deviceNotificationService.onNotificationTap = (response) {
    qlChatNotif.onNotificationTapped(response);
    origTapHandler?.call(response);
  };
  deviceNotificationService.start().catchError((e) {
    debugPrint('[Main] DeviceNotificationService init error (non-fatal): $e');
  });
  sl<ChatNotificationService>().start().catchError((e) {
    debugPrint('[Main] ChatNotificationService init error (non-fatal): $e');
  });
  qlChatNotif.start().catchError((e) {
    debugPrint('[Main] QlChatNotificationService init error (non-fatal): $e');
  });
}

class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key});

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _initialized = false;
  bool _showSplash = true;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        ProviderScope.containerOf(context).invalidate(appBrandingProvider);
      } catch (_) {
        // Context may not have a ProviderScope in edge cases during teardown.
      }
    }
  }

  void _onSplashComplete() async {
    setState(() {
      _initialized = true;
    });
    await Future.delayed(const Duration(milliseconds: 100));
    await _fadeController.forward();
    setState(() {
      _showSplash = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          if (_initialized) const QuranApp(),
          if (_showSplash)
            FadeTransition(
              opacity: _fadeAnimation,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                home: SplashScreen(onInitialized: _onSplashComplete),
              ),
            ),
        ],
      ),
    );
  }
}
