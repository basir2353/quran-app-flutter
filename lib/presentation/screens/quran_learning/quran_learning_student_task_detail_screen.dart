import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/data/models/api/verse_api_model.dart';
import 'package:quran_app/domain/entities/ayah.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:record/record.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

/// In-app upload path for student recitation audio (not a pasted external link).
bool _qlStudentTaskIsUploadedRecordingUrl(String? s) {
  if (s == null) return false;
  final t = s.trim();
  if (t.isEmpty) return false;
  return t.contains('quran-learning/student-recordings');
}

bool _qlStudentTaskIsAyah(Map<String, dynamic> t) {
  final sn = t['surahNumber'];
  final n = sn is num ? sn.toInt() : int.tryParse(sn?.toString() ?? '');
  return n != null && n >= 1 && n <= 114;
}

String _qlStudentTaskStatusLabelFor(Map<String, dynamic> task) {
  final status = (task['status']?.toString() ?? 'assigned').toLowerCase();
  switch (status) {
    case 'submitted':
      return 'Pending Review';
    case 'reviewed':
      return 'Completed';
    case 'assigned':
      final ev = (task['teacherEvaluation']?.toString() ?? '').toLowerCase();
      if (ev == 'needs_repetition' || ev == 'incorrect') {
        return 'Submit again';
      }
      return 'To do';
    default:
      return status;
  }
}

Color _qlStudentTaskStatusBadgeBg(String label) {
  if (label == 'Pending Review') return const Color(0xFFE3F2FD);
  if (label == 'Completed') return const Color(0xFFE8F5E9);
  if (label == 'Submit again') return const Color(0xFFFFF3E0);
  return const Color(0xFFFFF8E1);
}

Color _qlStudentTaskStatusBadgeFg(String label) {
  if (label == 'Pending Review') return const Color(0xFF1565C0);
  if (label == 'Completed') return const Color(0xFF15803D);
  if (label == 'Submit again') return const Color(0xFFE65100);
  return const Color(0xFFF57F17);
}

IconData _qlStudentTaskStatusIcon(String label) {
  if (label == 'Pending Review') return Icons.schedule_rounded;
  if (label == 'Completed') return Icons.check_rounded;
  if (label == 'Submit again') return Icons.refresh_rounded;
  return Icons.assignment_outlined;
}

