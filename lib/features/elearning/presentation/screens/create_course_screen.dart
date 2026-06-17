import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import '../providers/lms_providers.dart';
import 'package:quran_app/features/elearning/lms_subject_categories.dart';

class CreateCourseScreen extends ConsumerStatefulWidget {
  const CreateCourseScreen({super.key});

  @override
  ConsumerState<CreateCourseScreen> createState() => _CreateCourseScreenState();
}

class _CreateCourseScreenState extends ConsumerState<CreateCourseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _instructorNameController = TextEditingController();
  final _instructorEmailController = TextEditingController();

  static const _courseTypes = ['video', 'pdf', 'audio', 'quiz'];
  String _courseType = 'video';
  String _subjectCategory = kLmsSubjectCategorySlugs.first;
  bool _hasCertificate = false;
  String _status = 'draft';
  bool _loading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _instructorNameController.dispose();
    _instructorEmailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final service = ref.read(lmsServiceProvider);
      await service.createCourse(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        courseType: _courseType,
        instructorName: _instructorNameController.text.trim(),
        instructorEmail: _instructorEmailController.text.trim().isEmpty
            ? null
            : _instructorEmailController.text.trim(),
        hasCertificate: _hasCertificate,
        status: _status,
        category: _subjectCategory,
      );
      if (!mounted) return;
      ref.read(catalogListNotifierProvider.notifier).refresh();
      // If created as published, immediately refresh the public catalog
      // so the Courses tab shows it without a manual pull-to-refresh.
      if (_status == 'published') {
        ref.invalidate(courseCatalogProvider);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _status == 'published'
                ? 'Course published — now live on the app!'
                : 'Course saved as draft.',
          ),
          backgroundColor: const Color(0xFF27AE60),
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceAll('Exception:', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Create Course',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title *',
                hintText: 'e.g. Islamic Studies – Fiqh Basics',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Title is required';
                return null;
              },
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                hintText: 'Brief course description',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 20),
            Text(
              'Subject category *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _subjectCategory,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              items: kLmsSubjectCategorySlugs
                  .map(
                    (slug) => DropdownMenuItem(
                      value: slug,
                      child: Text(kLmsSubjectCategoryLabels[slug] ?? slug),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _subjectCategory = v);
              },
            ),
            const SizedBox(height: 20),
            Text(
              'Course type',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _courseTypes.map((type) {
                final selected = _courseType == type;
                return ChoiceChip(
                  label: Text(type[0].toUpperCase() + type.substring(1)),
                  selected: selected,
                  onSelected: (_) => setState(() => _courseType = type),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _instructorNameController,
              decoration: InputDecoration(
                labelText: 'Instructor name',
                hintText: 'e.g. Ustadh Omar',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _instructorEmailController,
              decoration: InputDecoration(
                labelText: 'Instructor email',
                hintText: 'instructor@example.com',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              value: _hasCertificate,
              onChanged: (v) => setState(() => _hasCertificate = v),
              title: Text(
                'Certificate on completion',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              subtitle: Text(
                'Issue a certificate when the learner completes the course',
                style: TextStyle(fontSize: 12, color: context.textSecondary),
              ),
              activeColor: AppColors.primary,
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 16),
            Text(
              'Status',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'draft',
                  label: Text('Draft'),
                  icon: Icon(Icons.edit_outlined),
                ),
                ButtonSegment(
                  value: 'published',
                  label: Text('Published'),
                  icon: Icon(Icons.publish_rounded),
                ),
              ],
              selected: {_status},
              onSelectionChanged: (Set<String> selected) {
                setState(() => _status = selected.first);
              },
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppColors.primary;
                  }
                  return AppColors.primary.withValues(alpha: 0.1);
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return AppColors.primary;
                }),
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _loading ? null : _submit,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_loading ? 'Creating...' : 'Create Course'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
