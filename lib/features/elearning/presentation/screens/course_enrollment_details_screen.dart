import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/elearning/lms_currency.dart';
import 'package:quran_app/features/issues/presentation/providers/issue_providers.dart';

/// Step 1 of enrollment: learner details & document uploads before payment.
class CourseEnrollmentDetailsScreen extends ConsumerStatefulWidget {
  const CourseEnrollmentDetailsScreen({
    super.key,
    required this.courseId,
    required this.courseTitle,
    required this.enrollmentFee,
    this.enrollmentCustomFields = const [],
  });

  final String courseId;
  final String courseTitle;
  final double enrollmentFee;
  final List<Map<String, dynamic>> enrollmentCustomFields;

  @override
  ConsumerState<CourseEnrollmentDetailsScreen> createState() =>
      _CourseEnrollmentDetailsScreenState();
}

const int _kMaxEnrollmentFiles = 5;
const List<String> _kAllowedExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'doc',
  'docx',
];

class _CourseEnrollmentDetailsScreenState
    extends ConsumerState<CourseEnrollmentDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();

  final List<PlatformFile> _pickedFiles = [];
  bool _uploading = false;
  bool get _isFreeCourse => widget.enrollmentFee <= 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = await ref.read(authUserProvider.future);
      if (!mounted || user == null) return;
      final name =
          user['fullName']?.toString() ?? user['name']?.toString() ?? '';
      final email = user['email']?.toString() ?? '';
      if (name.isNotEmpty) _nameController.text = name;
      if (email.isNotEmpty) _emailController.text = email;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDocuments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: _kAllowedExtensions,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      setState(() {
        for (final f in result.files) {
          if (_pickedFiles.length >= _kMaxEnrollmentFiles) break;
          final hasData =
              (f.path != null && f.path!.isNotEmpty) ||
              (f.bytes != null && f.bytes!.isNotEmpty);
          if (!hasData) continue;
          _pickedFiles.add(f);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open file picker: $e')),
        );
      }
    }
  }

  void _removeFile(int index) {
    setState(() => _pickedFiles.removeAt(index));
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate()) return;
    // Paid courses: require at least one upload. Free courses can proceed without files.
    if (!_isFreeCourse && _pickedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one document (Uploads).'),
        ),
      );
      return;
    }

    if (_isFreeCourse && _pickedFiles.isEmpty) {
      if (!mounted) return;
      context.push(
        '/e-learning/course/${widget.courseId}/enroll-payment',
        extra: <String, dynamic>{
          'courseId': widget.courseId,
          'courseTitle': widget.courseTitle,
          'enrollmentFee': widget.enrollmentFee,
          'learnerName': _nameController.text.trim(),
          'learnerEmail': _emailController.text.trim(),
          'learnerPhone': _phoneController.text.trim(),
          'notes': _notesController.text.trim(),
        },
      );
      return;
    }

    setState(() => _uploading = true);
    try {
      final paths = <String>[];
      final byteFiles = <({String name, Uint8List bytes})>[];
      for (final f in _pickedFiles) {
        if (f.path != null && f.path!.isNotEmpty) {
          paths.add(f.path!);
        } else if (f.bytes != null) {
          byteFiles.add((name: f.name, bytes: f.bytes!));
        }
      }
      if (paths.isEmpty && byteFiles.isEmpty) {
        throw Exception('Selected files could not be read. Try again.');
      }

      final urls = await ref
          .read(issueServiceProvider)
          .uploadEnrollmentDocuments(
            filePaths: paths,
            byteFiles: byteFiles.isEmpty ? null : byteFiles,
          );

      if (!mounted) return;
      context.push(
        '/e-learning/course/${widget.courseId}/enroll-payment',
        extra: <String, dynamic>{
          'courseId': widget.courseId,
          'courseTitle': widget.courseTitle,
          'enrollmentFee': widget.enrollmentFee,
          'learnerName': _nameController.text.trim(),
          'learnerEmail': _emailController.text.trim(),
          'learnerPhone': _phoneController.text.trim(),
          'uploads': urls.join(', '),
          'uploadUrls': urls,
          'notes': _notesController.text.trim(),
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Enrollment details'),
        backgroundColor: context.backgroundColor,
        elevation: 0,
        foregroundColor: context.textPrimary,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              widget.courseTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isFreeCourse
                  ? 'Course fee: Free'
                  : 'Course fee: ${formatLmsCourseFeeEt(widget.enrollmentFee)} (next step)',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please confirm your details. Upload any required documents for your enrollment (PDF, images, or Word — up to $_kMaxEnrollmentFiles files).',
              style: TextStyle(
                fontSize: 13,
                color: context.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              decoration: _dec(context, 'Full name *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailController,
              decoration: _dec(context, 'Email *'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Required';
                if (!v.contains('@')) return 'Enter a valid email';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phoneController,
              decoration: _dec(context, 'Phone number (optional)'),
              keyboardType: TextInputType.phone,
              validator: (v) => null,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Uploads *',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Material(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: _uploading || _pickedFiles.length >= _kMaxEnrollmentFiles
                    ? null
                    : _pickDocuments,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _pickedFiles.isEmpty
                          ? AppColors.softGold.withValues(alpha: 0.5)
                          : context.primaryColor.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        size: 40,
                        color: context.primaryColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _pickedFiles.length >= _kMaxEnrollmentFiles
                            ? 'Maximum $_kMaxEnrollmentFiles files'
                            : 'Tap to choose documents',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'PDF, JPG, PNG, Word — max $_kMaxEnrollmentFiles files',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondary,
                        ),
                      ),
                      if (kIsWeb)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'On web, pick files from your device.',
                            style: TextStyle(
                              fontSize: 11,
                              color: context.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_pickedFiles.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...List.generate(_pickedFiles.length, (i) {
                final f = _pickedFiles[i];
                final name = f.name;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(10),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.insert_drive_file_outlined,
                        color: context.primaryColor,
                      ),
                      title: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: context.textPrimary,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _uploading ? null : () => _removeFile(i),
                        color: context.textSecondary,
                      ),
                    ),
                  ),
                );
              }),
              if (_pickedFiles.length < _kMaxEnrollmentFiles)
                TextButton.icon(
                  onPressed: _uploading ? null : _pickDocuments,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add another file'),
                ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesController,
              decoration: _dec(context, 'Additional notes (optional)'),
              maxLines: 3,
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _uploading ? null : _continue,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _uploading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Continue',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec(BuildContext context, String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: context.surfaceColor,
    );
  }
}
