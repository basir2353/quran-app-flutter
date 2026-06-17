import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/demo_otp_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../../quran_learning/presentation/providers/quran_learning_session_provider.dart';
import '../providers/auth_provider.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  /// Filled from POST /register `devOtp` (same value the API logs as `[OTP …] => …`).
  final _otpController = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _email;
  String? _phone;
  String? _password;

  /// OTP returned by POST /register (devOtp) or inferred when staticOtp flag is set.
  String? _devOtp;

  /// If set (e.g. Quran Learning student flow), [context.go] here after successful verify.
  String? _postAuthRoute;

  /// When true, JWT is stored only for Quran Learning ([QuranLearningAuthService]), not main app.
  bool _quranLearningSession = false;
  bool _resolvedRouteExtra = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolvedRouteExtra) return;
    final extra = GoRouterState.of(context).extra;
    if (extra is Map<String, dynamic>) {
      _email ??= extra['email'] as String?;
      _phone ??= extra['phone'] as String?;
      _password ??= extra['password'] as String?;
      final route = extra['postAuthRoute']?.toString();
      if (route != null && route.isNotEmpty) {
        _postAuthRoute = route;
      }
      if (extra['quranLearningSession'] == true) {
        _quranLearningSession = true;
      }
      final fromApi = extra['devOtp']?.toString().trim();
      final staticFlag = extra['staticOtp'] == true;
      final String? otp = (fromApi != null && fromApi.length == 6)
          ? fromApi
          : staticFlag
          ? DemoOtpConfig.defaultStaticOtp
          : null;
      if (otp != null) {
        _devOtp = otp;
        _otpController.text = otp;
        _resolvedRouteExtra = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      } else {
        _resolvedRouteExtra = true;
      }
    } else {
      _resolvedRouteExtra = true;
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _applyAuthResponse(Map<String, dynamic> res) async {
    final token = res['token'] as String?;
    if (token != null && token.isNotEmpty) {
      if (_quranLearningSession) {
        final ql = ref.read(quranLearningAuthServiceProvider);
        await ql.saveQuranLearningToken(token);
        ql.setAuthToken(token);
        ref.invalidate(quranLearningUserProvider);
      } else {
        final service = ref.read(authServiceProvider);
        await service.saveToken(token);
        service.setAuthToken(token);
        ref.invalidate(authUserProvider);
      }
      if (!mounted) return;
      final target = _postAuthRoute;
      if (target != null && target.isNotEmpty) {
        context.go(target);
      } else {
        context.go('/');
      }
    } else if (mounted) {
      setState(() {
        _error = 'Verification failed';
        _loading = false;
      });
    }
  }

  Future<void> _verify() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'Enter 6-digit OTP');
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    final service = ref.read(authServiceProvider);
    final qlAuth = ref.read(quranLearningAuthServiceProvider);

    // Demo / QA: server may complete signup from password (any 6 digits). Skip when we have
    // `devOtp` from the API so verification uses the same code shown above / in server logs.
    if ((_devOtp == null || _devOtp!.length != 6) &&
        DemoOtpConfig.usePasswordDemoBypass &&
        _password != null &&
        _password!.isNotEmpty) {
      try {
        final dio = _quranLearningSession ? qlAuth.dio : service.dio;
        final response = await dio.post<Map<String, dynamic>>(
          '/api/auth/verify-signup-demo',
          data: {
            if (_email != null && _email!.trim().isNotEmpty)
              'email': _email!.trim(),
            if (_phone != null && _phone!.trim().isNotEmpty)
              'phone': _phone!.trim(),
            'password': _password!,
          },
        );
        final res = response.data;
        if (res == null) {
          throw DioException(
            requestOptions: response.requestOptions,
            message: 'Empty response',
          );
        }
        if (mounted) await _applyAuthResponse(res);
        return;
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        if (code != 404 && code != 403) {
          String message = 'Could not complete signup. Try again.';
          if (e.response?.data is Map &&
              (e.response!.data as Map)['error'] != null) {
            message = (e.response!.data as Map)['error'].toString();
          }
          if (mounted) {
            setState(() {
              _error = message;
              _loading = false;
            });
          }
          return;
        }
        // Demo route not deployed — fall through to normal OTP verification.
      }
    }

    try {
      final res = _quranLearningSession
          ? await qlAuth.verifyOtp(email: _email, phone: _phone, otp: otp)
          : await service.verifyOtp(email: _email, phone: _phone, otp: otp);
      if (mounted) await _applyAuthResponse(res);
    } catch (e) {
      String message = 'Invalid OTP or expired. Try again.';
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['error'] != null) message = data['error'].toString();
      }
      if (mounted) {
        setState(() {
          _error = message;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final identifier = _email ?? _phone ?? 'your email/phone';
    return Scaffold(
      appBar: AppBar(title: const Text('Verify OTP')),
      body: SafeArea(
        child: ResponsiveMaxWidth(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: context.responsive.horizontalPadding,
              vertical: 24,
            ),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit code to $identifier. Enter it below.',
                style: const TextStyle(fontSize: 16),
              ),
              if (_devOtp != null) ...[
                const SizedBox(height: 20),
                Material(
                  elevation: 1,
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Your verification code',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          _devOtp!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 10,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          kDebugMode
                              ? 'Same value the API prints in the console (`[OTP email] … => …`). '
                                    'Filled below; you can copy or edit.'
                              : 'Same code is filled in the field below. You can copy it or edit if needed.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_devOtp == null &&
                  DemoOtpConfig.usePasswordDemoBypass &&
                  _password != null &&
                  _password!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.teal.shade200),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: Colors.teal.shade700,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Demo mode: the app can verify using your sign-up password instead of email OTP '
                          '(server: QURAN_APP_DEMO / ALLOW_SIGNUP_OTP_DEMO). No code is returned from the API in this case.',
                          style: TextStyle(
                            color: Colors.teal.shade900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_devOtp == null) ...[
                if (kDebugMode)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.goldPrimary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: AppColors.goldPrimary,
                          size: 16,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Debug: use the 6-digit code from your email/SMS, or the API console line '
                            '`[OTP email] … => …` when the server does not include devOtp in the response.',
                            style: TextStyle(
                              color: AppColors.goldPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.goldFaint),
                    ),
                    child: Row(
                      children: [
                      Icon(
                        Icons.mark_email_read_outlined,
                        color: context.textSecondary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Enter the 6-digit code from your email or SMS. '
                          'If you did not receive it, check spam or request a new code from sign up.',
                          style: TextStyle(
                            color: context.textPrimary,
                            fontSize: 12,
                          ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'OTP',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _verify,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: AppColors.primary,
                ),
                child: _loading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Verify & continue'),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
