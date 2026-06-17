import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/branding/app_branding.dart';
import 'package:quran_app/core/constants/asset_paths.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/data/auth_service.dart';
import 'package:quran_app/features/auth/data/auth_storage.dart';

/// AuthGate validates the stored token and routes members vs Sadaqa beneficiaries.
/// - No token → /login
/// - Beneficiary session → /beneficiary
/// - Member session → /home
///
/// Token expiry: [AuthService] 401 interceptor clears storage.
class AuthGateScreen extends ConsumerStatefulWidget {
  const AuthGateScreen({super.key});

  @override
  ConsumerState<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends ConsumerState<AuthGateScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted) return;

    try {
      final storage = AuthStorage();
      final token = await storage.getToken();

      if (!mounted) return;

      if (token == null || token.trim().isEmpty) {
        debugPrint('[AuthGate] No token found → navigating to /login');
        if (mounted) context.go('/login');
        return;
      }

      final auth = AuthService(storage: storage);
      await auth.ensureAuthTokenOnDio();
      try {
        final me = await auth.getMe();
        final user = me['user'];
        if (user is Map && user['isSadaqaRecipient'] == true) {
          debugPrint('[AuthGate] Beneficiary session → /beneficiary');
          if (mounted) context.go('/beneficiary');
          return;
        }
      } catch (e) {
        debugPrint('[AuthGate] getMe failed: $e → /login');
        if (mounted) context.go('/login');
        return;
      }

      debugPrint('[AuthGate] Member session → /home');
      if (mounted) context.go('/home');
    } catch (e) {
      debugPrint('[AuthGate] Error checking auth: $e → fallback to /login');
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final branding = ref.watch(appBrandingProvider);
    final remoteUrl = branding.maybeWhen(
      data: (b) => b.resolvedMobileLogoUrl,
      orElse: () => null,
    );

    Widget background() {
      if (remoteUrl != null && remoteUrl.isNotEmpty) {
        return CachedNetworkImage(
          imageUrl: remoteUrl,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          fadeInDuration: Duration.zero,
          placeholder: (context, _) => Image.asset(
            AssetPaths.splashScreen,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
          ),
          errorWidget: (context, url, _) => Image.asset(
            AssetPaths.splashScreen,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
          ),
        );
      }
      return Image.asset(
        AssetPaths.splashScreen,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        gaplessPlayback: true,
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: background()),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.goldDeep,
                    backgroundColor: AppColors.goldFaint.withValues(
                      alpha: 0.45,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
