import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_teacher_schedule_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

const Color _kAvailableGreen = Color(0xFF2E7D32);
const Color _kBookedBlue = Color(0xFF1565C0);

Map<String, List<int>> _parseAvailability(dynamic raw) {
  final out = <String, List<int>>{};
  if (raw is! Map) return out;
  for (final e in raw.entries) {
    final k = e.key.toString();
    final v = e.value;
    if (v is! List) continue;
    final hours = <int>[];
    for (final x in v) {
      if (x is num) {
        final h = x.round();
        if (h >= 6 && h <= 22) hours.add(h);
      }
    }
    hours.sort();
    if (hours.isNotEmpty) out[k] = hours;
  }
  return out;
}

List<Map<String, dynamic>> _parseSessions(dynamic raw) {
  if (raw is! List) return [];
  return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

String _weekdayShort(int weekday) {
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  if (weekday < 1 || weekday > 7) return '';
  return names[weekday - 1];
}

bool _isSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime _dayStartLocal(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime? _sessionStartLocal(Map<String, dynamic> s) {
  final iso = s['startsAt']?.toString();
  if (iso == null || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.toLocal();
}

DateTime _sessionEndLocal(Map<String, dynamic> s) {
  final start = _sessionStartLocal(s);
  final iso = s['endsAt']?.toString();
  if (iso != null && iso.isNotEmpty) {
    final e = DateTime.tryParse(iso)?.toLocal();
    if (e != null && start != null && !e.isBefore(start)) return e;
    if (e != null && start == null) return e;
  }
  if (start != null) {
    return start.add(const Duration(hours: 1));
  }
  return DateTime.fromMillisecondsSinceEpoch(0);
}

bool _sessionOverlapsLocalCalendarDay(Map<String, dynamic> s, DateTime day) {
  final start = _sessionStartLocal(s);
  if (start == null) return false;
  final end = _sessionEndLocal(s);
  final d0 = _dayStartLocal(day);
  final d1 = d0.add(const Duration(days: 1));
  return start.isBefore(d1) && end.isAfter(d0);
}

/// Teacher weekly availability + booked live sessions (roster).
class QuranLearningTeacherScheduleScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherScheduleScreen({super.key});

  @override
  ConsumerState<QuranLearningTeacherScheduleScreen> createState() =>
      _QuranLearningTeacherScheduleScreenState();
}

class _QuranLearningTeacherScheduleScreenState
    extends ConsumerState<QuranLearningTeacherScheduleScreen> {
  bool _loading = true;
  String? _error;
  Map<String, List<int>> _availableByWeekday = {};
  List<Map<String, dynamic>> _sessions = [];
  late DateTime _selectedDay;

  static const _hours = [
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
    18,
    19,
    20,
    21,
    22,
  ];

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _selectedDay = DateTime(n.year, n.month, n.day);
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
      final data = await fetchQuranTeacherSchedule(auth.dio);
      if (!mounted) return;
      setState(() {
        _availableByWeekday = _parseAvailability(data['availableByWeekday']);
        _sessions = _parseSessions(data['sessions']);
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.response?.data is Map
            ? (e.response!.data as Map)['error']?.toString()
            : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _wdKey(DateTime d) => '${d.weekday}';

  List<int> _hoursForSelectedWeekday() {
    return List<int>.from(_availableByWeekday[_wdKey(_selectedDay)] ?? []);
  }

  void _setHoursForSelectedDay(List<int> next) {
    next.sort();
    final k = _wdKey(_selectedDay);
    final copy = Map<String, List<int>>.from(_availableByWeekday);
    if (next.isEmpty) {
      copy.remove(k);
    } else {
      copy[k] = next;
    }
    setState(() => _availableByWeekday = copy);
  }

  Future<void> _persistAvailability() async {
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final saved = await putQuranTeacherScheduleAvailability(
        auth.dio,
        availableByWeekday: _availableByWeekday,
      );
      if (!mounted) return;
      setState(() => _availableByWeekday = saved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Availability saved.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  /// Booked if any roster session overlaps this clock hour on the selected day (cannot be toggled as availability).
  String? _bookedStudentAtHour(int hour) {
    final slotStart = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      hour,
    );
    final slotEnd = slotStart.add(const Duration(hours: 1));
    for (final s in _sessions) {
      if (!_sessionOverlapsLocalCalendarDay(s, _selectedDay)) continue;
      final start = _sessionStartLocal(s);
      if (start == null) continue;
      final end = _sessionEndLocal(s);
      if (start.isBefore(slotEnd) && end.isAfter(slotStart)) {
        final n = s['studentName']?.toString().trim();
        return (n != null && n.isNotEmpty) ? n : 'Booked';
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _sessionsOverlappingSelectedDay() {
    final out = <Map<String, dynamic>>[];
    for (final s in _sessions) {
      if (_sessionOverlapsLocalCalendarDay(s, _selectedDay)) {
        out.add(s);
      }
    }
    out.sort((a, b) {
      final ta = _sessionStartLocal(a) ?? DateTime(1970);
      final tb = _sessionStartLocal(b) ?? DateTime(1970);
      return ta.compareTo(tb);
    });
    return out;
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(
        () => _selectedDay = DateTime(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _toggleHour(int hour) async {
    final booked = _bookedStudentAtHour(hour);
    if (booked != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('This hour is booked ($booked).'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final list = _hoursForSelectedWeekday();
    final next = List<int>.from(list);
    if (next.contains(hour)) {
      next.remove(hour);
    } else {
      next.add(hour);
    }
    _setHoursForSelectedDay(next);
    await _persistAvailability();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.primaryColor;
    final onCard = context.textPrimary;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final wdLabel = _weekdayShort(_selectedDay.weekday);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Schedule & Availability',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: primary))
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: primary,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          "$wdLabel's time slots",
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: onCard,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _pickDay,
                        icon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                        label: Text(
                          DateFormat('d MMM yyyy').format(_selectedDay),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _LegendDot(color: _kAvailableGreen, label: 'AVAILABLE'),
                      const SizedBox(width: 16),
                      _LegendDot(color: _kBookedBlue, label: 'BOOKED'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 2.1,
                          ),
                      itemCount: _hours.length,
                      itemBuilder: (context, i) {
                        final hour = _hours[i];
                        final label = DateFormat(
                          'h:mm a',
                        ).format(DateTime(2020, 1, 1, hour));
                        final bookedName = _bookedStudentAtHour(hour);
                        final inPattern = _hoursForSelectedWeekday().contains(
                          hour,
                        );
                        final isBooked = bookedName != null;
                        final available = inPattern && !isBooked;
                        Color borderC;
                        Color fg;
                        if (isBooked) {
                          borderC = _kBookedBlue;
                          fg = _kBookedBlue;
                        } else if (available) {
                          borderC = _kAvailableGreen;
                          fg = _kAvailableGreen;
                        } else {
                          borderC = border;
                          fg = onCard.withValues(alpha: 0.45);
                        }
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: isBooked ? null : () => _toggleHour(hour),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: borderC,
                                  width: isBooked || available ? 2 : 1,
                                ),
                                color: isBooked
                                    ? _kBookedBlue.withValues(alpha: 0.06)
                                    : (available
                                          ? _kAvailableGreen.withValues(
                                              alpha: 0.08,
                                            )
                                          : null),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (available && !isBooked)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 14,
                                          color: fg,
                                        ),
                                      if (available && !isBooked)
                                        const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: fg,
                                          ),
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (isBooked) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      bookedName,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: fg,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        color: primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isSameCalendarDay(_selectedDay, DateTime.now())
                            ? "Today's schedule"
                            : 'Day schedule',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: onCard,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('EEEE, d MMMM').format(_selectedDay),
                    style: TextStyle(
                      fontSize: 13,
                      color: onCard.withValues(alpha: 0.65),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._buildDayScheduleCards(onCard, cardBg, border, primary),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildDayScheduleCards(
    Color onCard,
    Color cardBg,
    Color border,
    Color primary,
  ) {
    final daySessions = _sessionsOverlappingSelectedDay();
    if (daySessions.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Text(
            'No classes on this day.',
            style: TextStyle(color: onCard.withValues(alpha: 0.7)),
          ),
        ),
      ];
    }
    return daySessions.map((s) {
      final startIso = s['startsAt']?.toString() ?? '';
      final endIso = s['endsAt']?.toString() ?? '';
      final start = DateTime.tryParse(startIso)?.toLocal();
      final end = DateTime.tryParse(endIso)?.toLocal();
      final durMin = (start != null && end != null)
          ? end.difference(start).inMinutes
          : 60;
      final timeLabel = start != null
          ? '${DateFormat('h:mm a').format(start)} (${durMin}m)'
          : '—';
      final name = s['studentName']?.toString() ?? 'Student';
      final kind = s['kind']?.toString() == 'assessment'
          ? 'Assessment'
          : (s['title']?.toString().trim().isNotEmpty == true
                ? s['title']!.toString().trim()
                : 'Live class');
      final photo = s['studentProfilePhoto']?.toString();

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule_rounded, color: primary, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            timeLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'UPCOMING',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: onCard.withValues(alpha: 0.45),
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: primary.withValues(alpha: 0.15),
                          backgroundImage:
                              (photo != null && photo.startsWith('http'))
                              ? NetworkImage(photo)
                              : null,
                          child: (photo == null || !photo.startsWith('http'))
                              ? Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: primary,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: onCard,
                                ),
                              ),
                              Text(
                                kind,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: onCard.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: context.textPrimary.withValues(alpha: 0.7),
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}
