import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart'
    show
        markQuranLearningLiveSessionAttended,
        quranLearningAuthServiceProvider,
        quranLearningCompletedLiveSessionIdsProvider;
import 'package:quran_app/presentation/screens/quran_learning/zego_call_screen.dart';

/// Full-screen details for a portal-scheduled live class or assessment.
class QuranLearningStudentLiveSessionDetailScreen
    extends ConsumerStatefulWidget {
  const QuranLearningStudentLiveSessionDetailScreen({
    super.key,
    required this.session,
  });

  final Map<String, dynamic> session;

  @override
  ConsumerState<QuranLearningStudentLiveSessionDetailScreen> createState() =>
      _QuranLearningStudentLiveSessionDetailScreenState();
}

class _QuranLearningStudentLiveSessionDetailScreenState
    extends ConsumerState<QuranLearningStudentLiveSessionDetailScreen> {
  bool _joining = false;
  Timer? _statusRefreshTimer;

  DateTime? _parseIso(String? s) {
    if (s == null || s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  int _durationMinutes() {
    final a = _parseIso(widget.session['startsAt']?.toString());
    final b = _parseIso(widget.session['endsAt']?.toString());
    if (a == null || b == null) return 0;
    return b.difference(a).inMinutes.clamp(0, 24 * 120);
  }

  bool _isLiveNow() {
    final now = DateTime.now();
    final a = _parseIso(widget.session['startsAt']?.toString());
    final b = _parseIso(widget.session['endsAt']?.toString());
    if (a == null || b == null) return false;
    return !now.isBefore(a) && now.isBefore(b);
  }

  String _bookingLower() =>
      (widget.session['bookingStatus']?.toString().toLowerCase() ?? 'confirmed')
          .trim();

  bool _isCancelledOrDeclined() {
    final b = _bookingLower();
    return b == 'declined' || b == 'cancelled' || b == 'canceled';
  }

  bool _isPendingBooking() => _bookingLower() == 'pending';

  bool _teacherHasJoinedSession() {
    final raw = widget.session['teacherJoinedAt']?.toString().trim() ?? '';
    if (raw.isEmpty) return false;
    return DateTime.tryParse(raw) != null;
  }

  /// Status label for the detail row (kept in sync with schedule + local call completion).
  String _statusLabel(
    DateTime now,
    DateTime? start,
    DateTime? end,
    Set<String> locallyEndedIds,
  ) {
    if (_isCancelledOrDeclined()) {
      return _bookingLower() == 'declined' ? 'Declined' : 'Cancelled';
    }
    if (_isPendingBooking()) return 'Pending confirmation';
    final id = widget.session['id']?.toString().trim() ?? '';
    if (_teacherHasJoinedSession() &&
        id.isNotEmpty &&
        locallyEndedIds.contains(id)) {
      return 'Completed';
    }
    if (end != null && !end.isAfter(now)) return 'Ended';
    if (start != null &&
        end != null &&
        !now.isBefore(start) &&
        now.isBefore(end)) {
      return 'Live now';
    }
    if (start != null && now.isBefore(start)) return 'Upcoming';
    return 'Scheduled';
  }

  bool _canJoinSession(
    DateTime now,
    DateTime? start,
    DateTime? end,
    Set<String> locallyEndedIds,
  ) {
    if (_isCancelledOrDeclined()) return false;
    if (_isPendingBooking()) return false;
    final id = widget.session['id']?.toString().trim() ?? '';
    if (_teacherHasJoinedSession() &&
        id.isNotEmpty &&
        locallyEndedIds.contains(id)) {
      return false;
    }
    if (end != null && !end.isAfter(now)) return false;
    return true;
  }

  String _joinButtonLabel(
    bool live,
    bool canJoin,
    Set<String> locallyEndedIds,
  ) {
    if (!canJoin) {
      if (_isCancelledOrDeclined()) return 'Not available';
      final id = widget.session['id']?.toString().trim() ?? '';
      if (_teacherHasJoinedSession() &&
          id.isNotEmpty &&
          locallyEndedIds.contains(id)) {
        return 'Completed';
      }
      final end = _parseIso(widget.session['endsAt']?.toString());
      if (end != null && !end.isAfter(DateTime.now())) return 'Session ended';
      return 'Not available';
    }
    return live ? 'Join now' : 'Join session';
  }

  @override
  void initState() {
    super.initState();
    final start = _parseIso(widget.session['startsAt']?.toString());
    final end = _parseIso(widget.session['endsAt']?.toString());
    final now = DateTime.now();

    if (start != null && start.isAfter(now)) {
      _statusRefreshTimer = Timer(
        start.difference(now) + const Duration(seconds: 1),
        () {
          if (!mounted) return;
          setState(() {});
          if (end != null && end.isAfter(DateTime.now())) {
            _statusRefreshTimer = Timer(
              end.difference(DateTime.now()) + const Duration(seconds: 1),
              () {
                if (mounted) setState(() {});
              },
            );
          }
        },
      );
    } else if (end != null && end.isAfter(now)) {
      _statusRefreshTimer = Timer(
        end.difference(now) + const Duration(seconds: 1),
        () {
          if (mounted) setState(() {});
        },
      );
    }
  }

  @override
  void dispose() {
    _statusRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _joinCall() async {
    final sessionId = widget.session['id']?.toString().trim() ?? '';
    if (sessionId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session is not available yet.')),
      );
      return;
    }

    setState(() => _joining = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();

      String userId = sessionId;
      String userName = 'Student';
      try {
        final me = await auth.getMe();
        final user = me['user'] as Map<String, dynamic>? ?? me;
        final id =
            user['id']?.toString().trim() ?? user['_id']?.toString().trim();
        if (id != null && id.isNotEmpty) userId = id;
        final un =
            user['username']?.toString().trim() ??
            user['email']?.toString().trim();
        if (un != null && un.isNotEmpty) userName = un;
      } catch (_) {
        // Use fallback userId/userName
      }

      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ZegoCallScreen(
            callID: sessionId,
            userID: userId,
            userName: userName,
            onCallEnded: () {
              unawaited(markQuranLearningLiveSessionAttended(ref, sessionId));
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    final isClass = widget.session['kind']?.toString() == 'class';
    final title = widget.session['title']?.toString().trim().isNotEmpty == true
        ? widget.session['title'].toString()
        : (isClass ? 'Live class' : 'Assessment');
    final teacher =
        (widget.session['teacherName']?.toString().trim().isNotEmpty ?? false)
        ? widget.session['teacherName'].toString().trim()
        : 'Your teacher';
    final start = _parseIso(widget.session['startsAt']?.toString());
    final end = _parseIso(widget.session['endsAt']?.toString());
    final dateFmt = DateFormat('EEE, MMM d, y · h:mm a');
    final mins = _durationMinutes();
    final desc = widget.session['description']?.toString().trim() ?? '';
    final live = _isLiveNow();
    final border = context.dividerColor.withValues(alpha: 0.75);
    final cardBg = context.surfaceColor;
    final now = DateTime.now();
    final locallyEnded = ref.watch(
      quranLearningCompletedLiveSessionIdsProvider,
    );
    final status = _statusLabel(now, start, end, locallyEnded);
    final canJoin = _canJoinSession(now, start, end, locallyEnded);
    final showEndedBanner =
        !_isCancelledOrDeclined() &&
        !_isPendingBooking() &&
        (status == 'Completed' || status == 'Ended');

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        foregroundColor: context.textPrimary,
        elevation: 0,
        title: Text(
          isClass ? 'Class details' : 'Assessment details',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          if (live)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFE53935).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE53935),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'LIVE NOW',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: Color(0xFFE53935),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            )
          else if (showEndedBanner)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF43A047).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    status == 'Completed'
                        ? Icons.check_circle_rounded
                        : Icons.event_available_rounded,
                    color: const Color(0xFF2E7D32),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    status == 'Completed'
                        ? 'SESSION COMPLETED'
                        : 'SESSION ENDED',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Color(0xFF2E7D32),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 16),
          _DetailRow(
            icon: Icons.person_outline_rounded,
            label: 'Teacher',
            value: teacher,
            onCard: context.textPrimary,
          ),
          if (start != null) ...[
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.schedule_rounded,
              label: 'Starts',
              value: dateFmt.format(start.toLocal()),
              onCard: context.textPrimary,
            ),
          ],
          if (end != null) ...[
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.event_rounded,
              label: 'Ends',
              value: dateFmt.format(end.toLocal()),
              onCard: context.textPrimary,
            ),
          ],
          if (mins > 0) ...[
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.timelapse_rounded,
              label: 'Duration',
              value: '$mins minutes',
              onCard: context.textPrimary,
            ),
          ],
          const SizedBox(height: 12),
          _DetailRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            value: status,
            onCard: context.textPrimary,
          ),
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Notes',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Text(
                desc,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: context.textSecondary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: (_joining || !canJoin) ? null : _joinCall,
              style: FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: primary.withValues(alpha: 0.45),
                disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _joining
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      canJoin
                          ? Icons.videocam_rounded
                          : (_isCancelledOrDeclined()
                                ? Icons.block_rounded
                                : Icons.check_circle_outline_rounded),
                    ),
              label: Text(
                _joinButtonLabel(live, canJoin, locallyEnded),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onCard,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color onCard;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: onCard.withValues(alpha: 0.55)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: onCard.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: onCard,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