String _cleanVerseHtml(String raw) {
  return raw
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _verseTransliterationLine(VerseApiModel? v) {
  if (v?.words == null || v!.words!.isEmpty) return '';
  final parts = <String>[];
  for (final w in v.words!) {
    if (w.charTypeName != 'word') continue;
    final lit = w.transliteration?.text.trim();
    if (lit != null && lit.isNotEmpty) parts.add(lit);
  }
  return parts.join(' ');
}

/// Full-screen task practice / submit flow (matches Quran Learning student task mockups).
class QuranLearningStudentTaskDetailScreen extends ConsumerStatefulWidget {
  const QuranLearningStudentTaskDetailScreen({super.key, required this.task});

  final Map<String, dynamic> task;

  @override
  ConsumerState<QuranLearningStudentTaskDetailScreen> createState() =>
      _QuranLearningStudentTaskDetailScreenState();
}

class _QuranLearningStudentTaskDetailScreenState
    extends ConsumerState<QuranLearningStudentTaskDetailScreen> {
  late int _cursorAyah;
  VerseApiModel? _verse;
  bool _verseLoading = false;
  String? _verseError;
  final AudioPlayer _refAudio = AudioPlayer();
  bool _refAudioLoading = false;
  bool _refAudioReady = false;
  final _noteCtrl = TextEditingController();
  final _noteFocus = FocusNode();
  bool _submitting = false;

  final AudioRecorder _micRecorder = AudioRecorder();
  bool _isStartingRecorder = false;
  bool _isRecording = false;
  int _recordElapsedSec = 0;
  Timer? _recordTicker;
  bool _uploadingRecording = false;

  /// Resolved absolute URL after in-app record+upload; never shown in the text field.
  String? _appUploadedRecordingUrl;

  Map<String, dynamic> get _t => widget.task;

  bool get _isAyah => _qlStudentTaskIsAyah(_t);

  int get _surahId {
    final sn = _t['surahNumber'];
    return sn is num ? sn.toInt() : int.tryParse(sn?.toString() ?? '') ?? 0;
  }

  int get _startAy {
    final v = _t['startAyah'];
    if (v is num) return v.toInt().clamp(1, 286);
    return 1;
  }

  int get _endAy {
    final v = _t['endAyah'];
    if (v is num) return v.toInt().clamp(_startAy, 286);
    return _startAy;
  }

  String get _status => (_t['status']?.toString() ?? 'assigned').toLowerCase();

  bool get _canSubmit => _status == 'assigned';

  @override
  void initState() {
    super.initState();
    _cursorAyah = _startAy.clamp(1, 286);
    final existing = _t['studentNote']?.toString().trim();
    if (existing != null && existing.isNotEmpty) {
      if (_qlStudentTaskIsUploadedRecordingUrl(existing)) {
        _appUploadedRecordingUrl = resolveImageUrl(existing) ?? existing;
      } else {
        _noteCtrl.text = existing;
      }
    }
    unawaited(_loadVerseAndAudio());
  }

  @override
  void dispose() {
    _recordTicker?.cancel();
    if (_isRecording) {
      unawaited(_micRecorder.stop());
    } else if (_isStartingRecorder) {
      unawaited(_micRecorder.cancel());
    }
    _micRecorder.dispose();
    _noteCtrl.dispose();
    _noteFocus.dispose();
    unawaited(_refAudio.dispose());
    super.dispose();
  }

  Future<void> _onMicPressed() async {
    if (!_canSubmit ||
        _uploadingRecording ||
        _submitting ||
        _isStartingRecorder)
      return;
    if (_isRecording) {
      await _stopRecordingAndUpload();
      return;
    }
    if (kIsWeb) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('On web, paste a link to your recording.'),
        ),
      );
      _noteFocus.requestFocus();
      return;
    }
    if (_appUploadedRecordingUrl != null) {
      setState(() => _appUploadedRecordingUrl = null);
    }
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required to record.'),
        ),
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final aacPath = p.join(dir.path, 'ql_rec_$stamp.m4a');
    final wavPath = p.join(dir.path, 'ql_rec_${stamp}_fb.wav');

    if (!mounted) return;
    setState(() {
      _isStartingRecorder = true;
      _recordElapsedSec = 0;
    });

    try {
      try {
        await _micRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: aacPath,
        );
      } catch (_) {
        await _micRecorder.start(
          const RecordConfig(encoder: AudioEncoder.wav),
          path: wavPath,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStartingRecorder = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not start recording: $e')));
      return;
    }

    if (!mounted) return;
    setState(() {
      _isStartingRecorder = false;
      _isRecording = true;
      _recordElapsedSec = 0;
    });
    _recordTicker?.cancel();
    _recordTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordElapsedSec++);
    });
  }

  Future<void> _stopRecordingAndUpload() async {
    _recordTicker?.cancel();
    _recordTicker = null;
    setState(() => _isRecording = false);
    String? path;
    try {
      path = await _micRecorder.stop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not stop recording: $e')));
      }
      return;
    }
    if (path == null || path.isEmpty) return;
    setState(() => _uploadingRecording = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final taskId = _t['id']?.toString() ?? '';
      final url = await uploadQuranStudentTaskRecording(auth.dio, taskId, path);
      if (!mounted) return;
      setState(() {
        _appUploadedRecordingUrl = resolveImageUrl(url) ?? url;
        _noteCtrl.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Recording saved. Submit when you are ready.'),
        ),
      );
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingRecording = false);
    }
  }

  String _verseKey() => '$_surahId:$_cursorAyah';

  Future<void> _loadVerseAndAudio() async {
    if (!_isAyah || _surahId < 1 || _surahId > 114) return;
    setState(() {
      _verseLoading = true;
      _verseError = null;
      _verse = null;
    });
    await _refAudio.stop();
    setState(() {
      _refAudioReady = false;
      _refAudioLoading = false;
    });
    try {
      final repo = ref.read(quranRepositoryProvider);
      final translationId = ref.read(translationLanguageProvider);
      final reciterId = ref.read(selectedAudioReciterProvider);
      final result = await repo.fetchVerseByKeyFromApi(
        _verseKey(),
        words: true,
        translations: translationId.toString(),
        audio: reciterId,
      );
      final verse = result.fold((f) => throw Exception(f.message), (v) => v);
      if (!mounted) return;
      setState(() {
        _verse = verse;
        _verseLoading = false;
      });
      await _bindReferenceAudio(verse);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verseLoading = false;
        _verseError = e.toString();
      });
    }
  }

  String _normalizeAyahAudioUrl(String raw) {
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.startsWith('/')) return 'https://verses.quran.com$raw';
    return 'https://verses.quran.com/$raw';
  }

  Future<void> _bindReferenceAudio(VerseApiModel verse) async {
    final raw = verse.audio?.url;
    if (raw == null || raw.trim().isEmpty) return;
    setState(() => _refAudioLoading = true);
    try {
      await _refAudio.setUrl(_normalizeAyahAudioUrl(raw));
      if (!mounted) return;
      setState(() {
        _refAudioReady = true;
        _refAudioLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refAudioReady = false;
        _refAudioLoading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final taskId = _t['id']?.toString().trim() ?? '';
    if (taskId.isEmpty) return;
    final fromUpload = _appUploadedRecordingUrl?.trim() ?? '';
    final fromField = _noteCtrl.text.trim();
    final note = fromUpload.isNotEmpty ? fromUpload : fromField;
    if (note.isEmpty) {
      final msg = !_isAyah
          ? 'Add your response before submitting.'
          : kIsWeb
          ? 'Paste a link to your recording before submitting.'
          : 'Record your recitation (tap the mic) before submitting.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return;
    }
    // Ayah tasks without an in-app upload must submit a URL (web / pasted link).
    if (fromUpload.isEmpty &&
        _isAyah &&
        !note.startsWith('http://') &&
        !note.startsWith('https://')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please paste a full link (starting with https://).'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await completeQuranStudentTask(auth.dio, taskId, studentNote: note);
      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Ayah? _pickLocalAyah(List<Ayah> ayahs) {
    for (final a in ayahs) {
      if (a.ayahNumberInSurah == _cursorAyah || a.ayahNumber == _cursorAyah) {
        return a;
      }
    }
    return ayahs.isNotEmpty ? ayahs.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    final pageBg = context.backgroundColor;
    final onCard = context.textPrimary;
    final isDark = context.isDark;
    final statusLabel = _qlStudentTaskStatusLabelFor(_t);
    final badgeBg = _qlStudentTaskStatusBadgeBg(statusLabel);
    final badgeFg = _qlStudentTaskStatusBadgeFg(statusLabel);
    final badgeIcon = _qlStudentTaskStatusIcon(statusLabel);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: onCard),
          onPressed: () => context.pop(false),
        ),
        title: Text(
          'Learning',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: onCard,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: _isAyah && _surahId >= 1 && _surahId <= 114
          ? _buildAyahBody(
              context,
              primary,
              onCard,
              isDark,
              pageBg,
              statusLabel,
              badgeBg,
              badgeFg,
              badgeIcon,
            )
          : _buildGenericBody(
              context,
              primary,
              onCard,
              isDark,
              statusLabel,
              badgeBg,
              badgeFg,
              badgeIcon,
            ),
    );
  }

  Widget _buildAyahBody(
    BuildContext context,
    Color primary,
    Color onCard,
    bool isDark,
    Color pageBg,
    String statusLabel,
    Color badgeBg,
    Color badgeFg,
    IconData badgeIcon,
  ) {
    final surahsAsync = ref.watch(surahsProvider);
    return surahsAsync.when(
      loading: () => Center(child: CircularProgressIndicator(color: primary)),
      error: (_, _) => Center(
        child: Text('Could not load surahs.', style: TextStyle(color: onCard)),
      ),
      data: (surahs) {
        Surah? surah;
        for (final s in surahs) {
          if (s.id == _surahId) {
            surah = s;
            break;
          }
        }
        if (surah == null) {
          return Center(
            child: Text('Surah not found.', style: TextStyle(color: onCard)),
          );
        }
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SurahHeroHeader(surah: surah, primary: primary),
                    const SizedBox(height: 12),
                    _AyahProgressStrip(
                      surah: surah,
                      startAy: _startAy,
                      endAy: _endAy,
                      current: _cursorAyah,
                      primary: primary,
                      onCard: onCard,
                      isDark: isDark,
                      onSelect: (a) {
                        if (a < _startAy || a > _endAy) return;
                        setState(() => _cursorAyah = a);
                        unawaited(_loadVerseAndAudio());
                      },
                    ),
                    const SizedBox(height: 16),
                    _AyahContentCard(
                      verse: _verse,
                      verseLoading: _verseLoading,
                      verseError: _verseError,
                      cursorAyah: _cursorAyah,
                      primary: primary,
                      onCard: onCard,
                      isDark: isDark,
                      statusLabel: statusLabel,
                      badgeBg: badgeBg,
                      badgeFg: badgeFg,
                      badgeIcon: badgeIcon,
                      refAudio: _refAudio,
                      refAudioLoading: _refAudioLoading,
                      refAudioReady: _refAudioReady,
                      surahId: _surahId,
                      pickLocalAyah: _pickLocalAyah,
                    ),
                    const SizedBox(height: 16),
                    _YourRecitationCard(
                      title: 'Your Recitation',
                      primary: primary,
                      onCard: onCard,
                      isDark: isDark,
                      noteCtrl: _noteCtrl,
                      noteFocus: _noteFocus,
                      uploadedRecordingUrl: _appUploadedRecordingUrl,
                      onClearUploadedRecording: () => setState(() {
                        _appUploadedRecordingUrl = null;
                      }),
                      enabled: _canSubmit,
                      isStartingRecording: _isStartingRecorder,
                      isRecording: _isRecording,
                      recordElapsedSec: _recordElapsedSec,
                      uploadingRecording: _uploadingRecording,
                      showMic: !kIsWeb,
                      showTextOrUrlField: kIsWeb,
                      onMicPressed: _onMicPressed,
                    ),
                    if (_t['teacherNote']?.toString().trim().isNotEmpty ==
                            true &&
                        _status == 'assigned') ...[
                      const SizedBox(height: 12),
                      _TeacherReturnBanner(
                        note: _t['teacherNote']!.toString(),
                        eval: _t['teacherEvaluation']?.toString(),
                        primary: primary,
                        onCard: onCard,
                      ),
                    ],
                    if (_status == 'reviewed') ...[
                      const SizedBox(height: 12),
                      _ReviewedFeedbackSection(
                        task: _t,
                        primary: primary,
                        onCard: onCard,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            _BottomNavBar(
              primary: primary,
              onCard: onCard,
              canPrev: _cursorAyah > _startAy,
              canNext: _cursorAyah < _endAy,
              onPrev: _cursorAyah > _startAy
                  ? () {
                      setState(() => _cursorAyah -= 1);
                      unawaited(_loadVerseAndAudio());
                    }
                  : null,
              onNext: _cursorAyah < _endAy
                  ? () {
                      setState(() => _cursorAyah += 1);
                      unawaited(_loadVerseAndAudio());
                    }
                  : null,
            ),
            if (_canSubmit)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: _submitting ? null : () => unawaited(_submit()),
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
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
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Submit for review',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ),
              )
            else if (_status == 'submitted')
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Text(
                  'Your teacher will review this soon.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: onCard.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else if (_status == 'reviewed')
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Text(
                  'This assignment is complete.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: onCard.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildGenericBody(
    BuildContext context,
    Color primary,
    Color onCard,
    bool isDark,
    String statusLabel,
    Color badgeBg,
    Color badgeFg,
    IconData badgeIcon,
  ) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _t['title']?.toString() ?? 'Task',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: onCard,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(badgeIcon, size: 14, color: badgeFg),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: badgeFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_t['description']?.toString().trim().isNotEmpty ==
                    true) ...[
                  const SizedBox(height: 12),
                  Text(
                    _t['description'].toString(),
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: onCard.withValues(alpha: 0.78),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _YourRecitationCard(
                  title: 'Your response',
                  primary: primary,
                  onCard: onCard,
                  isDark: isDark,
                  noteCtrl: _noteCtrl,
                  noteFocus: _noteFocus,
                  uploadedRecordingUrl: _appUploadedRecordingUrl,
                  onClearUploadedRecording: () => setState(() {
                    _appUploadedRecordingUrl = null;
                  }),
                  enabled: _canSubmit,
                  isStartingRecording: _isStartingRecorder,
                  isRecording: _isRecording,
                  recordElapsedSec: _recordElapsedSec,
                  uploadingRecording: _uploadingRecording,
                  showMic: !kIsWeb,
                  showTextOrUrlField: true,
                  onMicPressed: _onMicPressed,
                ),
              ],
            ),
          ),
        ),
        if (_canSubmit)
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              12 + MediaQuery.paddingOf(context).bottom,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: _submitting ? null : () => unawaited(_submit()),
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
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
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Submit for review',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SurahHeroHeader extends StatelessWidget {
  const _SurahHeroHeader({required this.surah, required this.primary});

  final Surah surah;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    final revelation = surah.isMakki
        ? 'Meccan'
        : (surah.isMadani ? 'Medinan' : surah.revelationType);
    return ClipPath(
      clipper: _ArcClipper(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
        color: primary,
        child: Column(
          children: [
            Text(
              surah.nameArabic,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              surah.nameEnglish,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$revelation · ${surah.ayahCount} Ayahs',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArcClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 18)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 8,
        0,
        size.height - 18,
      )
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _AyahProgressStrip extends StatelessWidget {
  const _AyahProgressStrip({
    required this.surah,
    required this.startAy,
    required this.endAy,
    required this.current,
    required this.primary,
    required this.onCard,
    required this.isDark,
    required this.onSelect,
  });

  final Surah surah;
  final int startAy;
  final int endAy;
  final int current;
  final Color primary;
  final Color onCard;
  final bool isDark;
  final void Function(int ayah) onSelect;

  @override
  Widget build(BuildContext context) {
    final total = surah.ayahCount;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: total,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final ayahNum = index + 1;
          final inRange = ayahNum >= startAy && ayahNum <= endAy;
          final isCurrent = ayahNum == current;
          final isPast = ayahNum < current;
          final outsideRange = !inRange;
          final lockedFuture = inRange && ayahNum > current;

          Color bg;
          Color fg;
          if (isCurrent) {
            bg = const Color(0xFFFFD54F);
            fg = const Color(0xFF5D4037);
          } else if (isPast && inRange) {
            bg = primary.withValues(alpha: isDark ? 0.35 : 0.22);
            fg = primary;
          } else {
            bg = onCard.withValues(alpha: 0.08);
            fg = onCard.withValues(alpha: 0.35);
          }

          return Material(
            color: bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: outsideRange || lockedFuture
                  ? null
                  : () => onSelect(ayahNum),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: outsideRange || lockedFuture
                      ? Icon(Icons.lock_rounded, size: 18, color: fg)
                      : Text(
                          '$ayahNum',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: fg,
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AyahContentCard extends ConsumerWidget {
  const _AyahContentCard({
    required this.verse,
    required this.verseLoading,
    required this.verseError,
    required this.cursorAyah,
    required this.primary,
    required this.onCard,
    required this.isDark,
    required this.statusLabel,
    required this.badgeBg,
    required this.badgeFg,
    required this.badgeIcon,
    required this.refAudio,
    required this.refAudioLoading,
    required this.refAudioReady,
    required this.surahId,
    required this.pickLocalAyah,
  });

  final VerseApiModel? verse;
  final bool verseLoading;
  final String? verseError;
  final int cursorAyah;
  final Color primary;
  final Color onCard;
  final bool isDark;
  final String statusLabel;
  final Color badgeBg;
  final Color badgeFg;
  final IconData badgeIcon;
  final AudioPlayer refAudio;
  final bool refAudioLoading;
  final bool refAudioReady;
  final int surahId;
  final Ayah? Function(List<Ayah>) pickLocalAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = onCard.withValues(alpha: isDark ? 0.2 : 0.12);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Ayah $cursorAyah',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: onCard.withValues(alpha: 0.55),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 14, color: badgeFg),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (verseLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: primary)),
            )
          else if (verseError != null)
            ref
                .watch(ayahsBySurahProvider(surahId))
                .when(
                  data: (ayahs) {
                    final local = pickLocalAyah(ayahs);
                    if (local == null) {
                      return Text(
                        verseError!,
                        style: TextStyle(color: onCard.withValues(alpha: 0.7)),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          local.textArabic,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 22,
                            height: 1.65,
                            color: onCard,
                          ),
                        ),
                        if (local.textSimple != null &&
                            local.textSimple!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            local.textSimple!,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: onCard.withValues(alpha: 0.72),
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (_, _) => Text(
                    verseError!,
                    style: TextStyle(color: onCard.withValues(alpha: 0.7)),
                  ),
                )
          else if (verse != null) ...[
            Text(
              verse!.textArabic,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 22, height: 1.65, color: onCard),
            ),
            const SizedBox(height: 14),
            Text(
              'TRANSLITERATION',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _verseTransliterationLine(verse).isNotEmpty
                  ? _verseTransliterationLine(verse)
                  : (verse!.textUthmaniSimple ?? ''),
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: onCard.withValues(alpha: 0.88),
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'TRANSLATION',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              verse!.translations != null && verse!.translations!.isNotEmpty
                  ? _cleanVerseHtml(verse!.translations!.first.text)
                  : '—',
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: onCard.withValues(alpha: 0.88),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: refAudioLoading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : !refAudioReady
                ? Text(
                    'Reference recitation is not available offline.',
                    style: TextStyle(
                      color: onCard.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  )
                : StreamBuilder<PlayerState>(
                    stream: refAudio.playerStateStream,
                    builder: (context, snap) {
                      final playing = snap.data?.playing ?? false;
                      return Row(
                        children: [
                          Material(
                            color: primary.withValues(alpha: 0.2),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () async {
                                if (playing) {
                                  await refAudio.pause();
                                } else {
                                  await refAudio.play();
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: primary,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Listen to correct recitation',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: onCard,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                StreamBuilder<Duration>(
                                  stream: refAudio.positionStream,
                                  builder: (context, posSnap) {
                                    final pos = posSnap.data ?? Duration.zero;
                                    final dur =
                                        refAudio.duration ?? Duration.zero;
                                    final maxMs = dur.inMilliseconds > 0
                                        ? dur.inMilliseconds.toDouble()
                                        : 1.0;
                                    final v = pos.inMilliseconds / maxMs;
                                    return ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: v.clamp(0.0, 1.0),
                                        minHeight: 4,
                                        backgroundColor: onCard.withValues(
                                          alpha: 0.12,
                                        ),
                                        color: primary,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.volume_up_rounded,
                            color: onCard.withValues(alpha: 0.45),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Animated bars + soft glow while the microphone is capturing audio.
class _VoiceRecordingWaveAnimation extends StatefulWidget {
  const _VoiceRecordingWaveAnimation({
    required this.isActive,
    required this.barColor,
  });

  final bool isActive;
  final Color barColor;

  @override
  State<_VoiceRecordingWaveAnimation> createState() =>
      _VoiceRecordingWaveAnimationState();
}

class _VoiceRecordingWaveAnimationState
    extends State<_VoiceRecordingWaveAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isActive) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _VoiceRecordingWaveAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _controller.repeat(reverse: true);
    } else if (!widget.isActive && oldWidget.isActive) {
      _controller
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final phase = _controller.value * 2 * math.pi;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEBEE).withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFEF9A9A).withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final h = 12.0 + 30.0 * (0.5 + 0.5 * math.sin(phase + i * 0.75));
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Container(
                  width: 6,
                  height: h.clamp(12.0, 44.0),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        widget.barColor.withValues(alpha: 0.55),
                        widget.barColor.withValues(alpha: 0.95),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: widget.barColor.withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

/// Expanding rings behind the mic while recording.
class _MicPulseOverlay extends StatefulWidget {
  const _MicPulseOverlay({
    required this.isActive,
    required this.color,
    required this.child,
  });

  final bool isActive;
  final Color color;
  final Widget child;

  @override
  State<_MicPulseOverlay> createState() => _MicPulseOverlayState();
}

class _MicPulseOverlayState extends State<_MicPulseOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.isActive) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _MicPulseOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _controller.repeat();
    } else if (!widget.isActive && oldWidget.isActive) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final v = _controller.value;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            _pulseRing(v, 0),
            _pulseRing((v + 0.33) % 1.0, 1),
            _pulseRing((v + 0.66) % 1.0, 2),
            child!,
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _pulseRing(double t, int index) {
    final scale = 1.15 + 0.55 * t;
    final opacity = (0.45 * (1 - t)).clamp(0.0, 0.45);
    return IgnorePointer(
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 96 + index * 6,
          height: 96 + index * 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: widget.color.withValues(alpha: opacity),
              width: 2.5,
            ),
          ),
        ),
      ),
    );
  }
}

/// Preview row for the student’s uploaded clip (play / progress / volume look).
class _StudentRecordingPlaybackCard extends StatefulWidget {
  const _StudentRecordingPlaybackCard({
    required this.audioUrl,
    required this.primary,
    required this.onCard,
    required this.isDark,
    required this.enabled,
    this.onRecordAgain,
  });

  final String audioUrl;
  final Color primary;
  final Color onCard;
  final bool isDark;
  final bool enabled;
  final VoidCallback? onRecordAgain;

  @override
  State<_StudentRecordingPlaybackCard> createState() =>
      _StudentRecordingPlaybackCardState();
}

class _StudentRecordingPlaybackCardState
    extends State<_StudentRecordingPlaybackCard> {
  late final AudioPlayer _player = AudioPlayer();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_bind());
  }

  @override
  void didUpdateWidget(covariant _StudentRecordingPlaybackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioUrl != widget.audioUrl) {
      unawaited(_bind());
    }
  }

  Future<void> _bind() async {
    final url = widget.audioUrl.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _player.stop();
      await _player.setUrl(url);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load this recording for preview.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cream = widget.isDark
        ? widget.onCard.withValues(alpha: 0.06)
        : AppColors.bgBase;
    final border = widget.onCard.withValues(alpha: widget.isDark ? 0.14 : 0.1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: cream,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: _loading
              ? Row(
                  children: [
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: widget.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Preparing your recording…',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: widget.onCard.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                )
              : _error != null
              ? Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.warning,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 13,
                          color: widget.onCard.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: widget.enabled
                          ? () => unawaited(_bind())
                          : null,
                      child: const Text('Retry'),
                    ),
                  ],
                )
              : StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, snap) {
                    final playing = snap.data?.playing ?? false;
                    return Row(
                      children: [
                        Material(
                          color: widget.primary.withValues(alpha: 0.2),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: widget.enabled
                                ? () async {
                                    if (playing) {
                                      await _player.pause();
                                    } else {
                                      await _player.play();
                                    }
                                  }
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: widget.primary,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Listen to your recording',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: widget.onCard,
                                ),
                              ),
                              const SizedBox(height: 6),
                              StreamBuilder<Duration>(
                                stream: _player.positionStream,
                                builder: (context, posSnap) {
                                  final pos = posSnap.data ?? Duration.zero;
                                  final dur = _player.duration ?? Duration.zero;
                                  final maxMs = dur.inMilliseconds > 0
                                      ? dur.inMilliseconds.toDouble()
                                      : 1.0;
                                  final v = pos.inMilliseconds / maxMs;
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: v.clamp(0.0, 1.0),
                                      minHeight: 4,
                                      backgroundColor: widget.onCard.withValues(
                                        alpha: 0.12,
                                      ),
                                      color: widget.primary,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.volume_up_rounded,
                          color: widget.onCard.withValues(alpha: 0.45),
                        ),
                      ],
                    );
                  },
                ),
        ),
        if (widget.onRecordAgain != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: widget.enabled
                ? () async {
                    await _player.stop();
                    widget.onRecordAgain!();
                  }
                : null,
            icon: Icon(Icons.mic_none_rounded, color: widget.primary, size: 22),
            label: const Text(
              'Record again',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: widget.primary,
              side: BorderSide(color: widget.primary.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _YourRecitationCard extends StatelessWidget {
  const _YourRecitationCard({
    required this.title,
    required this.primary,
    required this.onCard,
    required this.isDark,
    required this.noteCtrl,
    required this.noteFocus,
    this.uploadedRecordingUrl,
    this.onClearUploadedRecording,
    required this.enabled,
    required this.isStartingRecording,
    required this.isRecording,
    required this.recordElapsedSec,
    required this.uploadingRecording,
    required this.showMic,
    required this.showTextOrUrlField,
    required this.onMicPressed,
  });

  final String title;
  final Color primary;
  final Color onCard;
  final bool isDark;
  final TextEditingController noteCtrl;
  final FocusNode noteFocus;
  final String? uploadedRecordingUrl;
  final VoidCallback? onClearUploadedRecording;
  final bool enabled;
  final bool isStartingRecording;
  final bool isRecording;
  final int recordElapsedSec;
  final bool uploadingRecording;
  final bool showMic;

  /// When false (mobile ayah flow), the large URL field is hidden; recording is enough.
  final bool showTextOrUrlField;
  final VoidCallback onMicPressed;

  String _fmtElapsed(int s) {
    final m = s ~/ 60;
    final r = s % 60;
    return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = onCard.withValues(alpha: isDark ? 0.2 : 0.12);
    final busy = uploadingRecording;
    final showRecordingChrome = (isRecording || isStartingRecording) && !busy;
    final hasUploaded = (uploadedRecordingUrl?.trim() ?? '').isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: onCard,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title == 'Your response'
                ? 'Write your response below. Your teacher will review it.'
                : !showMic
                ? 'Paste a link to your recording (required for teacher review).'
                : hasUploaded
                ? 'Your recording is attached. Submit when you are ready, or record again.'
                : 'Record your recitation — your teacher needs audio to review.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: onCard.withValues(alpha: 0.55),
              height: 1.35,
            ),
          ),
          if (showRecordingChrome) ...[
            const SizedBox(height: 12),
            _VoiceRecordingWaveAnimation(isActive: true, barColor: primary),
            const SizedBox(height: 10),
            if (isStartingRecording && !isRecording)
              Text(
                'Starting recorder…',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: primary,
                  fontSize: 16,
                  letterSpacing: 0.2,
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Color(0xFFC62828),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Recording · ${_fmtElapsed(recordElapsedSec)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFC62828),
                      fontSize: 16,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 4),
            Text(
              isStartingRecording && !isRecording
                  ? 'Almost there…'
                  : 'Tap the button below when you are done',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: onCard.withValues(alpha: 0.5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (hasUploaded) ...[
            _StudentRecordingPlaybackCard(
              audioUrl: uploadedRecordingUrl!.trim(),
              primary: primary,
              onCard: onCard,
              isDark: isDark,
              enabled: enabled && !busy,
              onRecordAgain: onClearUploadedRecording,
            ),
          ] else if (showTextOrUrlField)
            TextField(
              controller: noteCtrl,
              focusNode: noteFocus,
              enabled: enabled && !busy,
              maxLines: title == 'Your response' ? 5 : 3,
              decoration: InputDecoration(
                hintText: title == 'Your response'
                    ? 'Write your response…'
                    : 'https://… (recording URL)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          if (showMic) ...[
            const SizedBox(height: 16),
            Center(
              child: _MicPulseOverlay(
                isActive: showRecordingChrome,
                color: primary,
                child: Material(
                  color: (isRecording || isStartingRecording)
                      ? const Color(0xFFFFEBEE)
                      : primary.withValues(alpha: 0.15),
                  shape: const CircleBorder(),
                  elevation: (isRecording || isStartingRecording) ? 6 : 0,
                  shadowColor: primary.withValues(alpha: 0.35),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap:
                        (enabled && !busy) &&
                            (!isStartingRecording || isRecording)
                        ? onMicPressed
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: busy
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: primary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Uploading…',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: onCard.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            )
                          : isStartingRecording && !isRecording
                          ? SizedBox(
                              width: 36,
                              height: 36,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: primary,
                              ),
                            )
                          : Icon(
                              isRecording
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                              size: 40,
                              color: isRecording
                                  ? const Color(0xFFC62828)
                                  : primary,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              busy
                  ? 'Please wait'
                  : isStartingRecording && !isRecording
                  ? 'Preparing microphone…'
                  : isRecording
                  ? 'Tap to stop and upload'
                  : hasUploaded
                  ? 'Tap the microphone to record again'
                  : 'Tap to record — your clip saves automatically',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: onCard.withValues(alpha: 0.5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewedFeedbackSection extends StatelessWidget {
  const _ReviewedFeedbackSection({
    required this.task,
    required this.primary,
    required this.onCard,
  });

  final Map<String, dynamic> task;
  final Color primary;
  final Color onCard;

  @override
  Widget build(BuildContext context) {
    final note = task['teacherNote']?.toString().trim() ?? '';
    final ev = task['teacherEvaluation']?.toString();
    final score = task['teacherScore'];
    final scoreStr = score is num ? '${score.round()}/10' : null;
    if (note.isEmpty && ev == null && score == null) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC8E6C9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 22, color: primary),
              const SizedBox(width: 8),
              Text(
                'Teacher review',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: onCard,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          if (ev != null && ev.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              ev.replaceAll('_', ' '),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: onCard.withValues(alpha: 0.75),
              ),
            ),
          ],
          if (scoreStr != null) ...[
            const SizedBox(height: 4),
            Text(
              'Score: $scoreStr',
              style: TextStyle(color: onCard.withValues(alpha: 0.8)),
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              note,
              style: TextStyle(fontSize: 14, height: 1.45, color: onCard),
            ),
          ],
        ],
      ),
    );
  }
}

class _TeacherReturnBanner extends StatelessWidget {
  const _TeacherReturnBanner({
    required this.note,
    required this.eval,
    required this.primary,
    required this.onCard,
  });

  final String note;
  final String? eval;
  final Color primary;
  final Color onCard;

  @override
  Widget build(BuildContext context) {
    final evalLine = eval?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFE0B2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, size: 20, color: primary),
              const SizedBox(width: 8),
              Text(
                'From your teacher',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: onCard,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          if (evalLine.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              evalLine.replaceAll('_', ' '),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: onCard.withValues(alpha: 0.7),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            note,
            style: TextStyle(fontSize: 14, height: 1.4, color: onCard),
          ),
        ],
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.primary,
    required this.onCard,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  final Color primary;
  final Color onCard;
  final bool canPrev;
  final bool canNext;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: onCard.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: canPrev ? onPrev : null,
            icon: Icon(
              Icons.chevron_left_rounded,
              color: canPrev ? primary : onCard.withValues(alpha: 0.3),
            ),
            label: Text(
              'Previous',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: canPrev ? primary : onCard.withValues(alpha: 0.3),
              ),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: canNext ? onNext : null,
            icon: Icon(
              Icons.chevron_right_rounded,
              color: canNext ? primary : onCard.withValues(alpha: 0.3),
            ),
            label: Text(
              'Next',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: canNext ? primary : onCard.withValues(alpha: 0.3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
