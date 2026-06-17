import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_auth_service.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

enum _LearningRole { student, teacher, parent }

String? _qlDashboardPathFromUser(Map<String, dynamic>? user) {
  if (user == null) return null;
  final ql = user['quranLearningProfile'];
  if (ql is! Map) return null;
  final role = (ql['role']?.toString() ?? '').toUpperCase().trim();
  return switch (role) {
    'STUDENT' => '/quran-learning/student-dashboard',
    'TEACHER' => '/quran-learning/teacher-dashboard',
    'PARENT' => '/quran-learning/parent-dashboard',
    _ => null,
  };
}

class QuranLearningAuthScreen extends ConsumerStatefulWidget {
  const QuranLearningAuthScreen({super.key});

  @override
  ConsumerState<QuranLearningAuthScreen> createState() =>
      _QuranLearningAuthScreenState();
}

class _QuranLearningAuthScreenState
    extends ConsumerState<QuranLearningAuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  _LearningRole _role = _LearningRole.student;
  bool _loading = false;
  String? _error;
  bool _passwordVisible = false;

  /// When true, JWT is stored persistently and opening Quran Learning skips this screen if the token is valid.
  bool _stayLoggedIn = true;
  bool _checkingSavedSession = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_trySilentQlLogin());
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String get _roleLabel => switch (_role) {
    _LearningRole.student => 'Student',
    _LearningRole.teacher => 'Teacher',
    _LearningRole.parent => 'Parent',
  };

  Future<void> _completeLogin(
    QuranLearningAuthService service,
    Map<String, dynamic> res,
  ) async {
    final token = res['token'] as String?;
    if (token == null || token.isEmpty) {
      setState(() {
        _error = 'Login failed. Please try again.';
        _loading = false;
      });
      return;
    }
    await service.persistQuranLearningLogin(token, stayLoggedIn: _stayLoggedIn);
    service.setAuthToken(token);
    unawaited(sl<QlChatNotificationService>().start());
    ref.invalidate(quranLearningUserProvider);
    if (!mounted) return;

    if (!mounted) return;
    setState(() => _loading = false);
    switch (_role) {
      case _LearningRole.student:
        context.go('/quran-learning/student-dashboard');
      case _LearningRole.teacher:
        context.go('/quran-learning/teacher-dashboard');
      case _LearningRole.parent:
        context.go('/quran-learning/parent-dashboard');
    }
  }

  Future<void> _trySilentQlLogin() async {
    try {
      final storage = ref.read(authStorageProvider);
      final stay = await storage.getQuranLearningStayLoggedIn() ?? true;
      if (!stay || !mounted) return;
      final token = await storage.getQuranLearningToken();
      if (token == null || token.isEmpty || !mounted) return;

      final service = ref.read(quranLearningAuthServiceProvider);
      service.setAuthToken(token);
      final me = await service.getMe();
      final user = me['user'] as Map<String, dynamic>?;
      final route = _qlDashboardPathFromUser(user);
      if (route == null || !mounted) return;

      unawaited(sl<QlChatNotificationService>().start());
      ref.invalidate(quranLearningUserProvider);
      context.go(route);
    } catch (_) {
      final storage = ref.read(authStorageProvider);
      await storage.clearAllQuranLearningTokens();
      ref.read(quranLearningAuthServiceProvider).setAuthToken(null);
      await sl<QlChatNotificationService>().stop();
    } finally {
      if (mounted) setState(() => _checkingSavedSession = false);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final service = ref.read(quranLearningAuthServiceProvider);
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      if (email.isEmpty || password.isEmpty) {
        setState(() {
          _error = 'Please enter email and password';
          _loading = false;
        });
        return;
      }

      final qlRole = switch (_role) {
        _LearningRole.student => 'STUDENT',
        _LearningRole.teacher => 'TEACHER',
        _LearningRole.parent => 'PARENT',
      };
      final res = await service.login(
        email: email,
        password: password,
        quranLearningRole: qlRole,
        linkedStudentUserId: null,
      );
      await _completeLogin(service, res);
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark
        ? AppColors.backgroundDark
        : AppColors.backgroundLight;
    final primary = context.primaryColor;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.dividerLight;
    final muted = context.textSecondary;

    return Scaffold(
      backgroundColor: pageBg,
      body: Stack(
        children: [
          // Subtle ambient highlight in top-right corner.
          Positioned(
            top: -120,
            right: -100,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      primary.withValues(alpha: isDark ? 0.18 : 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -120,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      primary.withValues(alpha: isDark ? 0.10 : 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          constraints.maxHeight -
                          MediaQuery.of(context).padding.bottom -
                          24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _CircleIconButton(
                            isDark: isDark,
                            border: border,
                            muted: muted,
                            onTap: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/home');
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Center(child: _buildHero(context, isDark)),
                        const SizedBox(height: 24),
                        _buildFormCard(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          muted: muted,
                          border: border,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_checkingSavedSession)
            Positioned.fill(
              child: ColoredBox(
                color: pageBg.withValues(alpha: 0.92),
                child: const Center(
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context, bool isDark) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            gradient: context.primaryGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: const Icon(
            Icons.menu_book_rounded,
            size: 34,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Quran Learning',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Learn the Quran with guided teachers',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.35,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required Color muted,
    required Color border,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppColors.goldFaint,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Select your role',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _RoleTile(
                    label: 'Student',
                    icon: Icons.person_rounded,
                    selected: _role == _LearningRole.student,
                    primary: primary,
                    muted: muted,
                    border: border,
                    isDark: isDark,
                    onTap: () => setState(
                      () => _role = _LearningRole.student,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleTile(
                    label: 'Teacher',
                    icon: Icons.school_rounded,
                    selected: _role == _LearningRole.teacher,
                    primary: primary,
                    muted: muted,
                    border: border,
                    isDark: isDark,
                    onTap: () => setState(
                      () => _role = _LearningRole.teacher,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleTile(
                    label: 'Parent',
                    icon: Icons.groups_rounded,
                    selected: _role == _LearningRole.parent,
                    primary: primary,
                    muted: muted,
                    border: border,
                    isDark: isDark,
                    onTap: () => setState(
                      () => _role = _LearningRole.parent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _FieldLabel(label: 'Email address'),
            const SizedBox(height: 8),
            _AuthField(
              controller: _emailController,
              hintText: 'student@example.com',
              keyboardType: TextInputType.emailAddress,
              prefixIcon: Icons.alternate_email_rounded,
              isDark: isDark,
              primary: primary,
              border: border,
              muted: muted,
            ),
            const SizedBox(height: 16),
            _FieldLabel(label: 'Password'),
            const SizedBox(height: 8),
            _AuthField(
              controller: _passwordController,
              hintText: 'Enter your password',
              obscure: !_passwordVisible,
              prefixIcon: Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                onPressed: () => setState(
                  () => _passwordVisible = !_passwordVisible,
                ),
                splashRadius: 20,
                icon: Icon(
                  _passwordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: muted,
                ),
              ),
              isDark: isDark,
              primary: primary,
              border: border,
              muted: muted,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _loading
                        ? null
                        : () => setState(
                            () => _stayLoggedIn = !_stayLoggedIn,
                          ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _stayLoggedIn,
                              onChanged: _loading
                                  ? null
                                  : (v) => setState(
                                      () => _stayLoggedIn = v ?? true,
                                    ),
                              activeColor: primary,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              side: BorderSide(color: border, width: 1.5),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Stay logged in',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/forgot-password'),
                  style: TextButton.styleFrom(
                    foregroundColor: primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Forgot password?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _buildSignInButton(),
            const SizedBox(height: 18),
            Center(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 13,
                    color: muted,
                    fontWeight: FontWeight.w500,
                  ),
                  children: [
                    const TextSpan(text: "Don't have an account? "),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: () {
                          switch (_role) {
                            case _LearningRole.student:
                              context.push('/quran-learning/sign-up');
                            case _LearningRole.teacher:
                              context.push('/quran-learning/sign-up-teacher');
                            case _LearningRole.parent:
                              context.push('/quran-learning/sign-up-parent');
                          }
                        },
                        child: Text(
                          'Register here',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.primaryGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _loading ? null : _submit,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 54,
            child: Center(
              child: _loading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Sign in as $_roleLabel',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.primary,
    required this.muted,
    required this.border,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color primary;
  final Color muted;
  final Color border;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      primary.withValues(alpha: isDark ? 0.18 : 0.10),
                      primary.withValues(alpha: isDark ? 0.10 : 0.05),
                    ],
                  )
                : null,
            color: selected
                ? null
                : (isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : AppColors.bgBase),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? primary.withValues(alpha: 0.7)
                  : border,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: selected ? context.primaryGradient : null,
                  color: selected
                      ? null
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? Colors.transparent
                        : border.withValues(alpha: 0.9),
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: selected ? Colors.white : muted,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? context.textPrimary : muted,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.isDark,
    required this.border,
    required this.muted,
    required this.onTap,
  });

  final bool isDark;
  final Color border;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.white,
      shape: CircleBorder(side: BorderSide(color: border)),
      elevation: isDark ? 0 : 1.5,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0 : 0.06),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 16,
            color: muted,
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: context.textPrimary,
        letterSpacing: 0.1,
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    required this.isDark,
    required this.primary,
    required this.border,
    required this.muted,
    this.suffix,
    this.obscure = false,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData prefixIcon;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final bool isDark;
  final Color primary;
  final Color border;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final fill = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : AppColors.bgBase;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: border),
    );
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: TextStyle(
        color: context.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: muted.withValues(alpha: 0.75),
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: Icon(prefixIcon, size: 20, color: primary),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: suffix,
        filled: true,
        fillColor: fill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: outline,
        enabledBorder: outline,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),
    );
  }
}
