import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../config/injection.dart';
import '../../../../core/services/chat_notification_service.dart';
import '../../../../core/services/device_notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/branding/app_branding.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../../../core/utils/responsive.dart';
import '../../data/auth_service.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _usePhone = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _completeLogin(
    AuthService service,
    Map<String, dynamic> res, {
    required bool beneficiary,
  }) async {
    final token = res['token'] as String?;
    final user = res['user'];
    if (token == null || token.isEmpty) {
      setState(() {
        _error = 'Login failed. Please try again.';
        _loading = false;
      });
      return;
    }
    await service.saveToken(token);
    service.setAuthToken(token);
    final loginLabel =
        (user is Map ? (user['email'] ?? user['username']) : null)?.toString();
    sl<DeviceNotificationService>().onUserLoggedIn(userLabel: loginLabel);
    unawaited(
      sl<ChatNotificationService>().start(),
    ); // poll + timer after token saved
    ref.invalidate(authUserProvider);
    if (!mounted) return;
    setState(() => _loading = false);
    context.go(beneficiary ? '/beneficiary' : '/');
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final service = ref.read(authServiceProvider);
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      if (email.isEmpty || password.isEmpty) {
        setState(() {
          _error =
              'Please enter ${!_usePhone ? "email" : "phone"} and password';
          _loading = false;
        });
        return;
      }

      if (_usePhone) {
        final res = await service.login(phone: email, password: password);
        await _completeLogin(service, res, beneficiary: false);
        return;
      }

      // Email sign-in: try app member first, then Sadaqa beneficiary (portal password).
      try {
        final res = await service.login(email: email, password: password);
        await _completeLogin(service, res, beneficiary: false);
      } on DioException catch (first) {
        // Only fall back for "wrong credentials" — not 403 (pending KYC, etc.).
        if (first.response?.statusCode != 401) rethrow;
        try {
          final res = await service.loginSadaqaRecipient(
            email: email,
            password: password,
          );
          await _completeLogin(service, res, beneficiary: true);
        } on DioException {
          // Prefer portal/beneficiary error text over generic app-user "Invalid email/phone…".
          rethrow;
        }
      }
    } catch (e) {
      String message = 'Login failed. Please try again.';
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['error'] != null) {
          final raw = data['error'].toString();
          if (raw.toLowerCase().contains('prisma') ||
              raw.contains('queryRaw') ||
              raw.contains("Can't reach database server") ||
              raw.contains('invocation') ||
              raw.contains('DATABASE_URL')) {
            message = 'Unable to connect. Please try again later.';
          } else {
            message = raw;
          }
        }
      }
      setState(() {
        _error = message;
        _loading = false;
      });
    }
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String label,
    String? hint,
    Widget? suffix,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? AppColors.surfaceDark : AppColors.white;
    final border = AppColors.goldFaint.withValues(alpha: isDark ? 0.4 : 1);

    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: fill,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.smd,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: const BorderSide(color: AppColors.goldPrimary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide(color: AppColors.error.withValues(alpha: 0.8)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
        fontSize: 14,
      ),
      floatingLabelStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.goldPrimary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.white;
    final branding = ref.watch(appBrandingProvider);
    final logoUrl = branding.maybeWhen(
      data: (b) => b.resolvedMobileLogoUrl,
      orElse: () => null,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.backgroundGradient),
        child: SafeArea(
          child: ResponsiveMaxWidth(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: context.responsive.horizontalPadding,
                vertical: AppSpacing.md,
              ),
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: isDark ? AppSpacing.xl : AppSpacing.xxl),
                    if (logoUrl != null && logoUrl.isNotEmpty) ...[
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.large),
                          child: CachedNetworkImage(
                            imageUrl: logoUrl,
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                            fadeInDuration: Duration.zero,
                            errorWidget: (context, url, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      SizedBox(height: isDark ? AppSpacing.lg : AppSpacing.xl),
                    ],
                    Text(
                      'Welcome back',
                      style:
                          theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            height: 1.15,
                            color: context.textPrimary,
                          ) ??
                          TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: context.textPrimary,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Sign in to continue',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: context.textSecondary,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: isDark ? AppSpacing.xl : AppSpacing.xxl),
                    Material(
                      color: cardBg,
                      elevation: 0,
                      shadowColor: AppColors.goldDark.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.goldDark.withValues(
                                alpha: isDark ? 0.25 : 0.08,
                              ),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_error != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.smd,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.medium,
                                      ),
                                      border: Border.all(
                                        color: AppColors.error.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.error_outline_rounded,
                                          color: AppColors.error,
                                          size: 22,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Text(
                                            _error!,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  color: AppColors.error,
                                                  height: 1.35,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                ],
                                Text(
                                  'Sign in with',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: AppColors.goldDark,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                SegmentedButton<String>(
                                  showSelectedIcon: false,
                                  style: SegmentedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.sm,
                                    ),
                                    side: const BorderSide(
                                      color: AppColors.goldFaint,
                                      width: 1,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.medium,
                                      ),
                                    ),
                                    backgroundColor: isDark
                                        ? AppColors.backgroundDark2
                                        : AppColors.bgSurface,
                                    foregroundColor: context.textPrimary,
                                    selectedBackgroundColor:
                                        AppColors.goldPrimary,
                                    selectedForegroundColor: AppColors.white,
                                  ),
                                  segments: const [
                                    ButtonSegment<String>(
                                      value: 'email',
                                      label: Text('Email'),
                                      icon: Icon(
                                        Icons.mail_outline_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    ButtonSegment<String>(
                                      value: 'phone',
                                      label: Text('Phone'),
                                      icon: Icon(
                                        Icons.phone_android_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                  selected: {_usePhone ? 'phone' : 'email'},
                                  onSelectionChanged: (next) {
                                    setState(() {
                                      _usePhone = next.contains('phone');
                                    });
                                  },
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: !_usePhone
                                      ? TextInputType.emailAddress
                                      : TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: _fieldDecoration(
                                    context,
                                    label: !_usePhone ? 'Email' : 'Phone',
                                    hint: !_usePhone
                                        ? 'you@example.com'
                                        : '+251…',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: true,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) {
                                    if (!_loading) _submit();
                                  },
                                  decoration: _fieldDecoration(
                                    context,
                                    label: 'Password',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () =>
                                        context.push('/forgot-password'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.goldPrimary,
                                      textStyle: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    child: const Text('Forgot password?'),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                FilledButton(
                                  onPressed: _loading ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.smd,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    elevation: 0,
                                    backgroundColor: AppColors.goldPrimary,
                                    foregroundColor: AppColors.white,
                                    disabledBackgroundColor: AppColors
                                        .goldPrimary
                                        .withValues(alpha: 0.45),
                                  ),
                                  child: _loading
                                      ? const SizedBox(
                                          height: 24,
                                          width: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: AppColors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Sign in',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Center(
                                  child: TextButton(
                                    onPressed: () => context.push('/sign-up'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.goldDark,
                                    ),
                                    child: Text.rich(
                                      TextSpan(
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: context.textSecondary,
                                              height: 1.4,
                                            ),
                                        children: [
                                          const TextSpan(
                                            text: "Don't have an account? ",
                                          ),
                                          TextSpan(
                                            text: 'Sign up',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.goldPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
