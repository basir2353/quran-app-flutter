import 'package:dio/dio.dart' show DioException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_teacher_kyc_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_grid_background.dart';

/// After OTP, teachers complete admin-configured KYC before the dashboard.
class QuranLearningTeacherKycOnboardingScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherKycOnboardingScreen({super.key});

  @override
  ConsumerState<QuranLearningTeacherKycOnboardingScreen> createState() =>
      _QuranLearningTeacherKycOnboardingScreenState();
}

class _QuranLearningTeacherKycOnboardingScreenState
    extends ConsumerState<QuranLearningTeacherKycOnboardingScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _pickedFiles = {};
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<Map<String, dynamic>> _fields = [];
  Map<String, dynamic>? _submission;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final bundle = await fetchTeacherKycBundle(auth.dio);
      if (!mounted) return;
      final fieldsRaw = bundle['fields'];
      final fields = fieldsRaw is List
          ? fieldsRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      final sub = bundle['submission'];
      Map<String, dynamic>? submission;
      if (sub is Map) submission = Map<String, dynamic>.from(sub);
      for (final c in _controllers.values) {
        c.dispose();
      }
      _controllers.clear();
      _pickedFiles.clear();
      for (final f in fields) {
        final key = f['fieldKey']?.toString() ?? '';
        if (key.isEmpty) continue;
        final t = f['fieldType']?.toString() ?? 'text';
        if (t != 'file') {
          _controllers[key] = TextEditingController();
        }
      }
      final resp = submission?['responses'];
      if (resp is Map) {
        final rm = Map<String, dynamic>.from(resp);
        for (final e in rm.entries) {
          final c = _controllers[e.key];
          if (c != null) {
            c.text = e.value?.toString() ?? '';
          }
        }
      }
      if (submission?['status']?.toString() == 'approved') {
        if (mounted) context.go('/quran-learning/teacher-dashboard');
        return;
      }
      setState(() {
        _fields = fields;
        _submission = submission;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is DioException ? dioErrorMessage(e) : e.toString();
      });
    }
  }

  bool get _anyRequired => _fields.any((f) => f['required'] == true);

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final text = <String, String>{};
      final files = <String, String>{};
      for (final f in _fields) {
        final key = f['fieldKey']?.toString() ?? '';
        if (key.isEmpty) continue;
        final t = f['fieldType']?.toString() ?? 'text';
        final req = f['required'] == true;
        if (t == 'file') {
          final path = _pickedFiles[key];
          if (path != null && path.isNotEmpty) {
            files[key] = path;
          } else {
            final prev = _submission?['responses'];
            final prevPath = prev is Map
                ? prev[key]?.toString().trim() ?? ''
                : '';
            if (req && prevPath.isEmpty) {
              setState(() {
                _submitting = false;
                _error = 'Please choose an image for ${f['label'] ?? key}.';
              });
              return;
            }
          }
        } else {
          final v = _controllers[key]?.text.trim() ?? '';
          text[key] = v;
          if (req && v.isEmpty) {
            setState(() {
              _submitting = false;
              _error = 'Please fill all required fields.';
            });
            return;
          }
        }
      }
      final res = await submitTeacherKyc(
        auth.dio,
        textResponses: text,
        filePaths: files,
      );
      if (res['skipped'] == true) {
        if (mounted) context.go('/quran-learning/teacher-dashboard');
        return;
      }
      if (!mounted) return;
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('KYC submitted. We will review it shortly.'),
          ),
        );
        context.go('/quran-learning/teacher-dashboard');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is DioException ? dioErrorMessage(e) : e.toString();
      });
    }
  }

  Future<void> _pickFile(String fieldKey) async {
    final picker = ImagePicker();
    final x = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (x == null) return;
    setState(() => _pickedFiles[fieldKey] = x.path);
  }

  void _goDashboard() {
    context.go('/quran-learning/teacher-dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AppColors.bgBase;
    final gridColor = (isDark ? Colors.white : AppColors.textPrimaryLight)
        .withValues(alpha: isDark ? 0.06 : 0.12);
    final primary = Theme.of(context).colorScheme.primary;
    final muted =
        Theme.of(
          context,
        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.75) ??
        Colors.black54;

    if (_loading) {
      return Scaffold(
        backgroundColor: pageBg,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_fields.isEmpty) {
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
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Teacher verification',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No verification steps are required right now. You can continue to your dashboard.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _goDashboard,
                      child: const Text('Continue'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final status = _submission?['status']?.toString();
    final pending = status == 'pending';
    final rejected = status == 'rejected';
    final reason = _submission?['rejectionReason']?.toString();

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
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Teacher verification (KYC)',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please provide the details below. Our team will review your submission.',
                    style: TextStyle(fontSize: 14, height: 1.35, color: muted),
                  ),
                  if (pending) ...[
                    const SizedBox(height: 12),
                    Material(
                      color: primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Your documents are under review. You can update and resubmit if needed.',
                          style: TextStyle(color: primary, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                  if (rejected && reason != null && reason.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Previous submission was rejected: $reason',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 20),
                  for (final f in _fields)
                    _buildField(context, f, primary, muted),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Submit for review'),
                  ),
                  if (!_anyRequired) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _submitting ? null : _goDashboard,
                      child: const Text('Skip for now'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(
    BuildContext context,
    Map<String, dynamic> f,
    Color primary,
    Color muted,
  ) {
    final key = f['fieldKey']?.toString() ?? '';
    final label = f['label']?.toString() ?? key;
    final required = f['required'] == true;
    final t = f['fieldType']?.toString() ?? 'text';
    final ph = f['placeholder']?.toString();
    final help = f['helpText']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  required ? '$label *' : label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          if (help != null && help.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(help, style: TextStyle(fontSize: 12, color: muted)),
          ],
          const SizedBox(height: 8),
          if (t == 'file') ...[
            OutlinedButton.icon(
              onPressed: () => _pickFile(key),
              icon: const Icon(Icons.photo_outlined),
              label: Text(
                _pickedFiles[key] != null ? 'Change image' : 'Choose image',
              ),
            ),
            if (_pickedFiles[key] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  p.basename(_pickedFiles[key]!),
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
          ] else if (t == 'textarea') ...[
            TextField(
              controller: _controllers[key],
              maxLines: 4,
              decoration: InputDecoration(
                hintText: ph,
                border: const OutlineInputBorder(),
              ),
            ),
          ] else ...[
            TextField(
              controller: _controllers[key],
              decoration: InputDecoration(
                hintText: ph,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
