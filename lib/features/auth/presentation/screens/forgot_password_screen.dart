import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/demo_otp_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _usePhone = false;
  bool _loading = false;
  bool _sent = false;
  String? _error;

  /// Same as API console / `devOtp` when the server includes it.
  String? _forgotDevOtp;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final value = _emailController.text.trim();
    if (value.isEmpty) {
      setState(() => _error = _usePhone ? 'Enter phone' : 'Enter email');
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final service = ref.read(authServiceProvider);
      final res = await service.forgotPassword(
        email: _usePhone ? null : value,
        phone: _usePhone ? value : null,
      );
      final devOtp = res['devOtp']?.toString();
      final staticOtp = res['staticOtp'] == true;
      setState(() {
        _sent = true;
        _loading = false;
        _forgotDevOtp = (devOtp != null && devOtp.length == 6)
            ? devOtp
            : staticOtp
            ? DemoOtpConfig.defaultStaticOtp
            : null;
      });
    } catch (e) {
      String message = 'Failed to send OTP';
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['error'] != null) message = data['error'].toString();
      }
      setState(() {
        _error = message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: ResponsiveMaxWidth(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.responsive.horizontalPadding,
              vertical: 24,
            ),
            child: _sent
              ? _ResetPasswordForm(
                  email: _usePhone ? null : _emailController.text.trim(),
                  phone: _usePhone ? _emailController.text.trim() : null,
                  devOtp: _forgotDevOtp,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Enter your email or phone to receive a reset OTP.',
                    ),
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
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Email'),
                          selected: !_usePhone,
                          onSelected: (v) => setState(() => _usePhone = false),
                        ),
                        const SizedBox(width: 12),
                        ChoiceChip(
                          label: const Text('Phone'),
                          selected: _usePhone,
                          onSelected: (v) => setState(() => _usePhone = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _emailController,
                      keyboardType: _usePhone
                          ? TextInputType.phone
                          : TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: _usePhone ? 'Phone' : 'Email',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _loading ? null : _sendOtp,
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
                          : const Text('Send OTP'),
                    ),
                  ],
                ),
            ),
          ),
        ),
    );
  }
}

class _ResetPasswordForm extends ConsumerStatefulWidget {
  const _ResetPasswordForm({this.email, this.phone, this.devOtp});

  final String? email;
  final String? phone;
  final String? devOtp;

  @override
  ConsumerState<_ResetPasswordForm> createState() => _ResetPasswordFormState();
}

class _ResetPasswordFormState extends ConsumerState<_ResetPasswordForm> {
  late final TextEditingController _otpController = TextEditingController(
    text: widget.devOtp ?? '',
  );
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _resetToken;

  @override
  void dispose() {
    _otpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _verifyAndSetPassword() async {
    final otp = _otpController.text.trim();
    final password = _passwordController.text;
    if (otp.length != 6) {
      setState(() => _error = 'Enter 6-digit OTP');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final service = ref.read(authServiceProvider);
      if (_resetToken == null) {
        final res = await service.verifyForgotOtp(
          email: widget.email,
          phone: widget.phone,
          otp: otp,
        );
        _resetToken = res['resetToken'] as String?;
        if (_resetToken == null) {
          setState(() {
            _error = 'Invalid OTP';
            _loading = false;
          });
          return;
        }
      }
      await service.resetPassword(resetToken: _resetToken!, password: password);
      if (mounted) {
        context.go('/login');
      }
    } catch (e) {
      String message = 'Failed';
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['error'] != null) message = data['error'].toString();
      }
      setState(() {
        _error = message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Enter the OTP we sent and your new password.'),
        if (widget.devOtp != null && widget.devOtp!.length == 6) ...[
          const SizedBox(height: 16),
          Material(
            elevation: 1,
            borderRadius: BorderRadius.circular(12),
            color: AppColors.primary.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              child: Column(
                children: [
                  Text(
                    'Your verification code',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    widget.devOtp!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 8,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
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
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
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
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New password',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _loading ? null : _verifyAndSetPassword,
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
              : const Text('Reset password'),
        ),
      ],
    );
  }
}
