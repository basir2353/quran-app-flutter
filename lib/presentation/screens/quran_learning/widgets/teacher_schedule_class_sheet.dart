import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Bottom sheet: pick a roster student and schedule a live class or assessment.
Future<void> showTeacherScheduleClassSheet({
  required BuildContext context,
  required Color primary,
  required Color onCard,
  required Color cardBg,
  required Color border,
  required List<Map<String, dynamic>> myStudents,
  required Future<void> Function() onScheduled,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TeacherScheduleClassSheet(
      primary: primary,
      onCard: onCard,
      cardBg: cardBg,
      border: border,
      myStudents: myStudents,
      onScheduled: onScheduled,
    ),
  );
}

DateTime _defaultStartLocal() {
  final n = DateTime.now();
  var t = DateTime(n.year, n.month, n.day, n.hour, 0);
  if (!t.isAfter(n)) {
    t = t.add(const Duration(hours: 1));
  }
  return t.add(const Duration(hours: 1));
}

class _TeacherScheduleClassSheet extends ConsumerStatefulWidget {
  const _TeacherScheduleClassSheet({
    required this.primary,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.myStudents,
    required this.onScheduled,
  });

  final Color primary;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final List<Map<String, dynamic>> myStudents;
  final Future<void> Function() onScheduled;

  @override
  ConsumerState<_TeacherScheduleClassSheet> createState() =>
      _TeacherScheduleClassSheetState();
}

class _TeacherScheduleClassSheetState
    extends ConsumerState<_TeacherScheduleClassSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _studentId;
  String _kind = 'class';
  late DateTime _startLocal;
  int _durationMin = 45;
  bool _submitting = false;

  static const _durations = [30, 45, 60, 90, 120];

  @override
  void initState() {
    super.initState();
    _startLocal = _defaultStartLocal();
    if (widget.myStudents.length == 1) {
      _studentId = widget.myStudents.first['id']?.toString();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _startLocal,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _startLocal.hour,
        minute: _startLocal.minute,
      ),
    );
    if (t == null || !mounted) return;
    setState(() {
      _startLocal = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  Future<void> _submit() async {
    final sid = _studentId?.trim();
    final title = _titleCtrl.text.trim();
    if (sid == null || sid.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a student.')));
      return;
    }
    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a session title.')));
      return;
    }
    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final ends = _startLocal.add(Duration(minutes: _durationMin));
      await createQuranTeacherSession(
        auth.dio,
        studentUserId: sid,
        title: title,
        kind: _kind,
        startsAtIso: _startLocal.toUtc().toIso8601String(),
        endsAtIso: ends.toUtc().toIso8601String(),
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        bookingStatus: _kind == 'assessment' ? 'confirmed' : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      await widget.onScheduled();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Session scheduled.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not schedule: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dateFmt = DateFormat('EEE, MMM d · h:mm a');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: widget.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: widget.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Schedule New Class',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: widget.onCard,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: widget.onCard.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Student',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: widget.onCard.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.myStudents.isEmpty)
                      Text(
                        'No students on your roster yet. Students appear after they enroll in your course or receive a task.',
                        style: TextStyle(
                          fontSize: 14,
                          color: widget.onCard.withValues(alpha: 0.6),
                          height: 1.4,
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        value: _studentId,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        hint: const Text('Select student'),
                        items: widget.myStudents.map((s) {
                          final id = s['id']?.toString() ?? '';
                          final name = s['name']?.toString() ?? 'Student';
                          return DropdownMenuItem(value: id, child: Text(name));
                        }).toList(),
                        onChanged: (v) => setState(() => _studentId = v),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Session type',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: widget.onCard.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'class',
                          label: Text('Class'),
                          icon: Icon(Icons.videocam_outlined, size: 18),
                        ),
                        ButtonSegment(
                          value: 'assessment',
                          label: Text('Assessment'),
                          icon: Icon(Icons.assignment_outlined, size: 18),
                        ),
                      ],
                      selected: {_kind},
                      onSelectionChanged: (set) =>
                          setState(() => _kind = set.first),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'Title',
                        hintText: 'e.g. Group Recitation: Juz 30',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Start time',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: widget.onCard.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _pickDateTime,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: widget.onCard,
                        side: BorderSide(color: widget.border),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(Icons.event_rounded, color: widget.primary),
                      label: Text(
                        dateFmt.format(_startLocal),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Duration',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: widget.onCard.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: _durationMin,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      items: _durations
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text('$m minutes'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _durationMin = v);
                      },
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: widget.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: widget.primary.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.videocam_rounded,
                            color: widget.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Live streaming will run in-app via ZegoCloud.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: widget.onCard.withValues(alpha: 0.82),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Notes for student (optional)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed:
                            (_submitting ||
                                widget.myStudents.isEmpty ||
                                _studentId == null)
                            ? null
                            : () => unawaited(_submit()),
                        style: FilledButton.styleFrom(
                          backgroundColor: widget.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Schedule session',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
