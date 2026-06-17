import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/zego_call_screen.dart';

class QuranLearningTeacherLiveStreamScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherLiveStreamScreen({
    super.key,
    required this.myStudents,
    this.initialSession,
  });

  final List<Map<String, dynamic>> myStudents;
  final Map<String, dynamic>? initialSession;

  @override
  ConsumerState<QuranLearningTeacherLiveStreamScreen> createState() =>
      _QuranLearningTeacherLiveStreamScreenState();
}

class _QuranLearningTeacherLiveStreamScreenState
    extends ConsumerState<QuranLearningTeacherLiveStreamScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  final Set<String> _selectedStudentIds = <String>{};
  bool _publicSession = false;
  String? _selectedBatch;
  bool _sending = false;
  bool _starting = false;

  List<Map<String, dynamic>> get _studentOptions {
    return widget.myStudents
        .map((s) => Map<String, dynamic>.from(s))
        .where((s) => (s['id']?.toString().trim().isNotEmpty ?? false))
        .toList();
  }

  String get _roomId {
    final sid = widget.initialSession?['id']?.toString().trim();
    if (sid != null && sid.isNotEmpty) return sid;
    return 'live_${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  void initState() {
    super.initState();
    final initialTitle = widget.initialSession?['title']?.toString().trim();
    _titleCtrl = TextEditingController(
      text: (initialTitle != null && initialTitle.isNotEmpty)
          ? initialTitle
          : 'Live class stream',
    );
    _descCtrl = TextEditingController();
    final initialStudent = widget.initialSession?['studentUserId']
        ?.toString()
        .trim();
    if (initialStudent != null && initialStudent.isNotEmpty) {
      _selectedStudentIds.add(initialStudent);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  List<String> _batches() {
    final out = <String>{};
    for (final s in widget.myStudents) {
      final b = s['batch']?.toString().trim();
      if (b != null && b.isNotEmpty) out.add(b);
      final c = s['courseTitle']?.toString().trim();
      if (c != null && c.isNotEmpty) out.add(c);
    }
    return out.toList()..sort();
  }

  Future<void> _sendJoinRequests() async {
    if (_selectedStudentIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one student.')),
      );
      return;
    }
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final chat = ref.read(qlChatServiceProvider);
      final title = _titleCtrl.text.trim().isEmpty
          ? 'Live class'
          : _titleCtrl.text.trim();
      for (final studentId in _selectedStudentIds) {
        final room = await chat.getOrCreateRoom(studentId);
        final roomId = room['roomId']?.toString().trim() ?? '';
        if (roomId.isEmpty) continue;
        await chat.sendMessage(
          roomId: roomId,
          text:
              'Please join the live stream now.\n'
              'Title: $title\n'
              'Session: ${_publicSession ? 'Public' : 'Private'}\n'
              '${_selectedBatch != null ? 'Batch: $_selectedBatch\n' : ''}'
              '${_descCtrl.text.trim().isNotEmpty ? 'Notes: ${_descCtrl.text.trim()}\n' : ''}'
              'Room: $_roomId',
        );
        await chat.sendMessage(
          roomId: roomId,
          text:
              '[QL_LIVE_REQUEST]|$_roomId|$title|${_publicSession ? 'public' : 'private'}',
        );
      }
      ref.read(qlChatRoomsTickProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Join request sent to selected students.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not send requests: $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openStudentPicker() async {
    final options = _studentOptions;
    if (options.isEmpty) return;
    final selected = Set<String>.from(_selectedStudentIds);
    var query = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            final filtered = options.where((s) {
              final name = (s['name']?.toString().trim().isNotEmpty ?? false)
                  ? s['name'].toString().trim()
                  : 'Student';
              final q = query.trim().toLowerCase();
              if (q.isEmpty) return true;
              return name.toLowerCase().contains(q);
            }).toList();
            return AlertDialog(
              title: const Text('Select students'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search students',
                        prefixIcon: Icon(Icons.search_rounded),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setLocal(() => query = v),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        itemBuilder: (context, i) {
                          final s = filtered[i];
                          final id = s['id']?.toString().trim() ?? '';
                          final name =
                              (s['name']?.toString().trim().isNotEmpty ?? false)
                              ? s['name'].toString().trim()
                              : 'Student';
                          return CheckboxListTile(
                            value: selected.contains(id),
                            contentPadding: EdgeInsets.zero,
                            title: Text(name),
                            onChanged: (v) {
                              setLocal(() {
                                if (v == true) {
                                  selected.add(id);
                                } else {
                                  selected.remove(id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _selectedStudentIds
                        ..clear()
                        ..addAll(selected);
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _startLiveStream() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();

      var userId = _roomId;
      var userName = 'Teacher';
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
      } catch (_) {}

      if (!mounted) return;
      if (_selectedStudentIds.isNotEmpty) {
        try {
          final chat = ref.read(qlChatServiceProvider);
          final title = _titleCtrl.text.trim().isEmpty
              ? 'Live class'
              : _titleCtrl.text.trim();
          for (final studentId in _selectedStudentIds) {
            final room = await chat.getOrCreateRoom(studentId);
            final roomId = room['roomId']?.toString().trim() ?? '';
            if (roomId.isEmpty) continue;
            await chat.sendMessage(
              roomId: roomId,
              text:
                  '[QL_LIVE_STARTED]|$_roomId|$title|${_publicSession ? 'public' : 'private'}',
            );
          }
          ref.read(qlChatRoomsTickProvider.notifier).state++;
        } catch (_) {
          // Ignore chat signal failures; live stream can still start.
        }
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ZegoCallScreen(
            callID: _roomId,
            userID: userId,
            userName: userName,
            onLocalUserEnteredCallRoom: () async {
              final sessionId = widget.initialSession?['id']?.toString().trim();
              if (sessionId == null || sessionId.isEmpty) return;
              final auth = ref.read(quranLearningAuthServiceProvider);
              await auth.ensureAuthTokenOnDio();
              await markQuranTeacherJoinedLiveSession(auth.dio, sessionId);
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final hasStudents = widget.myStudents.isNotEmpty;
    final batches = _batches();
    return Scaffold(
      appBar: AppBar(title: const Text('Live Class')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Text(
            'Session Setup Options',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: primary.withValues(alpha: 0.18)),
              color: primary.withValues(alpha: 0.06),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('• Start Live Class Now (instant session)'),
                SizedBox(height: 6),
                Text('• Schedule Session (set date & time)'),
                SizedBox(height: 6),
                Text('• Public vs Private Session'),
                SizedBox(height: 6),
                Text('• Title & Description'),
                SizedBox(height: 6),
                Text('• Select Course / Batch'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Live stream title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(
                value: true,
                label: Text('Public'),
                icon: Icon(Icons.public_rounded, size: 18),
              ),
              ButtonSegment<bool>(
                value: false,
                label: Text('Private'),
                icon: Icon(Icons.lock_outline_rounded, size: 18),
              ),
            ],
            selected: {_publicSession},
            onSelectionChanged: (set) {
              setState(() => _publicSession = set.first);
            },
          ),
          if (batches.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: _selectedBatch,
              decoration: const InputDecoration(
                labelText: 'Select Course / Batch',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Any batch'),
                ),
                ...batches.map(
                  (b) => DropdownMenuItem<String?>(value: b, child: Text(b)),
                ),
              ],
              onChanged: (v) => setState(() => _selectedBatch = v),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: primary.withValues(alpha: 0.08),
              border: Border.all(color: primary.withValues(alpha: 0.2)),
            ),
            child: Text(
              'Room ID: $_roomId',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: onSurface.withValues(alpha: 0.86),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Invite students',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (!hasStudents)
            Text(
              'No students available.',
              style: TextStyle(color: onSurface.withValues(alpha: 0.65)),
            )
          else ...[
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _openStudentPicker,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Students',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                ),
                child: Text(
                  _selectedStudentIds.isEmpty
                      ? 'Select students'
                      : '${_selectedStudentIds.length} selected',
                  style: TextStyle(
                    color: _selectedStudentIds.isEmpty
                        ? onSurface.withValues(alpha: 0.6)
                        : onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _sending ? null : _sendJoinRequests,
              icon: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('Send Join Request'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _starting ? null : _startLiveStream,
              icon: _starting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.live_tv_rounded),
              label: const Text(
                'Start Live Stream',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
