import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../providers/issue_providers.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';

class ReportIssueScreen extends ConsumerStatefulWidget {
  const ReportIssueScreen({super.key});

  @override
  ConsumerState<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends ConsumerState<ReportIssueScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  String? _selectedCategoryId;
  final List<String> _imagePaths = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_imagePaths.length >= 5) {
      _showError('Maximum 5 images allowed.');
      return;
    }
    try {
      final images = await _picker.pickMultiImage(imageQuality: 80);
      if (images.isNotEmpty) {
        setState(() {
          final remaining = 5 - _imagePaths.length;
          _imagePaths.addAll(images.take(remaining).map((x) => x.path));
        });
      }
    } catch (e) {
      _showError('Failed to pick images: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.goldDeep,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showAccountNotFoundDialog(String error) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Session Expired'),
        content: Text(
          error.contains('not found')
              ? 'Your account was not found on this server. This can happen if the database was reset.\n\nPlease log out and register a new account.'
              : 'Your session has expired. Please log out and log in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              // Clear token and navigate to login
              final storage = ref.read(authStorageProvider);
              await storage.deleteToken();
              if (mounted) context.go('/login');
            },
            child: const Text('Log Out & Re-Register'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    // Scroll to top so validation errors are visible
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    if (!_formKey.currentState!.validate()) {
      _showError(
        'Please fix the errors above (e.g. title must be at least 5 characters).',
      );
      return;
    }

    if (_selectedCategoryId == null) {
      _showError('Please select a category.');
      return;
    }

    final notifier = ref.read(submitIssueNotifierProvider.notifier);

    bool success = false;
    try {
      success = await notifier.submit(
        title: _titleController.text.trim(),
        categoryId: _selectedCategoryId!,
        description: _descriptionController.text.trim().isNotEmpty
            ? _descriptionController.text.trim()
            : null,
        imagePaths: _imagePaths.isNotEmpty
            ? List<String>.from(_imagePaths)
            : null,
        location: _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : null,
      );
    } catch (e) {
      _showError('Unexpected error: $e');
      return;
    }

    if (!mounted) return;

    if (success) {
      // Invalidate BEFORE popping so the list refreshes when the user navigates back
      ref.invalidate(myIssuesProvider);
      _showSuccess('Issue submitted successfully!');
      context.pop();
    } else {
      final error =
          ref.read(submitIssueNotifierProvider).error ??
          'Failed to submit issue.';

      // If the account doesn't exist in the DB, prompt user to re-register
      if (error.contains('not found') ||
          error.contains('log out') ||
          error.contains('401') ||
          error.contains('expired')) {
        _showAccountNotFoundDialog(error);
      } else {
        _showError(error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(issueCategoriesProvider);
    final submitState = ref.watch(submitIssueNotifierProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Report an Issue'),
        centerTitle: true,
        elevation: 0,
      ),
      body: ResponsiveMaxWidth(
        child: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, size: 56, color: cs.error),
                const SizedBox(height: 12),
                Text(
                  'Failed to load categories',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  e.toString().replaceAll('Exception:', '').trim(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(issueCategoriesProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (categories) {
          final activeCategories = categories
              .where((c) => c['isActive'] == true)
              .toList();

          return SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Inline error banner ──────────────────────────────────
                  if (submitState.error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: cs.onErrorContainer,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              submitState.error!,
                              style: TextStyle(
                                color: cs.onErrorContainer,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── No categories warning ────────────────────────────────
                  if (activeCategories.isEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.tertiaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: cs.onTertiaryContainer,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No issue categories are available. Please contact an administrator.',
                              style: TextStyle(
                                color: cs.onTertiaryContainer,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Category ─────────────────────────────────────────────
                  const _SectionLabel(label: 'Category', required: true),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _selectedCategoryId,
                    decoration: _inputDecoration(
                      context,
                      'Select issue category',
                    ),
                    items: activeCategories.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat['id'] as String,
                        child: Text(cat['name'] as String),
                      );
                    }).toList(),
                    onChanged: activeCategories.isEmpty
                        ? null
                        : (v) => setState(() => _selectedCategoryId = v),
                    validator: (v) =>
                        v == null ? 'Please select a category' : null,
                  ),
                  const SizedBox(height: 20),

                  // ── Title ────────────────────────────────────────────────
                  const _SectionLabel(label: 'Issue Title', required: true),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _titleController,
                    decoration: _inputDecoration(
                      context,
                      'e.g. Broken street light on Main St',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Title is required';
                      }
                      if (v.trim().length < 5) {
                        return 'Title must be at least 5 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // ── Description ──────────────────────────────────────────
                  const _SectionLabel(label: 'Description'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: _inputDecoration(
                      context,
                      'Describe the issue in detail — severity, when it started...',
                    ),
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 20),

                  // ── Location ─────────────────────────────────────────────
                  const _SectionLabel(label: 'Location (optional)'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _locationController,
                    decoration: _inputDecoration(
                      context,
                      'e.g. Near the community park, Block C',
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: 20),

                  // ── Photos ───────────────────────────────────────────────
                  const _SectionLabel(label: 'Photos (optional, max 5)'),
                  const SizedBox(height: 8),
                  _ImagePickerWidget(
                    imagePaths: _imagePaths,
                    onAdd: _pickImages,
                    onRemove: (index) =>
                        setState(() => _imagePaths.removeAt(index)),
                  ),
                  const SizedBox(height: 32),

                  // ── Submit ───────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed:
                          (submitState.isLoading || activeCategories.isEmpty)
                          ? null
                          : _submit,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: submitState.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Submit Issue',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
        ),
      ),
    );
  }
}

// ─── Image picker widget ─────────────────────────────────────────────────────

class _ImagePickerWidget extends StatelessWidget {
  const _ImagePickerWidget({
    required this.imagePaths,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> imagePaths;
  final VoidCallback onAdd;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (imagePaths.isEmpty) {
      return GestureDetector(
        onTap: onAdd,
        child: Container(
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.bgSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.goldFaint),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 32,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap to add photos',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 90,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: imagePaths.length + (imagePaths.length < 5 ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // "Add more" button at the end
          if (index == imagePaths.length) {
            return GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.goldFaint),
                ),
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  color: cs.onSurfaceVariant,
                ),
              ),
            );
          }

          final path = imagePaths[index];
          return Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(path),
                  width: 90,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 90,
                    height: 90,
                    color: AppColors.bgSubtle,
                    child: Icon(Icons.broken_image, color: cs.onSurfaceVariant),
                  ),
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: GestureDetector(
                  onTap: () => onRemove(index),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(3),
                    child: const Icon(
                      Icons.close,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

InputDecoration _inputDecoration(BuildContext context, String hint) {
  final cs = Theme.of(context).colorScheme;
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.bgSubtle,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.goldFaint),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.goldFaint),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: cs.primary, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: cs.error, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: cs.error, width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, this.required = false});
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        if (required)
          const Text(' *', style: TextStyle(color: Colors.red, fontSize: 14)),
      ],
    );
  }
}
