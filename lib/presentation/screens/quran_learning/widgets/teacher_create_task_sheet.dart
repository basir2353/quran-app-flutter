import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';

/// Opens a bottom sheet matching the Task Management “Create New Task” layout.
Future<void> showTeacherCreateTaskSheet({
  required BuildContext context,
  required Color primary,
  required Color onCard,
  required Color cardBg,
  required Color border,
  required List<Map<String, dynamic>> teacherCourses,
  required List<String> teacherCourseIds,
  required Future<void> Function() onCreated,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TeacherCreateTaskSheet(
      primary: primary,
      onCard: onCard,
      cardBg: cardBg,
      border: border,
      teacherCourses: teacherCourses,
      teacherCourseIds: teacherCourseIds,
      onCreated: onCreated,
    ),
  );
}

class _QlTaskTypeOption {
  const _QlTaskTypeOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

/// Source of the surah dropdown filter.
enum _SurahFilterSource {
  /// Surahs not yet fully reviewed for the selected student(s) (server).
  remaining,

  /// Filtered by the course's configured surah range (surahStart … surahEnd).
  course,

  /// Filtered by the intersection of selected students' task-history surahs.
  history,

  /// No filter — show all 114 surahs.
  none,
}

/// How the teacher assigns recipients when the class list has loaded.
enum _StudentAssignMode {
  /// Send only to checked students (explicit `studentIds` in API).
  pickStudents,

  /// Send to all registered Quran Learning students (omit `studentIds`).
  allEnrolled,
}

const _kTaskTypes = <_QlTaskTypeOption>[
  _QlTaskTypeOption(
    id: 'memorize',
    title: 'Memorize Surah',
    subtitle: 'Memorize specific ayahs',
    icon: Icons.menu_book_rounded,
  ),
  _QlTaskTypeOption(
    id: 'recitation',
    title: 'Practice Recitation',
    subtitle: 'Practice reading passages',
    icon: Icons.mic_rounded,
  ),
  _QlTaskTypeOption(
    id: 'review_lesson',
    title: 'Review Lesson',
    subtitle: 'Review a completed lesson',
    icon: Icons.assignment_turned_in_outlined,
  ),
  _QlTaskTypeOption(
    id: 'custom',
    title: 'Custom Task',
    subtitle: 'Free-form task',
    icon: Icons.edit_note_rounded,
  ),
];

class _TeacherCreateTaskSheet extends ConsumerStatefulWidget {
  const _TeacherCreateTaskSheet({
    required this.primary,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.teacherCourses,
    required this.teacherCourseIds,
    required this.onCreated,
  });

  final Color primary;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final List<Map<String, dynamic>> teacherCourses;
  final List<String> teacherCourseIds;
  final Future<void> Function() onCreated;

