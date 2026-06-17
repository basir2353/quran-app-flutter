import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Matches backend defaults when signup-settings are missing (see `quranLearningSignupSettings.ts`).
const List<String> _kFallbackTimeSlots = [
  '9:00 AM - 10:00 AM',
  '10:00 AM - 11:00 AM',
  '11:00 AM - 12:00 PM',
  '12:00 PM - 1:00 PM',
  '1:00 PM - 2:00 PM',
  '2:00 PM - 3:00 PM',
  '3:00 PM - 4:00 PM',
  '4:00 PM - 5:00 PM',
  'Evening (after 5 PM)',
  'Flexible / TBD',
];

List<String> _parseTimeSlotsFromSignupSettings(Map<String, dynamic> data) {
  final raw = data['timeSlots'];
  final out = <String>[];
  if (raw is List) {
    for (final item in raw) {
      if (item is String) {
        final t = item.trim();
        if (t.isNotEmpty && !out.contains(t)) out.add(t);
      }
    }
  }
  return out;
}

class _TeacherOption {
  const _TeacherOption({
    required this.profileId,
    required this.name,
    required this.specialty,
    this.rating,
  });

  final String profileId;
  final String name;
  final String specialty;
  final double? rating;
}

/// After choosing "Live Teacher Session" on the assessment method screen.
class QuranLearningLiveSessionBookingScreen extends ConsumerStatefulWidget {
  const QuranLearningLiveSessionBookingScreen({super.key});

  @override
  ConsumerState<QuranLearningLiveSessionBookingScreen> createState() =>
      _QuranLearningLiveSessionBookingScreenState();
}

