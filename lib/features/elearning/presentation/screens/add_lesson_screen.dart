import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/extensions.dart';
import '../providers/lms_providers.dart';

class AddLessonScreen extends ConsumerStatefulWidget {
  const AddLessonScreen({
    super.key,
    required this.courseId,
    this.enrollmentId,
    this.defaultOrder = 0,
  });
  final String courseId;
  final String? enrollmentId;
  final int defaultOrder;

  @override
  ConsumerState<AddLessonScreen> createState() => _AddLessonScreenState();
}

class _AddLessonScreenState extends ConsumerState<AddLessonScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  late final TextEditingController _orderController;
  final _durationController = TextEditingController();
  final _contentUrlController = TextEditingController();
  final _thumbnailController = TextEditingController();

  static const _lessonTypes = ['video', 'pdf', 'audio', 'image', 'quiz'];
  String _type = 'video';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _orderController = TextEditingController(text: '${widget.defaultOrder}');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _orderController.dispose();
    _durationController.dispose();
    _contentUrlController.dispose();
    _thumbnailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final service = ref.read(lmsServiceProvider);
      final order =
          int.tryParse(_orderController.text.trim()) ?? widget.defaultOrder;
      await service.createLesson(
        courseId: widget.courseId,
        title: _titleController.text.trim(),
        type: _type,
        order: order,
        duration: _durationController.text.trim().isEmpty
            ? null
            : _durationController.text.trim(),
        contentUrl: _contentUrlController.text.trim().isEmpty
            ? null
            : _contentUrlController.text.trim(),
        thumbnail: _thumbnailController.text.trim().isEmpty
            ? null
            : _thumbnailController.text.trim(),
      );
      if (!mounted) return;
      ref.invalidate(courseDetailProvider(widget.courseId));
      if (widget.enrollmentId != null) {
        ref.invalidate(enrollmentDetailProvider(widget.enrollmentId!));
      }
      ref.invalidate(myEnrollmentsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lesson added successfully.'),
          backgroundColor: Color(0xFF27AE60),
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
          'Add Lesson',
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
                hintText: 'e.g. Introduction to Fiqh',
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
            const SizedBox(height: 20),
            Text(
              'Lesson type',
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
              children: _lessonTypes.map((type) {
                final selected = _type == type;
                return ChoiceChip(
                  label: Text(type[0].toUpperCase() + type.substring(1)),
                  selected: selected,
                  onSelected: (_) => setState(() => _type = type),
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
              controller: _orderController,
              decoration: InputDecoration(
                labelText: 'Order',
                hintText: '0',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _durationController,
              decoration: InputDecoration(
                labelText: 'Duration (optional)',
                hintText: 'e.g. 20m, 1h',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _contentUrlController,
              decoration: InputDecoration(
                labelText: 'Content URL (optional)',
                hintText: 'Link to video, PDF, or audio',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _thumbnailController,
              decoration: InputDecoration(
                labelText: 'Thumbnail URL (optional)',
                hintText: 'Image URL',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: context.surfaceColor,
              ),
              keyboardType: TextInputType.url,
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
                  : const Icon(Icons.add_rounded),
              label: Text(_loading ? 'Adding...' : 'Add Lesson'),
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
