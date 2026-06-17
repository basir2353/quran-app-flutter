// DropdownButtonFormField still uses `value` for controlled selection; SDK warns
// about `initialValue` for FormField — keep until upstream pattern is stable.
// ignore_for_file: deprecated_member_use

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/network/auth_api_config.dart';
import 'package:quran_app/core/validation/email_validation.dart';
import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_et_phone.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_grid_background.dart';

/// Derives a valid [username] (3–32 chars, [a-zA-Z0-9_-]) from email or full name.
///
/// When the address has a domain, uses `local_domain` (not just the local part)
/// so `abdi@gmail.com` and `abdi@123` do not both map to `abdi`, which would
/// collide in the backend username table.
String deriveQuranLearningUsername(String email, String fullName) {
  final trimmed = email.trim().toLowerCase();
  final at = trimmed.indexOf('@');
  final rawLocal = at >= 0 ? trimmed.substring(0, at) : trimmed;
  final rawDomain = at >= 0 && at + 1 < trimmed.length
      ? trimmed.substring(at + 1)
      : '';

  final localPart = rawLocal
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '')
      .toLowerCase();
  final domainPart = rawDomain
      .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
      .toLowerCase();

  String fromEmail;
  if (localPart.isNotEmpty && domainPart.isNotEmpty) {
    fromEmail = '${localPart}_$domainPart';
    if (fromEmail.length > 32) {
      fromEmail = fromEmail.substring(0, 32);
    }
    fromEmail = fromEmail.replaceAll(RegExp(r'^[_-]+|[_-]+$'), '');
  } else if (localPart.isNotEmpty) {
    fromEmail = localPart;
  } else if (domainPart.isNotEmpty) {
    fromEmail = domainPart;
  } else {
    fromEmail = '';
  }

  if (fromEmail.length >= 3 &&
      fromEmail.length <= 32 &&
      RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(fromEmail)) {
    return fromEmail;
  }
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return 'student_${DateTime.now().millisecondsSinceEpoch % 1000000000}'
        .substring(0, 32);
  }
  fromEmail = parts
      .map((p) {
        final t = p.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        return t.isEmpty ? 'x' : t;
      })
      .join('_');
  if (fromEmail.length < 3) {
    fromEmail = '${fromEmail}_usr';
  }
  if (fromEmail.length > 32) {
    fromEmail = fromEmail.substring(0, 32);
  }
  return fromEmail;
}

class QuranLearningStudentSignUpScreen extends ConsumerStatefulWidget {
  const QuranLearningStudentSignUpScreen({super.key});

  @override
  ConsumerState<QuranLearningStudentSignUpScreen> createState() =>
      _QuranLearningStudentSignUpScreenState();
}