class _QuranLearningLiveSessionBookingScreenState
    extends ConsumerState<QuranLearningLiveSessionBookingScreen> {
  String? _teacherId;
  DateTime? _sessionDate;
  String? _timeSlot;

  bool _teachersLoading = true;
  String? _teachersError;
  List<_TeacherOption> _teachers = const [];
  List<String> _timeSlots = List<String>.from(_kFallbackTimeSlots);
  bool _bookingSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadBookingData();
  }

  void _applyTimeSlots(List<String> slots) {
    final next = slots.isNotEmpty
        ? slots
        : List<String>.from(_kFallbackTimeSlots);
    _timeSlots = next;
    if (_timeSlot != null && !next.contains(_timeSlot)) {
      _timeSlot = null;
    }
    if (_timeSlot == null && next.isNotEmpty) {
      _timeSlot = next.first;
    }
  }

  Future<void> _loadBookingData() async {
    setState(() {
      _teachersLoading = true;
      _teachersError = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      Map<String, dynamic>? settingsData;
      try {
        final settingsRes = await auth.dio.get<Map<String, dynamic>>(
          '/api/quran-learning/signup-settings',
        );
        settingsData = settingsRes.data;
      } catch (_) {
        settingsData = null;
      }

      final assignedMap = await fetchQuranStudentAssignedTeacher(auth.dio);
      final list = <_TeacherOption>[];
      if (assignedMap != null) {
        final m = assignedMap;
        final id = m['profileId']?.toString().trim();
        final name = m['name']?.toString().trim();
        if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
          final specialty =
              (m['specialty']?.toString().trim().isNotEmpty ?? false)
              ? m['specialty'].toString().trim()
              : 'Quran Learning teacher';
          double? rating;
          final r = m['rating'];
          if (r is num) {
            final v = r.toDouble();
            if (v >= 0 && v <= 5) rating = double.parse(v.toStringAsFixed(1));
          }
          list.add(
            _TeacherOption(
              profileId: id,
              name: name,
              specialty: specialty,
              rating: rating,
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _teachers = list;
        _teachersLoading = false;
        if (list.length == 1) {
          _teacherId = list.first.profileId;
        } else if (_teacherId != null &&
            !list.any((t) => t.profileId == _teacherId)) {
          _teacherId = null;
        }
        final parsed = settingsData != null
            ? _parseTimeSlotsFromSignupSettings(settingsData)
            : <String>[];
        _applyTimeSlots(parsed);
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _teachersLoading = false;
        _teachersError = dioErrorMessage(e);
        _teachers = const [];
        _applyTimeSlots(const []);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _teachersLoading = false;
        _teachersError = 'Could not load teachers.';
        _teachers = const [];
        _applyTimeSlots(const []);
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _sessionDate ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) setState(() => _sessionDate = picked);
  }

  /// Parses [sessionDate] + [_timeSlot] into local start/end (same calendar day).
  ({DateTime start, DateTime end})? _sessionWindowLocal() {
    final d = _sessionDate;
    final slot = _timeSlot?.trim();
    if (d == null || slot == null || slot.isEmpty) return null;
    final lower = slot.toLowerCase();
    if (lower.contains('evening')) {
      final start = DateTime(d.year, d.month, d.day, 17, 0);
      return (start: start, end: start.add(const Duration(hours: 1)));
    }
    if (lower.contains('flexible')) {
      final start = DateTime(d.year, d.month, d.day, 12, 0);
      return (start: start, end: start.add(const Duration(hours: 1)));
    }
    final parts = slot.split(RegExp(r'\s*-\s*'));
    if (parts.length != 2) return null;
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(d);
      final fmt = DateFormat('yyyy-MM-dd h:mm a', 'en_US');
      final start = fmt.parse('$dateStr ${parts[0].trim()}');
      final end = fmt.parse('$dateStr ${parts[1].trim()}');
      if (!end.isAfter(start)) return null;
      return (start: start, end: end);
    } catch (_) {
      return null;
    }
  }

  Future<void> _confirm() async {
    if (_teacherId == null || _sessionDate == null || _timeSlot == null) return;
    if (_bookingSubmitting) return;
    final window = _sessionWindowLocal();
    if (window == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not read the selected time slot. Choose another slot or date.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Guard: time slot must be in the future.
    if (window.end.isBefore(DateTime.now())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The selected time slot has already passed. Please pick a future date or time slot.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _bookingSubmitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await createQuranStudentLiveSessionBooking(
        auth.dio,
        teacherProfileId: _teacherId!,
        startsAtIso: window.start.toUtc().toIso8601String(),
        endsAtIso: window.end.toUtc().toIso8601String(),
        timeSlotLabel: _timeSlot,
      );
      if (!mounted) return;
      ref.read(quranLearningStudentSessionsTickProvider.notifier).state++;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your session is booked. Check My Classes for the time; your teacher may add a meeting link.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.go('/quran-learning/student-dashboard');
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg ?? dioErrorMessage(e)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _bookingSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.goldFaint;
    final primary = context.primaryColor;
    final dateLabel = _sessionDate != null
        ? DateFormat('dd/MM/yyyy').format(_sessionDate!)
        : 'dd/mm/yyyy';
    final canConfirm =
        _teacherId != null && _sessionDate != null && _timeSlot != null;
    final infoBg = isDark
        ? primary.withValues(alpha: 0.12)
        : const Color(0xFFE8F4FC);
    final infoBorder = isDark
        ? primary.withValues(alpha: 0.35)
        : const Color(0xFFBBD9F0);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('Initial Assessment'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: context.textPrimary,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              'Book Your Live Session',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Schedule a one-on-one session with your teacher for a live recitation assessment.',
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Your teacher',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (_teachersLoading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: primary,
                    ),
                  ),
                ),
              )
            else if (_teachersError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _teachersError!,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loadBookingData,
                      icon: const Icon(Icons.refresh, size: 20),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (_teachers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No teacher could be resolved yet. Enroll in a Quran Learning course that has '
                  'an instructor set, complete your placement exam, or contact support.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: context.textSecondary,
                  ),
                ),
              )
            else
              ..._teachers.map((t) {
                final selected = _teacherId == t.profileId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _teacherId = t.profileId),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? primary : border,
                            width: selected ? 2 : 1,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: primary.withValues(alpha: 0.1),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: primary.withValues(alpha: 0.15),
                              child: Text(
                                t.name.isNotEmpty
                                    ? t.name[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.name,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    t.specialty,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (t.rating != null)
                              Row(
                                children: [
                                  Icon(
                                    Icons.star_rounded,
                                    color: AppColors.softGold,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    t.rating!.toStringAsFixed(1),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 18),
            Text(
              'Choose Date & Time',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Date',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        dateLabel,
                        style: TextStyle(
                          fontSize: 16,
                          color: _sessionDate != null
                              ? context.textPrimary
                              : context.textSecondary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 20,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Time Slot',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  hint: Text(
                    'Select time',
                    style: TextStyle(color: context.textSecondary),
                  ),
                  value: _timeSlot,
                  items: _timeSlots
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setState(() => _timeSlot = v),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: infoBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: infoBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.videocam_outlined, color: primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Online via Zoom. A meeting link will be sent to your email before the session.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: canConfirm && !_bookingSubmitting
                    ? () => _confirm()
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  disabledBackgroundColor: const Color(
                    0xFF2563EB,
                  ).withValues(alpha: 0.35),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _bookingSubmitting
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Confirm Booking',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
