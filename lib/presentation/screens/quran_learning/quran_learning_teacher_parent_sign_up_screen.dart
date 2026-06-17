import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/validation/email_validation.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_et_phone.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_grid_background.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_sign_up_screen.dart';

/// Teacher or parent registration (OTP same as student flow).
enum QuranLearningSimpleSignupKind { teacher, parent }

extension on QuranLearningSimpleSignupKind {
  String get title => switch (this) {
    QuranLearningSimpleSignupKind.teacher => 'Teacher signup',
    QuranLearningSimpleSignupKind.parent => 'Parent signup',
  };

  String get subtitle => switch (this) {
    QuranLearningSimpleSignupKind.teacher =>
      'Create your teacher account to manage classes and students.',
    QuranLearningSimpleSignupKind.parent =>
      'Create your parent account to follow your child’s learning.',
  };

  /// Backend [parseQuranLearningRoleFromMetadata] accepts these.
  String get metadataRoleKey => switch (this) {
    QuranLearningSimpleSignupKind.teacher => 'quran_learning_teacher',
    QuranLearningSimpleSignupKind.parent => 'quran_learning_parent',
  };

  String get postOtpRoute => switch (this) {
    QuranLearningSimpleSignupKind.teacher =>
      '/quran-learning/teacher-kyc-onboarding',
    QuranLearningSimpleSignupKind.parent => '/quran-learning/parent-dashboard',
  };

  String get emailHint => switch (this) {
    QuranLearningSimpleSignupKind.teacher => 'teacher@example.com',
    QuranLearningSimpleSignupKind.parent => 'parent@example.com',
  };
}

class QuranLearningTeacherParentSignUpScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherParentSignUpScreen({super.key, required this.kind});

  final QuranLearningSimpleSignupKind kind;

  @override
  ConsumerState<QuranLearningTeacherParentSignUpScreen> createState() =>
      _QuranLearningTeacherParentSignUpScreenState();
}