  @override
  ConsumerState<_TeacherCreateTaskSheet> createState() =>
      _TeacherCreateTaskSheetState();
}

class _TeacherCreateTaskSheetState
    extends ConsumerState<_TeacherCreateTaskSheet> {
  late String _courseId;
  String _taskTypeId = 'memorize';
  final Set<String> _selectedStudentIds = {};
  _StudentAssignMode _assignMode = _StudentAssignMode.pickStudents;
  final TextEditingController _customTitleCtrl = TextEditingController();
  final TextEditingController _descriptionCtrl = TextEditingController();
  final TextEditingController _startAyahCtrl = TextEditingController();
  final TextEditingController _endAyahCtrl = TextEditingController();
  List<Map<String, dynamic>> _students = [];

  /// Unique surah numbers from all tasks ever created for the current course.
  List<int> _courseSurahNumbers = [];

  /// Course curriculum from the server (range or tasks+lessons), when provided.
  List<int> _curriculumSurahNumbers = [];
  bool _loadingStudents = false;
  Surah? _selectedSurah;
  bool _submitting = false;
  DateTime? _dueDate;

  /// `normal` | `high`
  String _priority = 'normal';

  @override
  void initState() {
    super.initState();
    _courseId = widget.teacherCourseIds.isNotEmpty
        ? widget.teacherCourseIds.first
        : '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_courseId.isNotEmpty) unawaited(_loadStudents());
    });
  }

  @override
  void dispose() {
    _customTitleCtrl.dispose();
    _descriptionCtrl.dispose();
    _startAyahCtrl.dispose();
    _endAyahCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final initial = _dueDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _loadStudents() async {
    if (_courseId.isEmpty) return;
    setState(() => _loadingStudents = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final result = await fetchQuranTeacherCourseStudents(auth.dio, _courseId);
      if (!mounted) return;
      setState(() {
        _students = result.students;
        _courseSurahNumbers = result.courseSurahNumbers;
        _curriculumSurahNumbers = result.curriculumSurahNumbers;
        _loadingStudents = false;
        _selectedStudentIds.clear();
        _assignMode = result.students.isEmpty
            ? _StudentAssignMode.allEnrolled
            : _StudentAssignMode.pickStudents;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _students = [];
        _courseSurahNumbers = [];
        _curriculumSurahNumbers = [];
        _loadingStudents = false;
        _assignMode = _StudentAssignMode.allEnrolled;
      });
      final msg = e.response?.data;
      final text = msg is Map ? msg['error']?.toString() : null;
      if (mounted && text != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _students = [];
        _courseSurahNumbers = [];
        _curriculumSurahNumbers = [];
        _loadingStudents = false;
        _assignMode = _StudentAssignMode.allEnrolled;
      });
    }
  }

  String _courseTitle(String id) {
    for (final m in widget.teacherCourses) {
      if (m['id']?.toString() == id) {
        final t = m['title']?.toString().trim();
        if (t != null && t.isNotEmpty) return t;
      }
    }
    return id;
  }

  /// Returns `(surahStart, surahEnd)` from the selected course's backend data,
  /// or null if the course has no explicit surah range configured.
  ({int start, int end})? _courseSurahRange() {
    for (final m in widget.teacherCourses) {
      if (m['id']?.toString() == _courseId) {
        final s = m['surahStart'];
        final e = m['surahEnd'];
        final start = s is int ? s : int.tryParse(s?.toString() ?? '');
        final end = e is int ? e : int.tryParse(e?.toString() ?? '');
        if (start != null &&
            end != null &&
            start >= 1 &&
            end <= 114 &&
            end >= start) {
          return (start: start, end: end);
        }
        break;
      }
    }
    return null;
  }

  Future<void> _openStudentPickerSheet() async {
    if (_students.isEmpty ||
        _assignMode != _StudentAssignMode.pickStudents ||
        !mounted) {
      return;
    }
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.paddingOf(ctx).bottom;
        final h = (MediaQuery.sizeOf(ctx).height * 0.62).clamp(340.0, 540.0);
        return Padding(
          padding: EdgeInsets.only(left: 12, right: 12, bottom: 12 + bottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(18),
              color: widget.cardBg,
              child: SizedBox(
                height: h,
                child: _StudentPickerBottomSheet(
                  students: _students,
                  initialSelection: Set<String>.from(_selectedStudentIds),
                  primary: widget.primary,
                  border: widget.border,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                ),
              ),
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedStudentIds
          ..clear()
          ..addAll(picked);
        // Clear the surah if it's no longer relevant to the new selection.
        if (_selectedSurah != null) {
          final enrolled = _enrolledSurahNumbers;
          if (enrolled.isNotEmpty && !enrolled.contains(_selectedSurah!.id)) {
            _selectedSurah = null;
          }
        }
      });
      _applyAyahHintsForSelectedSurah();
    }
  }

  Future<void> _openSurahPickerSheet(List<Surah> visible) async {
    if (!mounted) return;
    final picked = await showModalBottomSheet<Surah>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.paddingOf(ctx).bottom;
        final h = (MediaQuery.sizeOf(ctx).height * 0.75).clamp(400.0, 640.0);
        return Padding(
          padding: EdgeInsets.only(left: 12, right: 12, bottom: 12 + bottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(18),
              color: widget.cardBg,
              child: SizedBox(
                height: h,
                child: _SurahPickerBottomSheet(
                  surahs: visible,
                  selected: _selectedSurah,
                  primary: widget.primary,
                  border: widget.border,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                ),
              ),
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedSurah = picked);
      _applyAyahHintsForSelectedSurah();
    }
  }

  bool get _showSurahPicker =>
      _taskTypeId == 'memorize' || _taskTypeId == 'recitation';

  /// Suggested next ayah from server [surahAyahHints] for the selected surah / students.
  void _applyAyahHintsForSelectedSurah() {
    if (!_showSurahPicker || _selectedSurah == null) return;
    final sn = _selectedSurah!.id;
    final targetIds = _assignMode == _StudentAssignMode.allEnrolled
        ? _students
              .map((s) => s['id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet()
        : _selectedStudentIds;
    if (targetIds.isEmpty) return;
    int? maxHint;
    for (final s in _students) {
      final id = s['id']?.toString() ?? '';
      if (!targetIds.contains(id)) continue;
      final hints = s['surahAyahHints'];
      if (hints is! Map) continue;
      final v = hints['$sn'] ?? hints[sn];
      final n = v is int ? v : int.tryParse(v.toString());
      if (n != null && n >= 1) {
        if (maxHint == null || n > maxHint) maxHint = n;
      }
    }
    if (maxHint == null) return;
    final total = _selectedSurah!.ayahCount;
    if (maxHint > total) return;
    if (!mounted) return;
    setState(() {
      _startAyahCtrl.text = '$maxHint';
    });
  }

  /// Returns the filtered surah list for the current selection, together with
  /// the source of the filter so the UI can show an appropriate hint.
  ///
  /// Priority:
  ///   1. Intersection of [remainingSurahNumbers] from the API (not yet fully reviewed).
  ///   2. Course-level surah range (surahStart … surahEnd from customField).
  ///   3. Course-level surah numbers (tasks + Quran-type LMS lessons on this course).
  ///   4. Intersection of selected students' legacy task-history surah numbers.
  ///   5. Empty list → caller shows all 114 surahs.
  ({List<int> numbers, _SurahFilterSource source}) get _surahFilter {
    final targetIds = _assignMode == _StudentAssignMode.allEnrolled
        ? _students.map((s) => s['id']?.toString() ?? '').toSet()
        : _selectedStudentIds;

    if (targetIds.isNotEmpty) {
      final lists = <List<int>>[];
      var missingRemainingKey = false;
      for (final s in _students) {
        final id = s['id']?.toString() ?? '';
        if (!targetIds.contains(id)) continue;
        if (!s.containsKey('remainingSurahNumbers')) {
          missingRemainingKey = true;
          break;
        }
        final raw = s['remainingSurahNumbers'];
        final nums = raw is List
            ? raw
                  .map((n) => n is int ? n : int.tryParse(n.toString()) ?? 0)
                  .where((n) => n >= 1 && n <= 114)
                  .toList()
            : <int>[];
        lists.add(nums);
      }
      if (!missingRemainingKey && lists.isNotEmpty) {
        final sets = lists.map((l) => l.toSet()).toList();
        final common = sets.length == 1
            ? sets.first
            : sets
                  .skip(1)
                  .fold<Set<int>>(sets.first, (a, b) => a.intersection(b));
        final result = common.toList()..sort();
        return (numbers: result, source: _SurahFilterSource.remaining);
      }
    }

    // Admin-configured surah range (local copy from teacherCourses).
    final range = _courseSurahRange();
    if (range != null) {
      return (
        numbers: List<int>.generate(
          range.end - range.start + 1,
          (i) => range.start + i,
        ),
        source: _SurahFilterSource.course,
      );
    }

    if (_curriculumSurahNumbers.isNotEmpty) {
      return (
        numbers: List<int>.from(_curriculumSurahNumbers),
        source: _SurahFilterSource.course,
      );
    }

    if (_courseSurahNumbers.isNotEmpty) {
      return (numbers: _courseSurahNumbers, source: _SurahFilterSource.course);
    }

    if (targetIds.isEmpty) {
      return (numbers: [], source: _SurahFilterSource.none);
    }

    final lists = <List<int>>[];
    var anyEmpty = false;
    for (final s in _students) {
      final id = s['id']?.toString() ?? '';
      if (!targetIds.contains(id)) continue;
      final raw = s['surahNumbers'];
      final nums = raw is List
          ? raw
                .map((n) => n is int ? n : int.tryParse(n.toString()) ?? 0)
                .where((n) => n >= 1 && n <= 114)
                .toList()
          : <int>[];
      if (nums.isEmpty) {
        anyEmpty = true;
        break;
      }
      lists.add(nums);
    }
    if (anyEmpty || lists.isEmpty) {
      return (numbers: [], source: _SurahFilterSource.none);
    }

    final sets = lists.map((l) => l.toSet()).toList();
    final common = sets.length == 1
        ? sets.first
        : sets.skip(1).fold<Set<int>>(sets.first, (a, b) => a.intersection(b));
    final result = common.toList()..sort();
    return (numbers: result, source: _SurahFilterSource.history);
  }

  // Convenience — kept for the student-picker clear-check.
  List<int> get _enrolledSurahNumbers => _surahFilter.numbers;

  Future<void> _submit() async {
    if (_courseId.isEmpty) return;
    final pickOnly =
        _students.isNotEmpty && _assignMode == _StudentAssignMode.pickStudents;
    if (pickOnly && _selectedStudentIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select at least one student, or switch to "All in course".',
          ),
        ),
      );
      return;
    }
    if (_taskTypeId == 'custom' && _customTitleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a title for the custom task.')),
      );
      return;
    }
    if (_showSurahPicker && _selectedSurah == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Choose a surah.')));
      return;
    }

    final st = _startAyahCtrl.text.trim();
    final en = _endAyahCtrl.text.trim();
    int? startAyah;
    int? endAyah;
    if (st.isEmpty && en.isEmpty) {
      startAyah = null;
      endAyah = null;
    } else if (st.isEmpty || en.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter both start ayah and end ayah, or leave both empty.',
          ),
        ),
      );
      return;
    } else {
      startAyah = int.tryParse(st);
      endAyah = int.tryParse(en);
      if (startAyah == null ||
          endAyah == null ||
          startAyah < 1 ||
          endAyah < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ayah numbers must be positive integers.'),
          ),
        );
        return;
      }
      if (endAyah < startAyah) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'End ayah must be greater than or equal to start ayah.',
            ),
          ),
        );
        return;
      }
    }

    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final title = _taskTypeId == 'custom' ? _customTitleCtrl.text.trim() : '';
      final List<String>? studentIdsArg = () {
        if (_students.isEmpty) return null;
        if (_assignMode == _StudentAssignMode.allEnrolled) return null;
        return _selectedStudentIds.toList();
      }();
      String? dueIso;
      if (_dueDate != null) {
        final d = _dueDate!;
        dueIso = DateTime(d.year, d.month, d.day, 12, 0, 0).toIso8601String();
      }
      final warning = await createQuranTeacherTask(
        auth.dio,
        lmsCourseId: _courseId,
        title: title,
        description: _descriptionCtrl.text.trim(),
        dueAtIso: dueIso,
        taskType: _taskTypeId,
        surahNumber: _selectedSurah?.id,
        startAyah: startAyah,
        endAyah: endAyah,
        priority: _priority,
        studentIds: studentIdsArg,
      );
      await widget.onCreated();
      if (!mounted) return;
      nav.pop();
      final msg = (warning != null && warning.isNotEmpty)
          ? 'Task created.\n$warning'
          : 'Task created';
      messenger.showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: Duration(
            seconds: (warning != null && warning.isNotEmpty) ? 8 : 3,
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      messenger.showSnackBar(
        SnackBar(content: Text(msg ?? e.message ?? 'Could not create task')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _studentSelectionSummary() {
    if (_selectedStudentIds.isEmpty) return 'Select students…';
    if (_selectedStudentIds.length == 1) {
      final id = _selectedStudentIds.first;
      for (final s in _students) {
        if ((s['id']?.toString() ?? '') == id) {
          final n = s['name']?.toString().trim();
          if (n != null && n.isNotEmpty) return n;
        }
      }
      return '1 student selected';
    }
    return '${_selectedStudentIds.length} students selected';
  }

  Widget _buildStudentDropdownField() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => unawaited(_openStudentPickerSheet()),
        child: InputDecorator(
          decoration: InputDecoration(
            filled: true,
            fillColor: widget.cardBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: widget.border),
            ),
            suffixIcon: Icon(
              Icons.arrow_drop_down_rounded,
              size: 28,
              color: widget.onCard.withValues(alpha: 0.65),
            ),
          ),
          child: Text(
            _studentSelectionSummary(),
            style: TextStyle(
              fontSize: 16,
              color: _selectedStudentIds.isEmpty
                  ? widget.onCard.withValues(alpha: 0.45)
                  : widget.onCard,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _buildStudentRecipientSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('Students'),
        Text(
          'The roster matches the course selected above. Tap the field to open the list, '
          'search, and choose students.',
          style: TextStyle(
            fontSize: 12,
            height: 1.35,
            color: widget.onCard.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 10),
        _sectionLabel('Who receives this task?'),
        if (_students.isNotEmpty && !_loadingStudents) ...[
          const SizedBox(height: 6),
          Text(
            'Choose specific students, or send the task to everyone enrolled in this course.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: widget.onCard.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Choose students'),
                  selected: _assignMode == _StudentAssignMode.pickStudents,
                  onSelected: (sel) {
                    if (sel) {
                      setState(
                        () => _assignMode = _StudentAssignMode.pickStudents,
                      );
                    }
                  },
                  selectedColor: widget.primary.withValues(
                    alpha: isDark ? 0.35 : 0.22,
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: _assignMode == _StudentAssignMode.pickStudents
                        ? widget.primary
                        : widget.onCard,
                  ),
                  side: BorderSide(
                    color: _assignMode == _StudentAssignMode.pickStudents
                        ? widget.primary
                        : widget.border,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  label: const Text('All in course'),
                  selected: _assignMode == _StudentAssignMode.allEnrolled,
                  onSelected: (sel) {
                    if (sel) {
                      setState(
                        () => _assignMode = _StudentAssignMode.allEnrolled,
                      );
                    }
                  },
                  selectedColor: widget.primary.withValues(
                    alpha: isDark ? 0.35 : 0.22,
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: _assignMode == _StudentAssignMode.allEnrolled
                        ? widget.primary
                        : widget.onCard,
                  ),
                  side: BorderSide(
                    color: _assignMode == _StudentAssignMode.allEnrolled
                        ? widget.primary
                        : widget.border,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_assignMode == _StudentAssignMode.allEnrolled &&
            _students.isNotEmpty &&
            !_loadingStudents)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                'This task will go to all ${_students.length} student(s) enrolled in this course.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: widget.onCard.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
        if (_students.isEmpty && !_loadingStudents)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'No students are enrolled in this course yet. Enroll learners in the admin portal, '
              'or pick another course above.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: widget.onCard.withValues(alpha: 0.65),
              ),
            ),
          ),
        if (_loadingStudents)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_loadingStudents &&
            _students.isNotEmpty &&
            _assignMode == _StudentAssignMode.pickStudents)
          _buildStudentDropdownField(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final surahsAsync = ref.watch(surahsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.98,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: widget.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: widget.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                blurRadius: 24,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    const SizedBox(width: 40),
                    Expanded(
                      child: Text(
                        'Create New Task',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: widget.onCard,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: widget.onCard),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
                  children: [
                    _sectionLabel('Course'),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>(_courseId),
                      initialValue: _courseId.isEmpty ? null : _courseId,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: widget.cardBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: widget.border),
                        ),
                      ),
                      items: widget.teacherCourseIds
                          .map(
                            (id) => DropdownMenuItem(
                              value: id,
                              child: Text(
                                _courseTitle(id),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _courseId = v;
                          // Reset surah and students when the course changes.
                          _selectedSurah = null;
                          _selectedStudentIds.clear();
                        });
                        unawaited(_loadStudents());
                      },
                    ),
                    const SizedBox(height: 20),
                    _buildStudentRecipientSection(isDark),
                    const SizedBox(height: 20),
                    _sectionLabel('Task type'),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 1.15,
                          ),
                      itemCount: _kTaskTypes.length,
                      itemBuilder: (context, i) {
                        final opt = _kTaskTypes[i];
                        final sel = _taskTypeId == opt.id;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _taskTypeId = opt.id;
                                if (!_showSurahPicker) {
                                  _selectedSurah = null;
                                  _startAyahCtrl.clear();
                                  _endAyahCtrl.clear();
                                }
                              });
                              if (_showSurahPicker) {
                                _applyAyahHintsForSelectedSurah();
                              }
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: sel ? widget.primary : widget.border,
                                  width: sel ? 2 : 1,
                                ),
                                color: sel
                                    ? widget.primary.withValues(
                                        alpha: isDark ? 0.2 : 0.12,
                                      )
                                    : widget.cardBg,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    opt.icon,
                                    color: sel
                                        ? widget.primary
                                        : widget.onCard.withValues(alpha: 0.75),
                                    size: 28,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    opt.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: widget.onCard,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    opt.subtitle,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.25,
                                      color: widget.onCard.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    if (_taskTypeId == 'custom') ...[
                      const SizedBox(height: 16),
                      _sectionLabel('Task title'),
                      TextField(
                        controller: _customTitleCtrl,
                        decoration: InputDecoration(
                          hintText: 'e.g. Record Surah Al-Fatiha',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                    if (_showSurahPicker) ...[
                      const SizedBox(height: 16),
                      _sectionLabel('Select Surah'),
                      surahsAsync.when(
                        data: (surahs) {
                          final filter = _surahFilter;
                          final visible = filter.numbers.isEmpty
                              ? surahs
                              : surahs
                                    .where((s) => filter.numbers.contains(s.id))
                                    .toList();
                          // Clear selection if current surah is no longer in list.
                          if (_selectedSurah != null &&
                              !visible.any((s) => s.id == _selectedSurah!.id)) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted)
                                setState(() => _selectedSurah = null);
                            });
                          }
                          final hintText = switch (filter.source) {
                            _SurahFilterSource.remaining =>
                              visible.isEmpty
                                  ? 'All surahs in this course curriculum are fully reviewed for the selected learner(s), or add a range in the portal.'
                                  : 'Showing ${visible.length} surah${visible.length == 1 ? '' : 's'} not yet fully reviewed (remaining).',
                            _SurahFilterSource.course =>
                              'Showing ${visible.length} surah${visible.length == 1 ? '' : 's'} for this course.',
                            _SurahFilterSource.history =>
                              'Showing ${visible.length} surah${visible.length == 1 ? '' : 's'} from student task history.',
                            _SurahFilterSource.none => null,
                          };
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (hintText != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.filter_list_rounded,
                                        size: 16,
                                        color: widget.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          hintText,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: widget.onCard.withValues(
                                              alpha: 0.62,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              // Searchable surah picker field.
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () =>
                                      unawaited(_openSurahPickerSheet(visible)),
                                  child: InputDecorator(
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: widget.cardBg,
                                      hintText: 'Choose a surah…',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: widget.border,
                                        ),
                                      ),
                                      suffixIcon: _selectedSurah != null
                                          ? IconButton(
                                              tooltip: 'Clear',
                                              icon: Icon(
                                                Icons.close_rounded,
                                                size: 20,
                                                color: widget.onCard.withValues(
                                                  alpha: 0.55,
                                                ),
                                              ),
                                              onPressed: () => setState(() {
                                                _selectedSurah = null;
                                                _startAyahCtrl.clear();
                                                _endAyahCtrl.clear();
                                              }),
                                            )
                                          : Icon(
                                              Icons.arrow_drop_down_rounded,
                                              size: 28,
                                              color: widget.onCard.withValues(
                                                alpha: 0.65,
                                              ),
                                            ),
                                    ),
                                    child: Text(
                                      _selectedSurah != null
                                          ? '${_selectedSurah!.id}. ${_selectedSurah!.nameEnglish}'
                                          : 'Choose a surah…',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: _selectedSurah == null
                                            ? widget.onCard.withValues(
                                                alpha: 0.45,
                                              )
                                            : widget.onCard,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (_, _) => Text(
                          'Could not load surah list',
                          style: TextStyle(
                            color: AppColors.error,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _sectionLabel('Ayah range (optional)'),
                    if (_showSurahPicker &&
                        _selectedSurah != null &&
                        _surahFilter.source == _SurahFilterSource.remaining)
                      Builder(
                        builder: (context) {
                          final sn = _selectedSurah!.id;
                          final targetIds =
                              _assignMode == _StudentAssignMode.allEnrolled
                              ? _students
                                    .map((s) => s['id']?.toString() ?? '')
                                    .where((id) => id.isNotEmpty)
                                    .toSet()
                              : _selectedStudentIds;
                          int? maxHint;
                          for (final s in _students) {
                            final id = s['id']?.toString() ?? '';
                            if (!targetIds.contains(id)) continue;
                            final hints = s['surahAyahHints'];
                            if (hints is! Map) continue;
                            final v = hints['$sn'] ?? hints[sn];
                            final n = v is int ? v : int.tryParse(v.toString());
                            if (n != null && n >= 1) {
                              if (maxHint == null || n > maxHint) maxHint = n;
                            }
                          }
                          if (maxHint == null) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Suggested start: ayah $maxHint (based on reviewed progress).',
                              style: TextStyle(
                                fontSize: 12,
                                color: widget.onCard.withValues(alpha: 0.62),
                              ),
                            ),
                          );
                        },
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _startAyahCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Start Ayah',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _endAyahCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'End Ayah',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _sectionLabel('Due date'),
                    InkWell(
                      onTap: _pickDueDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_dueDate != null)
                                IconButton(
                                  tooltip: 'Clear date',
                                  onPressed: () =>
                                      setState(() => _dueDate = null),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: widget.onCard.withValues(alpha: 0.6),
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Pick date',
                                onPressed: _pickDueDate,
                                icon: Icon(
                                  Icons.calendar_today_outlined,
                                  color: widget.onCard.withValues(alpha: 0.65),
                                ),
                              ),
                            ],
                          ),
                        ),
                        child: Text(
                          _dueDate == null
                              ? 'dd/mm/yyyy'
                              : DateFormat('dd/MM/yyyy').format(_dueDate!),
                          style: TextStyle(
                            color: _dueDate == null
                                ? widget.onCard.withValues(alpha: 0.45)
                                : widget.onCard,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _sectionLabel('Priority'),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () =>
                                setState(() => _priority = 'normal'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _priority == 'normal'
                                  ? widget.primary
                                  : (isDark
                                        ? AppColors.textPrimary
                                        : const Color(0xFFE5E5E5)),
                              foregroundColor: _priority == 'normal'
                                  ? Colors.white
                                  : widget.onCard,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Normal',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => setState(() => _priority = 'high'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _priority == 'high'
                                  ? widget.primary
                                  : (isDark
                                        ? AppColors.textPrimary
                                        : const Color(0xFFE5E5E5)),
                              foregroundColor: _priority == 'high'
                                  ? Colors.white
                                  : widget.onCard,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.flag_outlined,
                                  size: 18,
                                  color: _priority == 'high'
                                      ? Colors.white
                                      : widget.onCard,
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'High',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _sectionLabel('Additional notes (optional)'),
                    TextField(
                      controller: _descriptionCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText:
                            'Any additional instructions or notes for students…',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: widget.primary,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Create task',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: widget.onCard.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

// ─── Searchable surah picker ─────────────────────────────────────────────────

class _SurahPickerBottomSheet extends StatefulWidget {
  const _SurahPickerBottomSheet({
    required this.surahs,
    required this.selected,
    required this.primary,
    required this.border,
    required this.onCard,
    required this.cardBg,
  });

  final List<Surah> surahs;
  final Surah? selected;
  final Color primary;
  final Color border;
  final Color onCard;
  final Color cardBg;

  @override
  State<_SurahPickerBottomSheet> createState() =>
      _SurahPickerBottomSheetState();
}

class _SurahPickerBottomSheetState extends State<_SurahPickerBottomSheet> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Surah> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return widget.surahs;
    return widget.surahs.where((s) {
      return s.nameEnglish.toLowerCase().contains(q) || s.id.toString() == q;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: widget.onCard),
              ),
              Expanded(
                child: Text(
                  'Select Surah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: widget.onCard,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: widget.onCard),
            decoration: InputDecoration(
              hintText: 'Search by name or number…',
              prefixIcon: Icon(
                Icons.search_rounded,
                color: widget.onCard.withValues(alpha: 0.55),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: widget.border),
              ),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No surahs match your search.',
                    style: TextStyle(
                      fontSize: 14,
                      color: widget.onCard.withValues(alpha: 0.65),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  itemCount: filtered.length,
                  separatorBuilder: (_, i) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final s = filtered[index];
                    final isSelected = widget.selected?.id == s.id;
                    return Material(
                      color: isSelected
                          ? widget.primary.withValues(alpha: 0.12)
                          : widget.cardBg,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: () => Navigator.pop(context, s),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? widget.primary
                                  : widget.border,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? widget.primary
                                      : widget.primary.withValues(alpha: 0.12),
                                ),
                                child: Text(
                                  '${s.id}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? Colors.white
                                        : widget.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s.nameEnglish,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 15,
                                    color: widget.onCard,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: widget.primary,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ─── Searchable student picker ───────────────────────────────────────────────

class _StudentPickerBottomSheet extends StatefulWidget {
  const _StudentPickerBottomSheet({
    required this.students,
    required this.initialSelection,
    required this.primary,
    required this.border,
    required this.onCard,
    required this.cardBg,
  });

  final List<Map<String, dynamic>> students;
  final Set<String> initialSelection;
  final Color primary;
  final Color border;
  final Color onCard;
  final Color cardBg;

  @override
  State<_StudentPickerBottomSheet> createState() =>
      _StudentPickerBottomSheetState();
}

class _StudentPickerBottomSheetState extends State<_StudentPickerBottomSheet> {
  late final TextEditingController _searchCtrl;
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
    _selected = Set<String>.from(widget.initialSelection);
    _searchCtrl.addListener(_onSearch);
  }

  void _onSearch() => setState(() {});

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearch);
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return widget.students;
    return widget.students.where((s) {
      final name = (s['name']?.toString() ?? '').toLowerCase();
      final email = (s['email']?.toString() ?? '').toLowerCase();
      final level = (s['level']?.toString() ?? '').toLowerCase();
      return name.contains(q) || email.contains(q) || level.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final visibleIds = filtered
        .map((s) => s['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
    final allVisibleSelected =
        visibleIds.isNotEmpty && visibleIds.every(_selected.contains);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: widget.onCard),
              ),
              Expanded(
                child: Text(
                  'Students',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: widget.onCard,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: widget.onCard),
            decoration: InputDecoration(
              hintText: 'Search by name or email…',
              prefixIcon: Icon(
                Icons.search_rounded,
                color: widget.onCard.withValues(alpha: 0.55),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: widget.border),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Text(
                '${_selected.length} selected',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: widget.onCard.withValues(alpha: 0.85),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: visibleIds.isEmpty
                    ? null
                    : () {
                        setState(() {
                          if (allVisibleSelected) {
                            for (final id in visibleIds) {
                              _selected.remove(id);
                            }
                          } else {
                            _selected.addAll(visibleIds);
                          }
                        });
                      },
                child: Text(
                  allVisibleSelected ? 'Clear' : 'Select all',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: widget.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    widget.students.isEmpty
                        ? 'No students in this course.'
                        : 'No students match your search.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: widget.onCard.withValues(alpha: 0.65),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final s = filtered[index];
                    final id = s['id']?.toString() ?? '';
                    final name = s['name']?.toString() ?? 'Student';
                    final level = s['level']?.toString() ?? '';
                    final email = s['email']?.toString() ?? '';
                    final checked = _selected.contains(id);
                    return Material(
                      color: widget.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            if (checked) {
                              _selected.remove(id);
                            } else {
                              _selected.add(id);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: widget.border),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: checked,
                                onChanged: (v) {
                                  setState(() {
                                    if (v == true) {
                                      _selected.add(id);
                                    } else {
                                      _selected.remove(id);
                                    }
                                  });
                                },
                              ),
                              CircleAvatar(
                                backgroundColor: widget.primary.withValues(
                                  alpha: 0.2,
                                ),
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                  style: TextStyle(
                                    color: widget.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: widget.onCard,
                                      ),
                                    ),
                                    if (level.isNotEmpty)
                                      Text(
                                        level,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: widget.onCard.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                    if (email.isNotEmpty)
                                      Text(
                                        email,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: widget.onCard.withValues(
                                            alpha: 0.5,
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
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton(
            onPressed: () =>
                Navigator.pop(context, Set<String>.from(_selected)),
            style: FilledButton.styleFrom(
              backgroundColor: widget.primary,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Done',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}
