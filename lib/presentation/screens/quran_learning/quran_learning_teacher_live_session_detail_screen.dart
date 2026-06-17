import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart'
    show markQuranTeacherJoinedLiveSession, patchQuranTeacherSessionBooking;
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/zego_call_screen.dart';

/// Teacher view: full session / assessment booking with confirm, decline, and join.
class QuranLearningTeacherLiveSessionDetailScreen
    extends ConsumerStatefulWidget {
  const QuranLearningTeacherLiveSessionDetailScreen({
    super.key,
    required this.initialSession,
  });

  final Map<String, dynamic> initialSession;

  @override
  ConsumerState<QuranLearningTeacherLiveSessionDetailScreen> createState() =>
      _QuranLearningTeacherLiveSessionDetailScreenState();
}

class _QuranLearningTeacherLiveSessionDetailScreenState
    extends ConsumerState<QuranLearningTeacherLiveSessionDetailScreen> {
  late Map<String, dynamic> _session;
  bool _actionBusy = false;
  bool _sendingJoinRequest = false;

  /// Parent list should reload (e.g. after confirming a pending booking).
  bool _refreshListOnExit = false;

  @override
  void initState() {
    super.initState();
    _session = Map<String, dynamic>.from(widget.initialSession);
  }

  DateTime? _parseIso(String? s) {
    if (s == null || s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  int _durationMinutes() {
    final a = _parseIso(_session['startsAt']?.toString());
    final b = _parseIso(_session['endsAt']?.toString());
    if (a == null || b == null) return 0;
    return b.difference(a).inMinutes.clamp(0, 24 * 120);
  }

  bool _isLiveNow() {
    final now = DateTime.now();
    final a = _parseIso(_session['startsAt']?.toString());
    final b = _parseIso(_session['endsAt']?.toString());
    if (a == null || b == null) return false;
    return !now.isBefore(a) && now.isBefore(b);
  }

  String _bookingStatus() {
    return (_session['bookingStatus']?.toString().toLowerCase() ?? 'confirmed')
        .trim();
  }

  bool get _isAssessment => _session['kind']?.toString() == 'assessment';
  bool get _isPending => _isAssessment && _bookingStatus() == 'pending';
  bool get _isDeclined => _bookingStatus() == 'declined';

  Future<void> _patch(String action) async {
    final id = _session['id']?.toString().trim();
    if (id == null || id.isEmpty) return;
    setState(() => _actionBusy = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await patchQuranTeacherSessionBooking(auth.dio, id, action: action);
      if (!mounted) return;
      setState(() {
        _session['bookingStatus'] = action == 'confirm'
            ? 'confirmed'
            : 'declined';
        _actionBusy = false;
        if (action == 'confirm') _refreshListOnExit = true;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'confirm' ? 'Booking confirmed.' : 'Booking declined.',
          ),
        ),
      );
      // Stay on screen after confirm so the teacher can start immediately.
      if (action == 'decline' && mounted) context.pop(true);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg ?? dioErrorMessage(e))));
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionBusy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openJoin() async {
    final sessionId = _session['id']?.toString().trim() ?? '';
    if (sessionId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session is not available yet.')),
      );
      return;
    }

    setState(() => _actionBusy = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();

      String userId = sessionId;
      String userName = 'Teacher';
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
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ZegoCallScreen(
            callID: sessionId,
            userID: userId,
            userName: userName,
            onLocalUserEnteredCallRoom: () async {
              final auth = ref.read(quranLearningAuthServiceProvider);
              await auth.ensureAuthTokenOnDio();
              await markQuranTeacherJoinedLiveSession(auth.dio, sessionId);
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  String _studentUserId() {
    for (final key in const [
      'studentUserId',
      'studentId',
      'student_id',
      'student',
      'studentUser',
    ]) {
      final raw = _session[key];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      if (raw is Map<String, dynamic>) {
        final id =
            raw['id']?.toString().trim() ?? raw['_id']?.toString().trim();
        if (id != null && id.isNotEmpty) return id;
      }
    }
    return '';
  }

  Future<void> _sendJoinRequestToStudent() async {
    final studentUserId = _studentUserId();
    if (studentUserId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Student is unavailable for this session.'),
        ),
      );
      return;
    }
    if (_sendingJoinRequest) return;

    setState(() => _sendingJoinRequest = true);
    try {
      final chat = ref.read(qlChatServiceProvider);
      final room = await chat.getOrCreateRoom(studentUserId);
      final roomId = room['roomId']?.toString().trim() ?? '';
      if (roomId.isEmpty) {
        throw StateError('Chat room is unavailable for this student.');
      }

      final sessionTitle = _session['title']?.toString().trim();
      final message = (sessionTitle != null && sessionTitle.isNotEmpty)
          ? 'Please join the live stream now for "$sessionTitle".'
          : 'Please join the live stream now.';
      await chat.sendMessage(roomId: roomId, text: message);
      ref.read(qlChatRoomsTickProvider.notifier).state++;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join request sent to the student.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send join request: $e')),
      );
    } finally {
      if (mounted) setState(() => _sendingJoinRequest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    final isClass = _session['kind']?.toString() == 'class';
    final title = _session['title']?.toString().trim().isNotEmpty == true
        ? _session['title'].toString()
        : (isClass ? 'Live class' : 'Live assessment');
    final student =
        _session['studentName']?.toString().trim().isNotEmpty == true
        ? _session['studentName'].toString().trim()
        : 'Student';
    final start = _parseIso(_session['startsAt']?.toString());
    final end = _parseIso(_session['endsAt']?.toString());
    final dateFmt = DateFormat('EEE, MMM d, y · h:mm a');
    final mins = _durationMinutes();
    final desc = _session['description']?.toString().trim() ?? '';
    final live = _isLiveNow();
    final border = context.dividerColor.withValues(alpha: 0.75);
    final cardBg = context.surfaceColor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (!context.mounted) return;
        context.pop(_refreshListOnExit);
      },
      child: Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: context.backgroundColor,
          foregroundColor: context.textPrimary,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.pop(_refreshListOnExit),
          ),
          title: Text(
            isClass ? 'Class session' : 'Assessment booking',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            if (live)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFE53935).withValues(alpha: 0.35),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.circle, size: 8, color: Color(0xFFE53935)),
                    SizedBox(width: 8),
                    Text(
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
              ),
            _row(Icons.person_outline_rounded, 'Student', student, context),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(
                    _bookingStatus().toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _isDeclined
                      ? AppColors.error.withValues(alpha: 0.12)
                      : (_isPending
                            ? const Color(0xFFFFE0B2)
                            : const Color(0xFFC8E6C9)),
                ),
                if (_isAssessment)
                  Chip(
                    label: const Text(
                      'ASSESSMENT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (start != null) ...[
              const SizedBox(height: 16),
              _row(
                Icons.schedule_rounded,
                'Starts',
                dateFmt.format(start.toLocal()),
                context,
              ),
            ],
            if (end != null) ...[
              const SizedBox(height: 12),
              _row(
                Icons.event_rounded,
                'Ends',
                dateFmt.format(end.toLocal()),
                context,
              ),
            ],
            if (mins > 0) ...[
              const SizedBox(height: 12),
              _row(
                Icons.timelapse_rounded,
                'Duration',
                '$mins minutes',
                context,
              ),
            ],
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
            if (_isPending) ...[
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _actionBusy ? null : () => _patch('decline'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Decline',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _actionBusy ? null : () => _patch('confirm'),
                      style: FilledButton.styleFrom(
                        backgroundColor: primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _actionBusy
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Confirm booking',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                    ),
                  ),
                ],
              ),
            ],
            if (!_isDeclined) ...[
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _isPending ? null : () => _openJoin(),
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.videocam_rounded),
                  label: Text(
                    live ? 'Start session (join now)' : 'Start session',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: (_isPending || _sendingJoinRequest)
                      ? null
                      : _sendJoinRequestToStudent,
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _sendingJoinRequest
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                  label: const Text(
                    'Send Join Request to Student',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (_isPending)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Confirm the booking first, then you can start the in-app session.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value, BuildContext context) {
    final onCard = context.textPrimary;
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