class _QuranLearningTeacherParentSignUpScreenState
    extends ConsumerState<QuranLearningTeacherParentSignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _childStudentIdController = TextEditingController();

  final List<String> _pendingChildStudentIds = [];

  bool _loading = false;
  String? _error;

  /// Teacher signup: options from admin (`GET /api/quran-learning/teacher-specializations`).
  List<Map<String, dynamic>> _teacherSpecs = [];
  bool _teacherSpecsLoading = false;
  String? _teacherSpecsError;
  String? _selectedTeacherSpecializationId;

  @override
  void initState() {
    super.initState();
    if (widget.kind == QuranLearningSimpleSignupKind.teacher) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadTeacherSpecializations(),
      );
    }
  }

  Future<void> _loadTeacherSpecializations() async {
    setState(() {
      _teacherSpecsLoading = true;
      _teacherSpecsError = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      final list = await auth.fetchPublicTeacherSpecializations();
      if (!mounted) return;
      setState(() {
        _teacherSpecs = list;
        _teacherSpecsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _teacherSpecsLoading = false;
        _teacherSpecsError =
            'Could not load specialization list. Check your connection and try again.';
      });
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _childStudentIdController.dispose();
    super.dispose();
  }

  void _addPendingChildId() {
    final raw = _childStudentIdController.text.trim();
    if (raw.isEmpty) return;
    if (_pendingChildStudentIds.contains(raw)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This student ID is already in your list.'),
        ),
      );
      return;
    }
    setState(() {
      _pendingChildStudentIds.add(raw);
      _childStudentIdController.clear();
    });
  }

  void _removePendingChildId(String id) {
    setState(() => _pendingChildStudentIds.remove(id));
  }

  bool _passwordMeetsPolicy(String p) {
    if (p.length < 8) return false;
    return RegExp(r'^(?=.*[A-Za-z])(?=.*\d)').hasMatch(p);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final email = _emailController.text.trim();
    final fullName = _fullNameController.text.trim();
    final phone = qlComposeEthiopiaPhone(_phoneController.text);
    final password = _passwordController.text;
    final username = deriveQuranLearningUsername(email, fullName);

    final metadata = <String, dynamic>{
      'role': widget.kind.metadataRoleKey,
      'fullName': fullName,
      if (phone.isNotEmpty) 'phone': phone,
      if (widget.kind == QuranLearningSimpleSignupKind.parent &&
          _pendingChildStudentIds.isNotEmpty)
        'linkedChildStudentPublicIds': List<String>.from(
          _pendingChildStudentIds,
        ),
      if (widget.kind == QuranLearningSimpleSignupKind.teacher &&
          (_selectedTeacherSpecializationId?.isNotEmpty ?? false))
        'teacherSpecializationId': _selectedTeacherSpecializationId,
    };

    setState(() {
      _error = null;
      _loading = true;
    });

    try {
      final qlAuth = ref.read(quranLearningAuthServiceProvider);
      final res = await qlAuth.register(
        email: email,
        phone: phone.isEmpty ? null : phone,
        username: username,
        password: password,
        registrationMetadata: metadata,
      );
      final devOtp = res['devOtp']?.toString();
      final staticOtp = res['staticOtp'] == true;
      if (!mounted) return;
      setState(() => _loading = false);
      context.push(
        '/verify-otp',
        extra: {
          'email': email,
          'phone': phone.isEmpty ? null : phone,
          'password': password,
          'devOtp': devOtp,
          'staticOtp': staticOtp,
          'postAuthRoute': widget.kind.postOtpRoute,
          'quranLearningSession': true,
        },
      );
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = dioErrorMessage(e);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Registration failed. Please try again.';
        _loading = false;
      });
    }
  }

  InputDecoration _decoration({
    required BuildContext context,
    required Color border,
    required Color primary,
    required bool isDark,
    String? hint,
    String? prefixText,
    TextStyle? prefixStyle,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixText: prefixText,
      prefixStyle: prefixStyle,
      filled: true,
      fillColor: isDark ? AppColors.backgroundDark : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
    );
  }

  Widget _signupRoleStrip({
    required bool isDark,
    required Color border,
    required Color primary,
    required Color labelColor,
    required Color muted,
  }) {
    final cardFill = isDark ? AppColors.backgroundDark : Colors.white;
    Widget segment({
      required bool selected,
      required String label,
      required IconData icon,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              decoration: BoxDecoration(
                color: selected
                    ? primary.withValues(alpha: isDark ? 0.22 : 0.1)
                    : cardFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? primary : border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(icon, size: 26, color: selected ? primary : muted),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? primary : labelColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        segment(
          selected: false,
          label: 'Student',
          icon: Icons.school_outlined,
          onTap: () => context.go('/quran-learning/sign-up'),
        ),
        const SizedBox(width: 8),
        segment(
          selected: widget.kind == QuranLearningSimpleSignupKind.teacher,
          label: 'Teacher',
          icon: Icons.person_outline,
          onTap: () => context.go('/quran-learning/sign-up-teacher'),
        ),
        const SizedBox(width: 8),
        segment(
          selected: widget.kind == QuranLearningSimpleSignupKind.parent,
          label: 'Parent',
          icon: Icons.family_restroom_outlined,
          onTap: () => context.go('/quran-learning/sign-up-parent'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AppColors.bgBase;
    final gridColor = (isDark ? Colors.white : AppColors.textPrimaryLight)
        .withValues(alpha: isDark ? 0.06 : 0.12);
    final primary = context.primaryColor;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE5E0D8);
    final muted = context.textSecondary;
    final labelColor = context.textPrimary.withValues(alpha: 0.85);
    final isParent = k == QuranLearningSimpleSignupKind.parent;
    final headline = isParent ? 'Join Madarasa today' : k.title;
    final subtitle = isParent
        ? 'Create your account and link one or more student IDs.'
        : k.subtitle;

    return Scaffold(
      backgroundColor: pageBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: QuranLearningGridPainter(color: gridColor),
            ),
          ),
          SafeArea(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => context.pop(),
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                    _signupRoleStrip(
                      isDark: isDark,
                      border: border,
                      primary: primary,
                      labelColor: labelColor,
                      muted: muted,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      headline,
                      style: TextStyle(
                        fontSize: isParent ? 24 : 20,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      'Account details',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Divider(height: 24, color: border),
                    Text(
                      'Full name',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _fullNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration(
                        context: context,
                        border: border,
                        primary: primary,
                        isDark: isDark,
                        hint: isParent ? 'e.g. Ahmad Abdullah' : null,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Email address',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _decoration(
                        context: context,
                        border: border,
                        primary: primary,
                        isDark: isDark,
                        hint: isParent ? 'you@example.com' : k.emailHint,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        return emailFormatValidationMessage(v);
                      },
                    ),
                    if (!isParent) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Phone (optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ethiopia (+251). Enter 9 digits after the code.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.number,
                        inputFormatters: qlEthiopiaPhoneInputFormatters,
                        decoration: _decoration(
                          context: context,
                          border: border,
                          primary: primary,
                          isDark: isDark,
                          prefixText: '$qlEthiopiaPhonePrefix ',
                          prefixStyle: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: labelColor,
                          ),
                          hint: '9XXXXXXXX',
                        ),
                        validator: qlValidateEthiopiaPhoneOptional,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'At least 8 characters, with one letter and one number.',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                    const SizedBox(height: 8),
                    if (isParent)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Password',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: labelColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: true,
                                  decoration: _decoration(
                                    context: context,
                                    border: border,
                                    primary: primary,
                                    isDark: isDark,
                                  ),
                                  validator: (v) {
                                    if (v == null || v.isEmpty)
                                      return 'Required';
                                    if (!_passwordMeetsPolicy(v)) {
                                      return 'Use 8+ characters with a letter and a number';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Confirm',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: labelColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _confirmPasswordController,
                                  obscureText: true,
                                  decoration: _decoration(
                                    context: context,
                                    border: border,
                                    primary: primary,
                                    isDark: isDark,
                                  ),
                                  validator: (v) {
                                    if (v != _passwordController.text) {
                                      return 'No match';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      Text(
                        'Password',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: _decoration(
                          context: context,
                          border: border,
                          primary: primary,
                          isDark: isDark,
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (!_passwordMeetsPolicy(v)) {
                            return 'Use 8+ characters with a letter and a number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Confirm password',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: true,
                        decoration: _decoration(
                          context: context,
                          border: border,
                          primary: primary,
                          isDark: isDark,
                        ),
                        validator: (v) {
                          if (v != _passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Specialization',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Choose the area that best describes your teaching. Your school configures these options in the admin portal.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_teacherSpecsLoading)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(
                            borderRadius: BorderRadius.circular(4),
                            color: primary,
                          ),
                        )
                      else if (_teacherSpecsError != null)
                        Text(
                          _teacherSpecsError!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                          ),
                        )
                      else if (_teacherSpecs.isEmpty)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'No specializations are available yet. Ask an administrator to add options under Quran Learning → Teacher specializations, then tap retry.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: muted,
                              ),
                            ),
                            TextButton(
                              onPressed: _loadTeacherSpecializations,
                              child: Text(
                                'Retry',
                                style: TextStyle(color: primary),
                              ),
                            ),
                          ],
                        )
                      else
                        DropdownButtonFormField<String>(
                          value:
                              _selectedTeacherSpecializationId != null &&
                                  _teacherSpecs.any(
                                    (s) =>
                                        s['id']?.toString() ==
                                        _selectedTeacherSpecializationId,
                                  )
                              ? _selectedTeacherSpecializationId
                              : null,
                          decoration: _decoration(
                            context: context,
                            border: border,
                            primary: primary,
                            isDark: isDark,
                            hint: 'e.g. Tajweed & Memorization',
                          ),
                          items: [
                            for (final s in _teacherSpecs)
                              if (s['id'] != null &&
                                  s['id'].toString().trim().isNotEmpty)
                                DropdownMenuItem<String>(
                                  value: s['id'].toString(),
                                  child: Text(
                                    s['label']?.toString() ?? '—',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: (v) => setState(
                            () => _selectedTeacherSpecializationId = v,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Please select a specialization';
                            }
                            return null;
                          },
                        ),
                      if (!_teacherSpecsLoading &&
                          _teacherSpecsError != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _loadTeacherSpecializations,
                          child: Text(
                            'Retry',
                            style: TextStyle(color: primary),
                          ),
                        ),
                      ],
                    ],
                    if (isParent) ...[
                      const SizedBox(height: 26),
                      Text(
                        'Family details',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Divider(height: 24, color: border),
                      Text(
                        'Link your children',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: labelColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Enter each child’s student ID, then tap + to add another.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _childStudentIdController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: _decoration(
                                context: context,
                                border: border,
                                primary: primary,
                                isDark: isDark,
                                hint: 'e.g. st1 or 6-char ID',
                              ),
                              onFieldSubmitted: (_) => _addPendingChildId(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 48,
                            width: 48,
                            child: Material(
                              color: primary,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: _addPendingChildId,
                                borderRadius: BorderRadius.circular(12),
                                child: const Icon(
                                  Icons.add,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_pendingChildStudentIds.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _pendingChildStudentIds
                              .map(
                                (id) => InputChip(
                                  label: Text(id),
                                  onDeleted: () => _removePendingChildId(id),
                                  deleteIconColor: primary,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        'Demo / dev: st1–st9 map to students in signup order. In production use each child’s 6-character Student ID.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed:
                            _loading ||
                                (!isParent &&
                                    (_teacherSpecsLoading ||
                                        _teacherSpecs.isEmpty ||
                                        _teacherSpecsError != null))
                            ? null
                            : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isParent
                                    ? 'Create Account as Parent'
                                    : 'Create Account as Teacher',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () => context.go('/quran-learning'),
                        child: Text.rich(
                          TextSpan(
                            style: TextStyle(color: muted, fontSize: 14),
                            children: [
                              const TextSpan(text: 'Already have an account? '),
                              TextSpan(
                                text: 'Sign in',
                                style: TextStyle(
                                  color: primary,
                                  fontWeight: FontWeight.w700,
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
        ],
      ),
    );
  }
}