class _QuranLearningStudentSignUpScreenState
    extends ConsumerState<QuranLearningStudentSignUpScreen> {
  static const _defaultLearningTimes = [
    'Morning (5 AM - 12 PM)',
    'Afternoon (12 PM - 5 PM)',
    'Evening (5 PM - 10 PM)',
  ];
  static const _defaultLearningGoals = [
    'Learn to Read',
    'Memorization (Hifz)',
    'Tajweed',
    'Revision',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _ageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryCityController = TextEditingController();
  final _guardianNameController = TextEditingController();
  final _guardianPhoneController = TextEditingController();

  String _gender = 'male';
  String _guardianRelationship = 'Father';

  List<String> _learningTimes = [..._defaultLearningTimes];
  String _preferredLearningTime = _defaultLearningTimes[1];
  bool _learningTimesLoading = true;

  static const _defaultLanguages = [
    'English',
    'Arabic',
    'Urdu',
    'Bengali',
    'French',
    'Other',
  ];
  List<String> _languageOptions = [..._defaultLanguages];
  String _preferredLanguage = 'English';

  List<String> _learningGoals = [..._defaultLearningGoals];
  String _learningGoal = _defaultLearningGoals.first;

  static const int _stepCount = 5;
  static const List<String> _stepTitles = [
    'Account',
    'Password',
    'About you',
    'Guardian',
    'Learning',
  ];

  /// Current wizard step (0 … [_stepCount] - 1).
  int _stepIndex = 0;

  /// When true, every field validator runs (used on final submit).
  bool _validateAllSteps = false;

  bool _validateAccountStep() => _stepIndex == 0 || _validateAllSteps;
  bool _validatePasswordStep() => _stepIndex == 1 || _validateAllSteps;
  bool _validatePersonalStep() => _stepIndex == 2 || _validateAllSteps;
  bool _validateGuardianStep() => _stepIndex == 3 || _validateAllSteps;
  bool _validateLearningStep() => _stepIndex == 4 || _validateAllSteps;

  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPreferredLearningTimes();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _ageController.dispose();
    _phoneController.dispose();
    _countryCityController.dispose();
    _guardianNameController.dispose();
    _guardianPhoneController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferredLearningTimes() async {
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: AuthApiConfig.baseUrl,
          connectTimeout: const Duration(milliseconds: 7000),
          receiveTimeout: const Duration(milliseconds: 7000),
          headers: const {'Accept': 'application/json'},
        ),
      );
      final settingsRes = await dio.get('/api/quran-learning/signup-settings');
      final data = settingsRes.data is Map<String, dynamic>
          ? settingsRes.data as Map<String, dynamic>
          : <String, dynamic>{};

      final dynamic raw = data['preferredLearningTimes'];
      final dynamic rawGoals = data['learningGoals'];
      final dynamic rawLangs = data['preferredLanguages'];
      final times = <String>[];
      final goals = <String>[];
      final langs = <String>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is String) {
            final t = item.trim();
            if (t.isNotEmpty && !times.contains(t)) {
              times.add(t);
            }
          }
        }
      }
      if (rawGoals is List) {
        for (final item in rawGoals) {
          if (item is String) {
            final t = item.trim();
            if (t.isNotEmpty && !goals.contains(t)) {
              goals.add(t);
            }
          }
        }
      }
      if (rawLangs is List) {
        for (final item in rawLangs) {
          if (item is String) {
            final t = item.trim();
            if (t.isNotEmpty && !langs.contains(t)) {
              langs.add(t);
            }
          }
        }
      }
      if (!mounted) return;
      final selectedTime = times.contains(_preferredLearningTime)
          ? _preferredLearningTime
          : (times.isNotEmpty ? times.first : _preferredLearningTime);
      final selectedGoal = goals.contains(_learningGoal)
          ? _learningGoal
          : (goals.isNotEmpty ? goals.first : _learningGoal);
      final selectedLang = langs.contains(_preferredLanguage)
          ? _preferredLanguage
          : (langs.isNotEmpty ? langs.first : _preferredLanguage);
      setState(() {
        if (times.isNotEmpty) _learningTimes = times;
        if (goals.isNotEmpty) _learningGoals = goals;
        if (langs.isNotEmpty) _languageOptions = langs;
        _preferredLearningTime = selectedTime;
        _learningGoal = selectedGoal;
        _preferredLanguage = selectedLang;
        _learningTimesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _learningTimesLoading = false);
    }
  }

  void _goBack() {
    if (_stepIndex > 0) {
      setState(() {
        _stepIndex--;
        _validateAllSteps = false;
        _error = null;
      });
    } else {
      context.pop();
    }
  }

  void _goNext() {
    setState(() => _validateAllSteps = false);
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please fix the errors on this step.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (_stepIndex < _stepCount - 1) {
      setState(() => _stepIndex++);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _validateAllSteps = true;
    });
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      setState(() => _validateAllSteps = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please fill all required fields. Go back through the steps to fix any issues.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    setState(() => _validateAllSteps = false);

    final fullName = _fullNameController.text.trim();

    final metadata = <String, dynamic>{
      'role': 'quran_learning_student',
      'fullName': fullName,
      'age':
          int.tryParse(_ageController.text.trim()) ??
          _ageController.text.trim(),
      'gender': _gender,
      'countryCity': _countryCityController.text.trim(),
      'guardian': {
        'name': _guardianNameController.text.trim(),
        'phone': qlComposeEthiopiaPhone(_guardianPhoneController.text),
        'relationship': _guardianRelationship,
      },
      'learningPreferences': {
        'preferredLearningTime': _preferredLearningTime,
        'preferredLanguage': _preferredLanguage,
        'learningGoal': _learningGoal,
      },
    };

    setState(() => _loading = true);
    try {
      await _registerAndGoToOtp(metadata: metadata);
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 422) {
        try {
          await _registerAndGoToOtp(metadata: null);
          return;
        } on DioException catch (e2) {
          if (!mounted) return;
          setState(() {
            _error = dioErrorMessage(e2);
            _loading = false;
          });
          return;
        }
      }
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

  Future<void> _registerAndGoToOtp({
    required Map<String, dynamic>? metadata,
  }) async {
    final email = _emailController.text.trim();
    final phone = qlComposeEthiopiaPhone(_phoneController.text);
    final password = _passwordController.text;
    final fullName = _fullNameController.text.trim();
    final username = deriveQuranLearningUsername(email, fullName);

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
        'postAuthRoute': '/quran-learning/entrance-exam',
        'quranLearningSession': true,
      },
    );
  }

  InputDecoration _fieldDecoration({
    required BuildContext context,
    required Color border,
    required Color primary,
    bool isDark = false,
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

  String _stepSubtitle(int step) {
    return switch (step) {
      0 => 'Your name and email for this account.',
      1 => 'Choose a secure password.',
      2 => 'Tell us about the student.',
      3 => 'Guardian contact details.',
      4 => 'When and how you prefer to learn.',
      _ => '',
    };
  }

  Widget _buildStepAccount(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color primary,
    required Color muted,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel('Account details', labelColor),
        const SizedBox(height: 10),
        _LabeledField(
          label: 'Full Name',
          child: TextFormField(
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
              hint: 'e.g. Ahmad Abdullah',
            ),
            validator: (v) {
              if (!_validateAccountStep()) return null;
              if (v == null || v.trim().isEmpty) return 'Required';
              return null;
            },
          ),
        ),
        const SizedBox(height: 14),
        _LabeledField(
          label: 'Email Address',
          child: TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
              hint: 'you@example.com',
            ),
            validator: (v) {
              if (!_validateAccountStep()) return null;
              if (v == null || v.trim().isEmpty) return 'Required';
              return emailFormatValidationMessage(v);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStepPassword(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color primary,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel('Password', labelColor),
        const SizedBox(height: 10),
        _LabeledField(
          label: 'Password',
          child: TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
            ),
            validator: (v) {
              if (!_validatePasswordStep()) return null;
              if (v == null || v.isEmpty) return 'Required';
              if (v.length < 8) return 'At least 8 characters';
              return null;
            },
          ),
        ),
        const SizedBox(height: 14),
        _LabeledField(
          label: 'Confirm password',
          child: TextFormField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
            ),
            validator: (v) {
              if (!_validatePasswordStep()) return null;
              if (v != _passwordController.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStepPersonal(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color primary,
    required Color muted,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel('Personal information', labelColor),
        const SizedBox(height: 10),
        _LabeledField(
          label: 'Age',
          child: TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
              hint: 'e.g. 12',
            ),
            validator: (v) {
              if (!_validatePersonalStep()) return null;
              if (v == null || v.trim().isEmpty) return 'Required';
              return null;
            },
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Gender',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _GenderChip(
                label: 'Male',
                selected: _gender == 'male',
                primary: primary,
                border: border,
                isDark: isDark,
                onTap: () => setState(() => _gender = 'male'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _GenderChip(
                label: 'Female',
                selected: _gender == 'female',
                primary: primary,
                border: border,
                isDark: isDark,
                onTap: () => setState(() => _gender = 'female'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Ethiopia (+251). Type only the 9-digit mobile number after the code.',
          style: TextStyle(fontSize: 11, height: 1.35, color: muted),
        ),
        const SizedBox(height: 6),
        _LabeledField(
          label: 'Phone Number',
          child: TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.number,
            inputFormatters: qlEthiopiaPhoneInputFormatters,
            decoration: _fieldDecoration(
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
            validator: (v) {
              if (!_validatePersonalStep()) return null;
              return qlValidateEthiopiaPhoneRequired(v);
            },
          ),
        ),
        const SizedBox(height: 14),
        _LabeledField(
          label: 'Country / City',
          child: TextFormField(
            controller: _countryCityController,
            textCapitalization: TextCapitalization.words,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
              hint: 'e.g. Addis Ababa, Ethiopia',
            ),
            validator: (v) {
              if (!_validatePersonalStep()) return null;
              if (v == null || v.trim().isEmpty) return 'Required';
              return null;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStepGuardian(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color primary,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel('Guardian information', labelColor),
        const SizedBox(height: 10),
        _LabeledField(
          label: 'Guardian Name',
          child: TextFormField(
            controller: _guardianNameController,
            textCapitalization: TextCapitalization.words,
            decoration: _fieldDecoration(
              context: context,
              border: border,
              primary: primary,
              isDark: isDark,
              hint: 'Full name',
            ),
            validator: (v) {
              if (!_validateGuardianStep()) return null;
              if (v == null || v.trim().isEmpty) return 'Required';
              return null;
            },
          ),
        ),
        const SizedBox(height: 14),
        _LabeledField(
          label: 'Guardian Phone',
          child: TextFormField(
            controller: _guardianPhoneController,
            keyboardType: TextInputType.number,
            inputFormatters: qlEthiopiaPhoneInputFormatters,
            decoration: _fieldDecoration(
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
            validator: (v) {
              if (!_validateGuardianStep()) return null;
              return qlValidateEthiopiaPhoneRequired(v);
            },
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Relationship',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _guardianRelationship,
          decoration: _fieldDecoration(
            context: context,
            border: border,
            primary: primary,
            isDark: isDark,
          ),
          items: const [
            DropdownMenuItem(value: 'Father', child: Text('Father')),
            DropdownMenuItem(value: 'Mother', child: Text('Mother')),
            DropdownMenuItem(value: 'Guardian', child: Text('Guardian')),
            DropdownMenuItem(value: 'Other', child: Text('Other')),
          ],
          onChanged: (v) {
            if (v != null) {
              setState(() => _guardianRelationship = v);
            }
          },
        ),
      ],
    );
  }

  Widget _buildStepLearning(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color primary,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel('Learning preferences', labelColor),
        const SizedBox(height: 10),
        Text(
          'Preferred Learning Time',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _preferredLearningTime,
          decoration: _fieldDecoration(
            context: context,
            border: border,
            primary: primary,
            isDark: isDark,
          ),
          items: _learningTimes
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          validator: (v) {
            if (!_validateLearningStep()) return null;
            if (v == null || v.trim().isEmpty) {
              return 'Select preferred learning time';
            }
            return null;
          },
          hint: _learningTimesLoading ? const Text('Loading options...') : null,
          onChanged: (v) {
            if (v != null) {
              setState(() => _preferredLearningTime = v);
            }
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Preferred Language',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _preferredLanguage,
          decoration: _fieldDecoration(
            context: context,
            border: border,
            primary: primary,
            isDark: isDark,
          ),
          items: _languageOptions
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _preferredLanguage = v);
            }
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Learning Goal',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _learningGoal,
          decoration: _fieldDecoration(
            context: context,
            border: border,
            primary: primary,
            isDark: isDark,
          ),
          items: _learningGoals
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _learningGoal = v);
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _loading ? null : _goBack,
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: muted,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Student signup',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Step ${_stepIndex + 1} of $_stepCount · ${_stepTitles[_stepIndex]}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (_stepIndex + 1) / _stepCount,
                            minHeight: 6,
                            backgroundColor: border,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _stepSubtitle(_stepIndex),
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: IndexedStack(
                        index: _stepIndex,
                        children: [
                          _buildStepAccount(
                            context,
                            isDark: isDark,
                            border: border,
                            primary: primary,
                            muted: muted,
                            labelColor: labelColor,
                          ),
                          _buildStepPassword(
                            context,
                            isDark: isDark,
                            border: border,
                            primary: primary,
                            labelColor: labelColor,
                          ),
                          _buildStepPersonal(
                            context,
                            isDark: isDark,
                            border: border,
                            primary: primary,
                            muted: muted,
                            labelColor: labelColor,
                          ),
                          _buildStepGuardian(
                            context,
                            isDark: isDark,
                            border: border,
                            primary: primary,
                            labelColor: labelColor,
                          ),
                          _buildStepLearning(
                            context,
                            isDark: isDark,
                            border: border,
                            primary: primary,
                            labelColor: labelColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                          const SizedBox(height: 12),
                        ],
                        Row(
                          children: [
                            if (_stepIndex > 0) ...[
                              OutlinedButton(
                                onPressed: _loading ? null : _goBack,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  side: BorderSide(color: border),
                                ),
                                child: Text(
                                  'Previous',
                                  style: TextStyle(
                                    color: context.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: _loading
                                      ? null
                                      : (_stepIndex == _stepCount - 1
                                            ? _submit
                                            : _goNext),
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
                                          _stepIndex == _stepCount - 1
                                              ? 'Create account'
                                              : 'Continue',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton(
                            onPressed: _loading ? null : () => context.pop(),
                            child: Text(
                              'Already have an account? Sign in',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, this.color);

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final labelColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textPrimaryDark
        : AppColors.textPrimaryLight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _GenderChip extends StatelessWidget {
  const _GenderChip({
    required this.label,
    required this.selected,
    required this.primary,
    required this.border,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color primary;
  final Color border;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? primary
        : Theme.of(context).textTheme.bodyMedium?.color;
    final bg = selected
        ? primary.withValues(alpha: isDark ? 0.18 : 0.1)
        : (isDark ? AppColors.backgroundDark : Colors.white);
    final bd = selected ? primary : border;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: bd, width: selected ? 1.5 : 1),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
