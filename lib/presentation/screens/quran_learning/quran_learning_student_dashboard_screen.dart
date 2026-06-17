import 'dart:async';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_announcements_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_course_mapping.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_courses_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_entrance_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_live_session_completion_storage.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/presentation/helpers/quran_learning_profile_photo_helper.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_announcements_carousel.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_header_profile_avatar.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_enrollment_course_progress_provider.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/screens/quran_learning/ql_chat_conversations_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/zego_call_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/culuma_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/culuma_products_screen.dart';

class _TaskPillStyle {
  const _TaskPillStyle({
    required this.label,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;
}

class _StudentLiveSignal {
  const _StudentLiveSignal({
    required this.roomId,
    required this.title,
    required this.teacherName,
    required this.kind,
  });

  final String roomId;
  final String title;
  final String teacherName;
  final String kind; // request | started
}

/// Student area: Home, Courses, Classes, Tasks, Progress — all under `/quran-learning/*` only.
class QuranLearningStudentDashboardScreen extends ConsumerStatefulWidget {
  const QuranLearningStudentDashboardScreen({super.key});

  @override
  ConsumerState<QuranLearningStudentDashboardScreen> createState() =>
      _QuranLearningStudentDashboardScreenState();
}

class _CourseOffer {
  const _CourseOffer({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.priceLabel,
    this.isFree = false,
    this.lmsCourseId,
    this.linkedCulumaId,
    this.linkedCulumaTitle,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String priceLabel;
  final bool isFree;

  /// LMS course id for POST /api/lms/enrollments. Null for legacy catalog rows not linked to LMS.
  final String? lmsCourseId;

  /// Optional Culuma linked in the admin for this course ([GET /api/quran-learning/courses]).
  final String? linkedCulumaId;
  final String? linkedCulumaTitle;

  String? get enrollableLmsCourseId {
    final link = lmsCourseId?.trim();
    if (link != null && link.isNotEmpty) return link;
    return null;
  }
}

class _QuranLearningStudentDashboardScreenState
    extends ConsumerState<QuranLearningStudentDashboardScreen> {
  /// 0 Home · 1 Courses · 2 Classes · 3 Tasks · 4 Progress (Quran Learning only).
  int _navIndex = 1;
  int _liveTabViewIndex = 0; // 0 = live sessions, 1 = requests
  List<_StudentLiveSignal> _chatLiveSignals = const [];
  String? _selectedCourseId;
  String? _enrollingCourseId;

  /// True until enrollment + entrance-exam status has been loaded.
  bool _entranceCheckPending = true;

  /// At least one non-dropped LMS enrollment in `catalogSection: quran_learning`.
  bool _hasQuranLearningEnrollment = false;

  /// Active placement exam exists and the student has not submitted it yet.
  bool _examActionRequired = false;

  /// Until enrolled and placement exam is done (if required), navigation is limited to the Courses tab.
  bool get _onboardingLocked =>
      !_hasQuranLearningEnrollment || _examActionRequired;

  bool _qlSessionExcludedFromTabUnlock(Map<String, dynamic> s) {
    final booking =
        (s['bookingStatus']?.toString().toLowerCase() ?? 'confirmed').trim();
    return booking == 'declined' ||
        booking == 'pending' ||
        booking == 'cancelled' ||
        booking == 'canceled';
  }

  /// True when the teacher has entered the live call at least once (server timestamp).
  bool _qlTeacherHasJoinedLiveSession(Map<String, dynamic> s) {
    if (_qlSessionExcludedFromTabUnlock(s)) return false;
    final raw = s['teacherJoinedAt']?.toString().trim() ?? '';
    if (raw.isEmpty) return false;
    return DateTime.tryParse(raw) != null;
  }

  /// Home, Courses, Tasks, Progress, Messages, and Culuma unlock only
  /// after the teacher has joined a booked live session.
  bool _qlSessionOpensStudentTabs(Map<String, dynamic> s) {
    return _qlTeacherHasJoinedLiveSession(s);
  }

  bool _qlHasOpenedStudentTabsAfterFirstLive(
    Iterable<Map<String, dynamic>> sessions,
  ) {
    for (final s in sessions) {
      if (_qlSessionOpensStudentTabs(s)) {
        return true;
      }
    }
    return false;
  }

  bool get _hasOpenedStudentTabsAfterFirstLive =>
      _qlHasOpenedStudentTabsAfterFirstLive(_qlLiveSessions);

  /// For imperative checks inside [setState].
  bool _readHasOpenedStudentTabsAfterFirstLive() =>
      _qlHasOpenedStudentTabsAfterFirstLive(_qlLiveSessions);

  bool get _coursesCatalogLocked =>
      _hasQuranLearningEnrollment &&
      !_examActionRequired &&
      !_hasOpenedStudentTabsAfterFirstLive;

  /// Bottom nav: only one tab tappable at a time during gated phases.
  /// `1` = Courses (enroll / placement), `2` = Classes (until teacher joins first live class), `null` = all tabs.
  int? get _studentNavAllowedOnlyIndex {
    if (_onboardingLocked) return 1;
    if (_coursesCatalogLocked) return 2;
    return null;
  }

  /// Loaded from GET /api/quran-learning/courses (admin-published catalog).
  List<_CourseOffer> _catalogCourses = [];
  bool _catalogLoading = false;

  /// LMS course ids (`courseId` on enrollment) for active Quran Learning enrollments.
  final Set<String> _enrolledQuranLmsCourseIds = {};

  /// Most recent non-dropped Quran Learning enrollment (for Home tab stats).
  Map<String, dynamic>? _primaryQuranEnrollment;

  /// Enrollment row ids for this learner’s Quran Learning courses.
  final Set<String> _quranEnrollmentIds = {};

  /// Certificates whose enrollment is a Quran Learning enrollment.
  List<Map<String, dynamic>> _quranCertificates = [];

  /// Teacher-created assignments (per-student completion row from API).
  List<Map<String, dynamic>> _teacherAssignTasks = [];
  bool _teacherAssignTasksLoading = false;

  /// Portal-scheduled live classes & assessments (GET /api/quran-learning/student/sessions).
  List<Map<String, dynamic>> _qlLiveSessions = [];
  bool _qlSessionsLoading = false;

  /// Admin portal announcements (GET /api/announcements/mobile), published only.
  List<Map<String, dynamic>> _homeAnnouncements = [];
  bool _homeAnnouncementsLoading = false;

  /// Tasks tab: 0 All · 1 Pending · 2 Completed · 3 Overdue
  int _assignmentFilter = 0;

  _CourseOffer _courseFromApi(Map<String, dynamic> m) {
    final rawLms = m['lmsCourseId']?.toString().trim();
    final id = m['id']?.toString() ?? '';
    final cMap = m['culuma'];
    String? linkedCulumaId = m['quranCulumaId']?.toString().trim();
    if (linkedCulumaId != null && linkedCulumaId.isEmpty) linkedCulumaId = null;
    String? linkedCulumaTitle;
    if (cMap is Map) {
      final tid = cMap['id']?.toString().trim();
      if (tid != null && tid.isNotEmpty) linkedCulumaId = tid;
      final tt = cMap['title']?.toString().trim();
      if (tt != null && tt.isNotEmpty) linkedCulumaTitle = tt;
    }
    return _CourseOffer(
      id: id,
      title: m['title']?.toString() ?? '',
      subtitle: m['subtitle']?.toString() ?? '',
      icon: qlIconFromKey(m['iconKey']?.toString()),
      accent: qlColorFromHex(m['accentHex']?.toString()),
      priceLabel: m['priceLabel']?.toString() ?? 'Free',
      isFree: m['isFree'] == true,
      lmsCourseId: (rawLms != null && rawLms.isNotEmpty) ? rawLms : null,
      linkedCulumaId: linkedCulumaId,
      linkedCulumaTitle: linkedCulumaTitle,
    );
  }

  Future<bool> _enrollInCourse(_CourseOffer course) async {
    final courseId = course.enrollableLmsCourseId;
    if (courseId == null || courseId.isEmpty) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This listing is not linked to an LMS course yet. Ask your administrator to link it.',
          ),
        ),
      );
      return false;
    }

    setState(() => _enrollingCourseId = course.id);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await auth.dio.post<Map<String, dynamic>>(
        '/api/lms/enrollments',
        data: {'courseId': courseId},
      );
      if (!mounted) return false;
      await _refreshOnboardingState();
      if (!mounted) return false;
      try {
        final data = await getQuranLearningEntranceExamActive(auth.dio);
        if (!mounted) return false;
        final completed = data['completed'] == true;
        final exam = data['exam'];
        final needsExam = !completed && exam != null && exam is Map;
        if (needsExam) {
          return true;
        }
      } on DioException {
        // No active exam (404) — stay on dashboard.
      } catch (_) {}
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You are enrolled. Welcome!')),
      );
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg ?? 'Could not enroll. Try again.')),
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not enroll. Try again.')),
      );
      return false;
    } finally {
      if (mounted) setState(() => _enrollingCourseId = null);
    }
  }

  Future<void> _loadCatalog() async {
    if (!mounted) return;
    setState(() => _catalogLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranLearningPublishedCourses(auth.dio);
      if (!mounted) return;
      setState(() {
        _catalogCourses = rows.map(_courseFromApi).toList();
        _catalogLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _catalogCourses = [];
        _catalogLoading = false;
      });
    }
  }

  String _initialFromUser(Map<String, dynamic>? user) {
    if (user == null) return 'S';
    final name = (user['username'] ?? user['email'] ?? 'S').toString();
    if (name.isEmpty) return 'S';
    return name[0].toUpperCase();
  }

  String? _qlProfilePhotoUrl(Map<String, dynamic>? u) {
    final raw = u?['profilePhoto']?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    return resolveImageUrl(raw) ?? raw;
  }

  String _qlStudentName(Map<String, dynamic>? u) {
    if (u == null) return 'Student';
    final meta = u['registrationMetadata'];
    if (meta is Map) {
      final m = Map<String, dynamic>.from(meta);
      for (final k in [
        'fullName',
        'full_name',
        'guardianName',
        'studentName',
      ]) {
        final v = m[k]?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
    }
    final un = u['username']?.toString().trim();
    if (un != null && un.isNotEmpty) {
      return un.replaceAll('_', ' ');
    }
    final em = u['email']?.toString() ?? '';
    if (em.contains('@')) {
      return em.split('@').first;
    }
    return 'Student';
  }

  String _qlStudentId(Map<String, dynamic>? u) {
    if (u == null) return '—';
    final topLevelPublicId = u['studentPublicId']?.toString().trim();
    if (topLevelPublicId != null && topLevelPublicId.isNotEmpty) {
      return topLevelPublicId;
    }
    final qlProfile = u['quranLearningProfile'];
    if (qlProfile is Map) {
      final profilePublicId = qlProfile['studentPublicId']?.toString().trim();
      if (profilePublicId != null && profilePublicId.isNotEmpty) {
        return profilePublicId;
      }
    }
    final meta = u['registrationMetadata'];
    if (meta is Map) {
      final m = Map<String, dynamic>.from(meta);
      for (final k in ['studentId', 'student_id', 'qlStudentId', 'learnerId']) {
        final v = m[k]?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
    }
    final uid = u['id']?.toString().trim();
    if (uid != null && uid.isNotEmpty) return uid;
    return '—';
  }

  double _homeProgressFraction() {
    final e = _primaryQuranEnrollment;
    if (e == null) return 0;
    final p = e['progress'];
    if (p is num) return (p.clamp(0, 100).toDouble()) / 100.0;
    return 0;
  }

  String _homeTrackTitle() {
    final e = _primaryQuranEnrollment;
    if (e == null) {
      return _hasQuranLearningEnrollment
          ? 'Your course'
          : 'Enroll in a course to start';
    }
    final direct = e['courseTitle']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final c = e['course'];
    if (c is Map) {
      final t = c['title']?.toString().trim();
      if (t != null && t.isNotEmpty) return t;
    }
    return 'Your course';
  }

  String? _homeLessonProgressLine() {
    final e = _primaryQuranEnrollment;
    if (e == null) return null;
    final done = (e['completedLessons'] as num?)?.toInt() ?? 0;
    final total = (e['totalLessons'] as num?)?.toInt() ?? 0;
    if (total > 0) return '$done of $total lessons completed';
    if (done > 0) return '$done lessons completed';
    return null;
  }

  bool _isEnrolledInOffer(_CourseOffer c) {
    final lid = c.enrollableLmsCourseId;
    if (lid != null &&
        lid.isNotEmpty &&
        _enrolledQuranLmsCourseIds.contains(lid)) {
      return true;
    }
    return _enrolledQuranLmsCourseIds.contains(c.id);
  }

  String _titleForNav(int i) {
    return switch (i) {
      0 => 'Home',
      1 => 'Choose Your Course',
      2 => 'My Classes',
      7 => 'Live Stream',
      3 => 'My Assignments',
      4 => 'My Progress',
      5 => 'Messages',
      6 => 'Culuma',
      _ => 'Quran Learning',
    };
  }

  Widget _bodyForIndex(BuildContext context, Color primary, bool isDark) {
    switch (_navIndex) {
      case 0:
        if (_coursesCatalogLocked) {
          return _buildLockedTabScaffold(
            context,
            title: 'Home',
            subtitle:
                'Open the Classes tab for your booked live class. Home, Courses, Tasks, Progress, Messages, '
                'and Culuma stay locked until your teacher joins that session.',
            primary: primary,
          );
        }
        return _buildHomeBody(context, isDark);
      case 1:
        return _buildCoursesBody(context, primary, isDark);
      case 2:
        return _buildClassesBody(context, primary, isDark);
      case 7:
        return _buildLiveBody(context, primary, isDark);
      case 3:
        return _buildTasksBody(context, primary, isDark);
      case 4:
        return _buildProgressBody(context, primary, isDark);
      case 5:
        if (_coursesCatalogLocked) {
          return _buildLockedTabScaffold(
            context,
            title: 'Messages',
            subtitle:
                'Chat with your teacher unlocks after your teacher joins your first live class from the Classes tab.',
            primary: primary,
          );
        }
        return const QlChatConversationsScreen(embedded: true);
      case 6:
        if (_coursesCatalogLocked) {
          return _buildLockedTabScaffold(
            context,
            title: 'Culuma',
            subtitle:
                'Culuma unlocks after your teacher joins your first live class. Use the Classes tab for your booking.',
            primary: primary,
          );
        }
        return const CulumaProductsScreen();
      default:
        return _buildPlaceholderTab(context);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshOnboardingState());
      unawaited(_hydrateCompletedLiveSessionIdsFromDisk());
    });
  }

  Future<void> _hydrateCompletedLiveSessionIdsFromDisk() async {
    final ids = await QuranLearningLiveSessionCompletionStorage.readIds();
    if (!mounted) return;
    ref.read(quranLearningCompletedLiveSessionIdsProvider.notifier).state = ids;
    if (!_onboardingLocked &&
        _hasQuranLearningEnrollment &&
        !_examActionRequired &&
        !_qlHasOpenedStudentTabsAfterFirstLive(_qlLiveSessions) &&
        _navIndex != 2) {
      setState(() => _navIndex = 2);
    }
  }

  Future<void> _loadHomeAnnouncements(Dio dio) async {
    if (!mounted) return;
    setState(() => _homeAnnouncementsLoading = true);
    try {
      final rows = await fetchAnnouncementsMobile(dio);
      if (!mounted) return;
      setState(() {
        _homeAnnouncements = prepareQlPublishedAnnouncements(rows);
        _homeAnnouncementsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _homeAnnouncements = [];
        _homeAnnouncementsLoading = false;
      });
    }
  }

  Future<void> _refreshOnboardingState() async {
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final dio = auth.dio;
      unawaited(_loadHomeAnnouncements(dio));

      var hasQuran = false;
      final enrolledIds = <String>{};
      final quranRows = <Map<String, dynamic>>[];
      final qEids = <String>{};
      try {
        final me = await dio.get<Map<String, dynamic>>(
          '/api/lms/enrollments/me',
        );
        final raw = me.data?['enrollments'];
        if (raw is List) {
          for (final e in raw) {
            if (e is! Map) continue;
            final m = Map<String, dynamic>.from(e);
            final c = m['course'];
            final section = c is Map ? c['catalogSection']?.toString() : null;
            final status = m['status']?.toString() ?? '';
            if (section == 'quran_learning' && status != 'dropped') {
              hasQuran = true;
              final cid = m['courseId']?.toString().trim();
              if (cid != null && cid.isNotEmpty) enrolledIds.add(cid);
              final eid = m['id']?.toString().trim();
              if (eid != null && eid.isNotEmpty) qEids.add(eid);
              quranRows.add(m);
            }
          }
        }
      } catch (_) {
        // Treat as no enrollment on failure so the student can still see the catalog.
      }
      Map<String, dynamic>? primaryEnroll = quranRows.isNotEmpty
          ? quranRows.first
          : null;

      var examActionRequired = false;
      try {
        final res = await dio.get<Map<String, dynamic>>(
          '/api/quran-learning/entrance-exam/active',
        );
        final data = Map<String, dynamic>.from(res.data ?? {});
        if (!mounted) return;
        final completed = data['completed'] == true;
        final exam = data['exam'];
        if (hasQuran) {
          examActionRequired = !completed && exam != null && exam is Map;
        }
      } on DioException catch (e) {
        if (e.response?.statusCode != 404) rethrow;
        examActionRequired = false;
      }

      if (!mounted) return;
      final locked = !hasQuran || examActionRequired;
      setState(() {
        _entranceCheckPending = false;
        _hasQuranLearningEnrollment = hasQuran;
        _examActionRequired = examActionRequired;
        _enrolledQuranLmsCourseIds
          ..clear()
          ..addAll(enrolledIds);
        _primaryQuranEnrollment = primaryEnroll;
        _quranEnrollmentIds
          ..clear()
          ..addAll(qEids);
        if (locked && _navIndex != 1) {
          _navIndex = 1;
        } else if (!locked &&
            hasQuran &&
            !examActionRequired &&
            !_readHasOpenedStudentTabsAfterFirstLive() &&
            _navIndex != 2) {
          // After onboarding, only Classes is available until the teacher joins your first live class
          // (or your first session completes — legacy).
          _navIndex = 2;
        }
      });
      unawaited(_loadCatalog());
      unawaited(_reloadQuranLessonAndCertificateData(primaryEnroll, qEids));
      // Always load sessions so a student who just booked during onboarding
      // sees their booking even before the LMS enrollment is confirmed in state.
      unawaited(_loadQlLiveSessions());
      if (!locked) {
        unawaited(_loadStudentTeacherTasks());
      }
      if (mounted) {
        ref.invalidate(quranLearningEnrollmentCourseProgressProvider);
      }
    } on DioException {
      if (!mounted) return;
      setState(() {
        _entranceCheckPending = false;
        _hasQuranLearningEnrollment = false;
        _examActionRequired = false;
        _enrolledQuranLmsCourseIds.clear();
        _primaryQuranEnrollment = null;
        _quranEnrollmentIds.clear();
        _quranCertificates = [];
        _teacherAssignTasks = [];
        if (_navIndex != 1) _navIndex = 1;
      });
      unawaited(_loadCatalog());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _entranceCheckPending = false;
        _hasQuranLearningEnrollment = false;
        _examActionRequired = false;
        _enrolledQuranLmsCourseIds.clear();
        _primaryQuranEnrollment = null;
        _quranEnrollmentIds.clear();
        _quranCertificates = [];
        _teacherAssignTasks = [];
        if (_navIndex != 1) _navIndex = 1;
      });
      unawaited(_loadCatalog());
    }
  }

  Future<void> _loadStudentTeacherTasks() async {
    setState(() => _teacherAssignTasksLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranStudentTasks(auth.dio);
      if (!mounted) return;
      setState(() {
        _teacherAssignTasks = rows;
        _teacherAssignTasksLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _teacherAssignTasks = [];
        _teacherAssignTasksLoading = false;
      });
    }
  }

  Future<void> _loadQlLiveSessions() async {
    setState(() => _qlSessionsLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranStudentSessions(auth.dio);
      if (!mounted) return;
      final tabsOpen = _qlHasOpenedStudentTabsAfterFirstLive(rows);
      final classesOnly =
          _hasQuranLearningEnrollment && !_examActionRequired && !tabsOpen;
      setState(() {
        _qlLiveSessions = rows;
        _qlSessionsLoading = false;
        if (classesOnly && _navIndex != 2) {
          _navIndex = 2;
        }
      });
      unawaited(_loadLiveSignalsFromChat());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _qlLiveSessions = [];
        _qlSessionsLoading = false;
      });
    }
  }

  Future<void> _loadLiveSignalsFromChat() async {
    try {
      final chat = ref.read(qlChatServiceProvider);
      final rooms = await chat.getRooms(peerRole: 'TEACHER');
      final out = <_StudentLiveSignal>[];
      for (final r in rooms) {
        final msg = r.lastMessage.trim();
        if (!msg.startsWith('[QL_LIVE_')) continue;
        final parts = msg.split('|');
        if (parts.length < 3) continue;
        final rawType = parts[0].trim();
        final roomId = parts[1].trim();
        final title = parts[2].trim().isEmpty
            ? 'Live session'
            : parts[2].trim();
        if (roomId.isEmpty) continue;
        final kind = rawType == '[QL_LIVE_STARTED]' ? 'started' : 'request';
        out.add(
          _StudentLiveSignal(
            roomId: roomId,
            title: title,
            teacherName: r.otherUserName,
            kind: kind,
          ),
        );
      }
      if (!mounted) return;
      setState(() => _chatLiveSignals = out);
    } catch (_) {
      // Non-fatal, keep UI based on session API only.
    }
  }

  Future<void> _reloadQuranLessonAndCertificateData(
    Map<String, dynamic>? primaryEnroll,
    Set<String> allowedEnrollmentIds,
  ) async {
    final eid = primaryEnroll?['id']?.toString().trim();
    if (eid == null || eid.isEmpty) {
      if (!mounted) return;
      setState(() => _quranCertificates = []);
      return;
    }
    if (!mounted) return;
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final certs = await fetchQuranLearningMyCertificates(auth.dio);
      if (!mounted) return;
      final allowed = allowedEnrollmentIds;
      final filtered = certs.where((c) {
        final ce = c['enrollmentId']?.toString();
        return ce != null && allowed.contains(ce);
      }).toList();
      setState(() => _quranCertificates = filtered);
    } catch (_) {
      if (!mounted) return;
      setState(() => _quranCertificates = []);
    }
  }

  bool get _qlContentLocked =>
      !_hasQuranLearningEnrollment || _examActionRequired;

  void _openEntranceExam() {
    if (!mounted) return;
    context.go('/quran-learning/student-courses');
  }

  void _onContinue() {
    final selectedId = _selectedCourseId;
    if (selectedId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a course to continue')),
      );
      return;
    }
    _CourseOffer? selectedCourse;
    for (final c in _catalogCourses) {
      if (c.id == selectedId) {
        selectedCourse = c;
        break;
      }
    }
    if (selectedCourse == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected course not found. Refresh and try again.'),
        ),
      );
      return;
    }
    unawaited(_continueFromCourseSelection(selectedCourse));
  }

  Future<void> _continueFromCourseSelection(_CourseOffer selectedCourse) async {
    if (_enrollingCourseId != null) return;
    var hasEnrollment = _isEnrolledInOffer(selectedCourse);
    if (!hasEnrollment) {
      final paid = await context.push<bool>(
        '/quran-learning/checkout',
        extra: {
          'courseTitle': selectedCourse.title,
          'courseSubtitle': selectedCourse.subtitle,
          'priceLabel': selectedCourse.priceLabel,
          'isFree': selectedCourse.isFree,
        },
      );
      if (paid != true || !mounted) return;
      final ok = await _enrollInCourse(selectedCourse);
      if (!ok || !mounted) return;
      hasEnrollment = _isEnrolledInOffer(selectedCourse);
    }
    if (_examActionRequired) {
      context.go(
        '/quran-learning/initial-assessment',
        extra: {'courseTitle': selectedCourse.title},
      );
      return;
    }
    if (hasEnrollment) {
      if (_coursesCatalogLocked) {
        if (!mounted) return;
        setState(() => _navIndex = 2);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Use the Classes tab for your live booking. Your self-study lessons unlock after your teacher '
              'joins that class.',
            ),
          ),
        );
      } else {
        context.go('/quran-learning/student-courses');
      }
    }
  }

  Future<void> _confirmExitToMainApp() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Quran Learning?'),
        content: const Text(
          'You will return to the main app. Open Quran Learning again anytime from Home.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      await ref.read(quranLearningAuthServiceProvider).logout();
      await sl<QlChatNotificationService>().stop();
      ref.invalidate(quranLearningUserProvider);
      if (!mounted) return;
      context.go('/home');
    }
  }

  void _onExitModulePressed() {
    unawaited(_confirmExitToMainApp());
  }

  void _onStudentSessionsTick(int? previous, int next) {
    // [previous] / [next] satisfy Riverpod’s listener signature; tick only changes on booking.
    if (previous != null && previous == next) return;
    unawaited(_loadQlLiveSessions());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = context.backgroundColor;
    final primary = context.primaryColor;
    final userAsync = ref.watch(quranLearningUserProvider);

    ref.listen<int>(
      quranLearningStudentSessionsTickProvider,
      _onStudentSessionsTick,
    );

    if (_entranceCheckPending) {
      return Scaffold(
        backgroundColor: pageBg,
        body: Center(child: CircularProgressIndicator(color: primary)),
      );
    }

    final mainBody = _bodyForIndex(context, primary, isDark);

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_onboardingLocked && _examActionRequired)
              _EntranceExamBanner(
                onStart: _openEntranceExam,
                primary: primary,
                isDark: isDark,
              ),
            _buildTopBar(
              context,
              userAsync,
              title: _titleForNav(_navIndex),
              onExitModule: _onExitModulePressed,
              notificationBadge: _navIndex == 2
                  ? _qlClassesNotificationCount()
                  : (_navIndex == 3 || _navIndex == 4)
                  ? _qlOpenAssignmentsCount()
                  : null,
            ),
            Expanded(child: mainBody),
            if (_navIndex == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: SizedBox(
                  height: 52,
                  child: _coursesCatalogLocked
                      ? FilledButton(
                          onPressed: () => setState(() => _navIndex = 2),
                          style: FilledButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: isDark
                                ? AppColors.backgroundDark
                                : Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Open live classes',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.video_call_rounded, size: 22),
                            ],
                          ),
                        )
                      : ElevatedButton(
                          onPressed:
                              _selectedCourseId == null ||
                                  _enrollingCourseId != null
                              ? null
                              : _onContinue,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: isDark
                                ? AppColors.backgroundDark
                                : Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                !_hasQuranLearningEnrollment
                                    ? 'Enroll in a course'
                                    : (_examActionRequired
                                          ? 'Placement exam'
                                          : 'Continue'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _examActionRequired
                                    ? Icons.quiz_rounded
                                    : Icons.chevron_right_rounded,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            _StudentBottomNav(
              currentIndex: _navIndex,
              mutedColor: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
              allowedOnlyIndex: _studentNavAllowedOnlyIndex,
              onTap: (i) {
                setState(() => _navIndex = i);
                if (i == 1 || i == 2 || i == 7) {
                  unawaited(_loadQlLiveSessions());
                  if (i == 7) unawaited(_loadLiveSignalsFromChat());
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  int _qlOpenAssignmentsCount() {
    var n = 0;
    for (final t in _teacherAssignTasks) {
      final st = (t['status']?.toString() ?? '').toLowerCase();
      if (st == 'assigned' || st == 'submitted') n++;
    }
    return n;
  }

  DateTime? _qlParseSessionIso(String? s) {
    if (s == null || s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  bool _qlSessionIsLiveNow(Map<String, dynamic> s, DateTime now) {
    final a = _qlParseSessionIso(s['startsAt']?.toString());
    final b = _qlParseSessionIso(s['endsAt']?.toString());
    if (a == null || b == null) return false;
    return !now.isBefore(a) && now.isBefore(b);
  }

  bool _qlSessionUpcomingSoon(Map<String, dynamic> s, DateTime now) {
    final a = _qlParseSessionIso(s['startsAt']?.toString());
    if (a == null || !a.isAfter(now)) return false;
    return a.difference(now).inHours <= 72;
  }

  int _qlClassesNotificationCount() {
    final now = DateTime.now();
    var n = 0;
    for (final s in _qlLiveSessions) {
      if (_qlSessionIsLiveNow(s, now) || _qlSessionUpcomingSoon(s, now)) n++;
    }
    return n;
  }

  Map<String, dynamic>? _qlFirstLiveSession(DateTime now) {
    Map<String, dynamic>? fallback;
    for (final s in _qlLiveSessions) {
      if (!_qlSessionIsLiveNow(s, now)) continue;
      if (s['kind']?.toString() == 'class') return s;
      fallback ??= s;
    }
    return fallback;
  }

  /// Sessions of [kind] that have not ended yet (in progress or future).
  /// Uses [endsAt] so same-day slots still appear after [startsAt] has passed.
  List<Map<String, dynamic>> _qlUpcomingByKind(String kind, DateTime now) {
    final out = <Map<String, dynamic>>[];
    for (final s in _qlLiveSessions) {
      if (s['kind']?.toString() != kind) continue;
      final b = _qlParseSessionIso(s['endsAt']?.toString());
      if (b != null && b.isAfter(now)) out.add(s);
    }
    out.sort((x, y) {
      final ax = _qlParseSessionIso(x['startsAt']?.toString());
      final ay = _qlParseSessionIso(y['startsAt']?.toString());
      if (ax == null || ay == null) return 0;
      return ax.compareTo(ay);
    });
    return out;
  }

  /// All assessment sessions, regardless of whether they have ended.
  /// Excluded: declined/cancelled only.
  /// Sorted: future first, then past descending so latest bookings appear first.
  List<Map<String, dynamic>> _qlAllAssessments() {
    final out = <Map<String, dynamic>>[];
    for (final s in _qlLiveSessions) {
      if (s['kind']?.toString() != 'assessment') continue;
      final st = (s['bookingStatus']?.toString().toLowerCase() ?? '').trim();
      if (st == 'declined' || st == 'cancelled' || st == 'canceled') continue;
      out.add(s);
    }
    final now = DateTime.now();
    out.sort((x, y) {
      final ax = _qlParseSessionIso(x['startsAt']?.toString());
      final ay = _qlParseSessionIso(y['startsAt']?.toString());
      if (ax == null && ay == null) return 0;
      if (ax == null) return 1;
      if (ay == null) return -1;
      // Future sessions first, then past sorted descending.
      final xFuture = ax.isAfter(now);
      final yFuture = ay.isAfter(now);
      if (xFuture && !yFuture) return -1;
      if (!xFuture && yFuture) return 1;
      return ax.compareTo(ay);
    });
    return out;
  }

  int _qlSessionDurationMinutes(Map<String, dynamic> s) {
    final a = _qlParseSessionIso(s['startsAt']?.toString());
    final b = _qlParseSessionIso(s['endsAt']?.toString());
    if (a == null || b == null) return 0;
    return b.difference(a).inMinutes.clamp(0, 24 * 120);
  }

  Widget _qlWaitingForTeacherJoinBadge(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A2B1F) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? const Color(0xFFD4A76A).withValues(alpha: 0.35)
              : const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.hourglass_top_rounded, size: 14, color: Color(0xFFF59E0B)),
          SizedBox(width: 6),
          Text(
            'Waiting for teacher to join...',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB45309),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openZegoCall(Map<String, dynamic> session) async {
    final sessionId = session['id']?.toString().trim() ?? '';
    if (sessionId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session is not available yet.')),
      );
      return;
    }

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
            ref.read(quranLearningStudentSessionsTickProvider.notifier).state++;
          },
        ),
      ),
    );
  }

  Future<void> _openZegoRoomDirect({
    required String roomId,
    String userLabel = 'Student',
  }) async {
    if (roomId.trim().isEmpty) return;
    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.ensureAuthTokenOnDio();
    var userId = roomId;
    var userName = userLabel;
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
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ZegoCallScreen(
          callID: roomId.trim(),
          userID: userId,
          userName: userName,
        ),
      ),
    );
  }

  /// Server [coinBalance] plus points from Quran Learning teacher task workflow.
  int _qlProgressTotalPoints(
    Map<String, dynamic>? user,
    List<Map<String, dynamic>> tasks,
  ) {
    final coins = (user?['coinBalance'] as num?)?.toInt() ?? 0;
    var taskPts = 0;
    for (final t in tasks) {
      final s = (t['status']?.toString() ?? '').toLowerCase();
      if (s == 'reviewed') {
        taskPts += 45;
      } else if (s == 'submitted') {
        taskPts += 18;
      } else if (s == 'assigned') {
        taskPts += 5;
      }
    }
    return coins + taskPts;
  }

  Widget _qlProgressStatCard({
    required BuildContext context,
    required bool isDark,
    required Color border,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  DateTime? _qlTaskDueDate(Map<String, dynamic> t) {
    final s = t['dueAt']?.toString();
    if (s == null || s.isEmpty) return null;
    try {
      return DateTime.parse(s);
    } catch (_) {
      return null;
    }
  }

  bool _qlTaskIsOverdue(Map<String, dynamic> t) {
    if ((t['status']?.toString().toLowerCase() ?? '') != 'assigned') {
      return false;
    }
    final d = _qlTaskDueDate(t);
    if (d == null) return false;
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    return d.isBefore(startOfToday);
  }

  bool _qlTaskMatchesAssignmentFilter(Map<String, dynamic> t) {
    switch (_assignmentFilter) {
      case 0:
        return true;
      case 1:
        final st = (t['status']?.toString() ?? '').toLowerCase();
        if (st == 'submitted') return true;
        if (st == 'assigned' && !_qlTaskIsOverdue(t)) return true;
        return false;
      case 2:
        return (t['status']?.toString() ?? '').toLowerCase() == 'reviewed';
      case 3:
        return _qlTaskIsOverdue(t);
      default:
        return true;
    }
  }

  _TaskPillStyle _qlTaskPillStyle(Map<String, dynamic> t) {
    final st = (t['status']?.toString() ?? '').toLowerCase();
    if (st == 'reviewed') {
      return const _TaskPillStyle(
        label: 'Completed',
        bg: Color(0xFFE8F5E9),
        fg: Color(0xFF15803D),
        icon: Icons.check_rounded,
      );
    }
    if (st == 'submitted') {
      return const _TaskPillStyle(
        label: 'Pending Review',
        bg: Color(0xFFE3F2FD),
        fg: Color(0xFF1565C0),
        icon: Icons.schedule_rounded,
      );
    }
    if (st == 'assigned') {
      final ev = (t['teacherEvaluation']?.toString() ?? '').toLowerCase();
      if (ev == 'needs_repetition' || ev == 'incorrect') {
        return const _TaskPillStyle(
          label: 'Submit again',
          bg: Color(0xFFFFF3E0),
          fg: Color(0xFFE65100),
          icon: Icons.refresh_rounded,
        );
      }
    }
    if (_qlTaskIsOverdue(t)) {
      return const _TaskPillStyle(
        label: 'Overdue',
        bg: Color(0xFFFFEBEE),
        fg: Color(0xFFC62828),
        icon: Icons.error_outline_rounded,
      );
    }
    return const _TaskPillStyle(
      label: 'To do',
      bg: Color(0xFFFFF8E1),
      fg: Color(0xFFF57F17),
      icon: Icons.assignment_outlined,
    );
  }

  String? _qlSurahEnglishName(Map<String, dynamic> t, List<Surah>? surahs) {
    final raw = t['surahNumber'];
    if (raw == null || surahs == null) return null;
    final n = raw is num ? raw.toInt() : int.tryParse(raw.toString());
    if (n == null || n < 1 || n > 114) return null;
    for (final s in surahs) {
      if (s.id == n) return s.nameEnglish;
    }
    return null;
  }

  String _qlAssignmentSubtitle(Map<String, dynamic> t, List<Surah>? surahs) {
    final sn = t['surahNumber'];
    final startA = t['startAyah'];
    final endA = t['endAyah'];
    if (sn != null) {
      final name = _qlSurahEnglishName(t, surahs) ?? 'Surah $sn';
      if (startA != null && endA != null) {
        return '$name (Ayah $startA-$endA)';
      }
      return name;
    }
    final course = t['courseTitle']?.toString().trim();
    if (course != null && course.isNotEmpty) return course;
    return 'Teacher assignment';
  }

  Widget _assignmentFilterChip(
    BuildContext context, {
    required int index,
    required String label,
    required Color primary,
    required bool isDark,
    required Color border,
  }) {
    final selected = _assignmentFilter == index;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => setState(() => _assignmentFilter = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? primary
                  : (isDark ? AppColors.surfaceDark : Colors.white),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: selected ? primary : border, width: 1),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: selected ? Colors.white : context.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AsyncValue<Map<String, dynamic>?> userAsync, {
    required String title,
    required VoidCallback onExitModule,
    int? notificationBadge,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Exit Quran Learning',
            onPressed: onExitModule,
            icon: Icon(Icons.arrow_back_rounded, color: context.textPrimary),
          ),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {},
            icon: notificationBadge != null && notificationBadge > 0
                ? Badge(
                    backgroundColor: Colors.red.shade600,
                    label: Text(
                      notificationBadge > 99 ? '99+' : '$notificationBadge',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    child: Icon(
                      Icons.notifications_outlined,
                      color: context.textPrimary,
                    ),
                  )
                : Icon(
                    Icons.notifications_outlined,
                    color: context.textPrimary,
                  ),
          ),
          userAsync.when(
            data: (u) {
              final primary = context.primaryColor;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final primarySoft = primary.withValues(
                alpha: isDark ? 0.28 : 0.12,
              );
              return QuranLearningHeaderProfileAvatar(
                initial: _initialFromUser(u),
                profilePhotoUrl: _qlProfilePhotoUrl(u),
                primary: primary,
                primarySoft: primarySoft,
                tooltip: 'Change profile photo',
                onTap: () => unawaited(
                  pickAndUploadQuranLearningProfilePhoto(context, ref),
                ),
              );
            },
            loading: () => CircleAvatar(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.surfaceDark
                  : AppColors.surfaceLight,
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.primaryColor,
                ),
              ),
            ),
            error: (_, _) {
              final primary = context.primaryColor;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final primarySoft = primary.withValues(
                alpha: isDark ? 0.28 : 0.12,
              );
              return QuranLearningHeaderProfileAvatar(
                initial: 'S',
                profilePhotoUrl: null,
                primary: primary,
                primarySoft: primarySoft,
                tooltip: 'Change profile photo',
                onTap: () => unawaited(
                  pickAndUploadQuranLearningProfilePhoto(context, ref),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context, bool isDark) {
    final g = context.primaryColor;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppColors.goldFaint;
    final userAsync = ref.watch(quranLearningUserProvider);
    final pf = _homeProgressFraction();
    final trackTitle = _homeTrackTitle();
    final lessonLine = _homeLessonProgressLine();
    final continueSubtitle = !_hasQuranLearningEnrollment
        ? 'Choose a Quran Learning course from the Courses tab.'
        : _examActionRequired
        ? 'Complete the placement exam, then open lessons.'
        : _coursesCatalogLocked
        ? 'After you book, stay on Classes until your teacher joins the live class — then your lessons unlock.'
        : 'Resume ${_homeTrackTitle()}.';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          userAsync.when(
            data: (u) => _QlProfileCard(
              studentName: _qlStudentName(u),
              studentId: _qlStudentId(u),
              progressFraction: pf,
              trackTitle: trackTitle,
              lessonProgressLine: lessonLine,
            ),
            loading: () => _QlProfileCard(
              studentName: '…',
              studentId: '…',
              progressFraction: pf,
              trackTitle: trackTitle,
              lessonProgressLine: lessonLine,
            ),
            error: (_, _) => _QlProfileCard(
              studentName: 'Student',
              studentId: '—',
              progressFraction: pf,
              trackTitle: trackTitle,
              lessonProgressLine: lessonLine,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _HomeQuickActionCard(
                    title: 'Culuma',
                    icon: Icons.auto_stories_rounded,
                    color: g,
                    onTap: () => setState(() => _navIndex = 6),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HomeQuickActionCard(
                    title: 'Tasks',
                    icon: Icons.assignment_rounded,
                    color: const Color(0xFF9A6B3F),
                    onTap: () => setState(() => _navIndex = 3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HomeQuickActionCard(
                    title: 'Progress',
                    icon: Icons.emoji_events_rounded,
                    color: const Color(0xFF4B7F5A),
                    onTap: () => setState(() => _navIndex = 4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.campaign_rounded, color: g, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Announcements',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/quran-learning/announcements'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'View all',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: g,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_homeAnnouncementsLoading && _homeAnnouncements.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            QuranLearningAnnouncementsCarousel(
              items: _homeAnnouncements,
              loading: _homeAnnouncementsLoading,
              cardBg: isDark ? AppColors.surfaceDark : Colors.white,
              border: cardBorder,
              onCard: context.textPrimary,
              primary: g,
              emptyMessage:
                  'No announcements yet. Your center publishes these from the admin portal '
                  '(Quran Learning → Announcements (app)).',
            ),
          const SizedBox(height: 22),
          Text(
            'Continue Learning',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () {
                if (_examActionRequired) {
                  _openEntranceExam();
                } else if (!_hasQuranLearningEnrollment) {
                  setState(() => _navIndex = 1);
                } else if (_coursesCatalogLocked) {
                  setState(() => _navIndex = 2);
                } else {
                  context.go('/quran-learning/student-courses');
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.14 : 0.05,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: isDark
                          ? AppColors.surfaceDark
                          : AppColors.surfaceLight,
                      child: Icon(Icons.menu_book_rounded, color: g, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Courses',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            continueSubtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Today's focus",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _navIndex = 3),
                child: Text(
                  'View all',
                  style: TextStyle(fontWeight: FontWeight.w700, color: g),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: g, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _hasQuranLearningEnrollment
                        ? (_examActionRequired
                              ? 'Finish your placement exam so your teacher can place you in the right level.'
                              : _coursesCatalogLocked
                              ? 'Use the Classes tab for your live booking. When your teacher joins that class, '
                                    'your course lessons unlock under Courses.'
                              : 'Open My Courses and continue ${_homeTrackTitle()}. '
                                    '${lessonLine ?? 'Work through the next lesson when you are ready.'}')
                        : 'Enroll in a course from the Courses tab, then your lessons and tasks will show here.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoursesBody(BuildContext context, Color primary, bool isDark) {
    if (_catalogLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: CircularProgressIndicator(color: primary),
        ),
      );
    }
    if (_catalogCourses.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeroBanner(primary: primary),
            const SizedBox(height: 24),
            Text(
              'No courses are published yet. Ask your administrator to add courses in the admin portal under Quran Learning → Course catalog.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: context.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    if (_coursesCatalogLocked) {
      return _buildLockedTabScaffold(
        context,
        title: 'Course lessons',
        subtitle:
            'Book from the Classes tab if you have not yet. Your self-study lessons unlock here once your '
            'teacher has joined your first live class.',
        primary: primary,
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeroBanner(primary: primary),
          const SizedBox(height: 20),
          ..._catalogCourses.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CourseCard(
                course: c,
                selected: _selectedCourseId == c.id,
                onTap: () => setState(() => _selectedCourseId = c.id),
                isEnrolled: _isEnrolledInOffer(c),
                isDark: isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedTabScaffold(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color primary,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 48,
              color: primary.withValues(alpha: 0.65),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            if (!_hasQuranLearningEnrollment)
              FilledButton.tonal(
                onPressed: () => setState(() => _navIndex = 1),
                child: const Text('Go to Courses'),
              )
            else if (_examActionRequired)
              FilledButton.tonal(
                onPressed: _openEntranceExam,
                child: const Text('Placement exam'),
              )
            else if (_coursesCatalogLocked)
              FilledButton.tonal(
                onPressed: () => setState(() => _navIndex = 2),
                child: const Text('Open Classes'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassesBody(BuildContext context, Color primary, bool isDark) {
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE8E0D5);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    const accentRed = Color(0xFFE53935);
    final liveBg = isDark ? const Color(0xFF3A2326) : const Color(0xFFFFF5F5);
    final now = DateTime.now();
    final live = _qlContentLocked ? null : _qlFirstLiveSession(now);
    final upcomingClasses = _qlContentLocked
        ? <Map<String, dynamic>>[]
        : _qlUpcomingByKind('class', now);
    // Use _qlAllAssessments so sessions are visible even when endsAt is in
    // the past (e.g. student picked today's date with an already-passed slot).
    final upcomingAssess = _qlAllAssessments();
    final dateFmt = DateFormat('EEE, MMM d, h:mm a');

    return RefreshIndicator(
      color: primary,
      onRefresh: () async {
        await _refreshOnboardingState();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (_qlSessionsLoading && _qlLiveSessions.isEmpty)
            SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator(color: primary)),
            ),
          if (!(_qlSessionsLoading && _qlLiveSessions.isEmpty)) ...[
            if (live != null) ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.push(
                    '/quran-learning/student-live-session',
                    extra: Map<String, dynamic>.from(live),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: liveBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accentRed.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: accentRed,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'LIVE NOW',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color: accentRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          live['title']?.toString() ?? 'Live session',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                          ),
                        ),
                        if (!_qlTeacherHasJoinedLiveSession(live)) ...[
                          const SizedBox(height: 8),
                          _qlWaitingForTeacherJoinBadge(isDark),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.videocam_rounded,
                              size: 18,
                              color: accentRed,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Teacher: ${(live['teacherName']?.toString().trim().isNotEmpty ?? false) ? live['teacherName'].toString().trim() : 'Your teacher'}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: accentRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: () => unawaited(
                              _openZegoCall(Map<String, dynamic>.from(live)),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: accentRed,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.videocam_rounded, size: 22),
                            label: const Text(
                              'Join Class',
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
              ),
              const SizedBox(height: 22),
            ],
            if (!_qlContentLocked) ...[
              Text(
                'Upcoming Classes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (upcomingClasses.isEmpty)
                Text(
                  'No upcoming classes scheduled. Your center can add them under Quran Learning → Live sessions in the portal.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: context.textSecondary,
                  ),
                )
              else
                ...upcomingClasses.map((s) {
                  final start = _qlParseSessionIso(s['startsAt']?.toString());
                  final teacher =
                      (s['teacherName']?.toString().trim().isNotEmpty ?? false)
                      ? s['teacherName'].toString().trim()
                      : 'Your teacher';
                  final mins = _qlSessionDurationMinutes(s);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => context.push(
                          '/quran-learning/student-live-session',
                          extra: Map<String, dynamic>.from(s),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: border),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.2 : 0.05,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Material(
                                  color: const Color(0xFFE3F2FD),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => unawaited(
                                      _openZegoCall(
                                        Map<String, dynamic>.from(s),
                                      ),
                                    ),
                                    child: const SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Icon(
                                        Icons.videocam_rounded,
                                        color: Color(0xFF1976D2),
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 48),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s['title']?.toString() ?? 'Class',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    if (!_qlTeacherHasJoinedLiveSession(s)) ...[
                                      const SizedBox(height: 8),
                                      _qlWaitingForTeacherJoinBadge(isDark),
                                    ],
                                    const SizedBox(height: 10),
                                    if (start != null)
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.schedule_rounded,
                                            size: 18,
                                            color: context.textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              dateFmt.format(start.toLocal()),
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: context.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Teacher: $teacher',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.08,
                                                )
                                              : const Color(0xFFF3F4F6),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          mins > 0 ? '$mins min' : '—',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: context.textSecondary,
                                          ),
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
                    ),
                  );
                }),
            ], // end !_qlContentLocked (Upcoming Classes)
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Live Assessment',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
                if (!_qlContentLocked)
                  TextButton.icon(
                    onPressed: () =>
                        context.push('/quran-learning/live-session-booking'),
                    icon: Icon(Icons.add_rounded, size: 20, color: primary),
                    label: Text(
                      'Book Session',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (upcomingAssess.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Text(
                  'No assessment sessions booked yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: context.textSecondary),
                ),
              )
            else
              ...upcomingAssess.map((s) {
                final start = _qlParseSessionIso(s['startsAt']?.toString());
                final teacher =
                    (s['teacherName']?.toString().trim().isNotEmpty ?? false)
                    ? s['teacherName'].toString().trim()
                    : 'Your teacher';
                final mins = _qlSessionDurationMinutes(s);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push(
                        '/quran-learning/student-live-session',
                        extra: Map<String, dynamic>.from(s),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s['title']?.toString() ?? 'Assessment',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: context.textPrimary,
                              ),
                            ),
                            if (!_qlTeacherHasJoinedLiveSession(s)) ...[
                              const SizedBox(height: 8),
                              _qlWaitingForTeacherJoinBadge(isDark),
                            ],
                            if (start != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                dateFmt.format(start.toLocal()),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              'Teacher: $teacher · $mins min',
                              style: TextStyle(
                                fontSize: 13,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveBody(BuildContext context, Color primary, bool isDark) {
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE8E0D5);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final now = DateTime.now();
    final dateFmt = DateFormat('EEE, MMM d, h:mm a');

    final liveSessions =
        _qlLiveSessions.where((s) {
          final st = (s['bookingStatus']?.toString().toLowerCase() ?? '')
              .trim();
          if (st == 'declined' || st == 'cancelled' || st == 'canceled')
            return false;
          final ends = _qlParseSessionIso(s['endsAt']?.toString());
          if (ends == null) return false;
          // Show not-yet-ended sessions so students can still see and join
          // near-live classes that are about to start or currently live.
          return ends.isAfter(now);
        }).toList()..sort((a, b) {
          final ax = _qlParseSessionIso(a['startsAt']?.toString());
          final ay = _qlParseSessionIso(b['startsAt']?.toString());
          if (ax == null || ay == null) return 0;
          return ax.compareTo(ay);
        });

    final joinRequests =
        _qlLiveSessions.where((s) {
          final st = (s['bookingStatus']?.toString().toLowerCase() ?? '')
              .trim();
          if (st == 'declined' || st == 'cancelled' || st == 'canceled')
            return false;
          final ends = _qlParseSessionIso(s['endsAt']?.toString());
          if (ends != null && !ends.isAfter(now)) return false;
          return !_qlTeacherHasJoinedLiveSession(s);
        }).toList()..sort((a, b) {
          final ax = _qlParseSessionIso(a['startsAt']?.toString());
          final ay = _qlParseSessionIso(b['startsAt']?.toString());
          if (ax == null || ay == null) return 0;
          return ax.compareTo(ay);
        });

    final sessionRoomIds = _qlLiveSessions
        .map((e) => e['id']?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toSet();
    final signalStarted = _chatLiveSignals
        .where((s) => s.kind == 'started' && !sessionRoomIds.contains(s.roomId))
        .toList();
    final signalRequests = _chatLiveSignals
        .where((s) => s.kind == 'request' && !sessionRoomIds.contains(s.roomId))
        .toList();

    return RefreshIndicator(
      color: primary,
      onRefresh: () async => _refreshOnboardingState(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : const Color(0xFFF2EEE7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => setState(() => _liveTabViewIndex = 0),
                    style: FilledButton.styleFrom(
                      elevation: 0,
                      backgroundColor: _liveTabViewIndex == 0
                          ? primary
                          : Colors.transparent,
                      foregroundColor: _liveTabViewIndex == 0
                          ? Colors.white
                          : context.textSecondary,
                    ),
                    child: const Text('Live Sessions'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton(
                    onPressed: () => setState(() => _liveTabViewIndex = 1),
                    style: FilledButton.styleFrom(
                      elevation: 0,
                      backgroundColor: _liveTabViewIndex == 1
                          ? primary
                          : Colors.transparent,
                      foregroundColor: _liveTabViewIndex == 1
                          ? Colors.white
                          : context.textSecondary,
                    ),
                    child: const Text('Requests'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_qlSessionsLoading && _qlLiveSessions.isEmpty)
            SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator(color: primary)),
            ),
          if (!(_qlSessionsLoading && _qlLiveSessions.isEmpty)) ...[
            if (_liveTabViewIndex == 0) ...[
              Text(
                'Live Ongoing Sessions',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (liveSessions.isEmpty)
                Text(
                  'No live sessions available right now.',
                  style: TextStyle(fontSize: 14, color: context.textSecondary),
                )
              else
                ...liveSessions.map((s) {
                  final title = s['title']?.toString() ?? 'Live session';
                  final teacher =
                      (s['teacherName']?.toString().trim().isNotEmpty ?? false)
                      ? s['teacherName'].toString().trim()
                      : 'Your teacher';
                  final start = _qlParseSessionIso(s['startsAt']?.toString());
                  final liveNow = _qlSessionIsLiveNow(s, now);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => unawaited(
                          _openZegoCall(Map<String, dynamic>.from(s)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.live_tv_rounded,
                                color: Color(0xFFE53935),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    if (start != null)
                                      Text(
                                        liveNow
                                            ? 'Live now'
                                            : 'Starts ${dateFmt.format(start.toLocal())}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: liveNow
                                              ? const Color(0xFFE53935)
                                              : context.textSecondary,
                                        ),
                                      ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Teacher: $teacher',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                onPressed: _qlTeacherHasJoinedLiveSession(s)
                                    ? () => unawaited(
                                        _openZegoCall(
                                          Map<String, dynamic>.from(s),
                                        ),
                                      )
                                    : null,
                                child: const Text('Join'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ...signalStarted.map((sig) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () =>
                          unawaited(_openZegoRoomDirect(roomId: sig.roomId)),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.live_tv_rounded,
                              color: Color(0xFFE53935),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sig.title,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Teacher: ${sig.teacherName}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              onPressed: () => unawaited(
                                _openZegoRoomDirect(roomId: sig.roomId),
                              ),
                              child: const Text('Join'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ] else ...[
              Text(
                'Requests To Join',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (joinRequests.isEmpty)
                Text(
                  'No join requests yet.',
                  style: TextStyle(fontSize: 14, color: context.textSecondary),
                )
              else
                ...joinRequests.map((s) {
                  final start = _qlParseSessionIso(s['startsAt']?.toString());
                  final title = s['title']?.toString() ?? 'Live session';
                  final mins = _qlSessionDurationMinutes(s);
                  final teacher =
                      (s['teacherName']?.toString().trim().isNotEmpty ?? false)
                      ? s['teacherName'].toString().trim()
                      : 'Your teacher';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => context.push(
                          '/quran-learning/student-live-session',
                          extra: Map<String, dynamic>.from(s),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _qlWaitingForTeacherJoinBadge(isDark),
                              if (start != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  dateFmt.format(start.toLocal()),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                'Teacher: $teacher · ${mins > 0 ? '$mins min' : '—'}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ...signalRequests.map((sig) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sig.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _qlWaitingForTeacherJoinBadge(isDark),
                          const SizedBox(height: 6),
                          Text(
                            'Teacher: ${sig.teacherName}',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTasksBody(BuildContext context, Color primary, bool isDark) {
    if (_coursesCatalogLocked) {
      return _buildLockedTabScaffold(
        context,
        title: 'My Assignments',
        subtitle:
            'Your teacher’s tasks unlock after your teacher joins your first live class from the Classes tab.',
        primary: primary,
      );
    }
    if (_qlContentLocked) {
      return _buildLockedTabScaffold(
        context,
        title: 'My Assignments',
        subtitle:
            'Tasks your teacher assigns to you will appear here after you enroll and finish setup.',
        primary: primary,
      );
    }
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE8E0D5);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final surahsAsync = ref.watch(surahsProvider);
    final surahs = surahsAsync.valueOrNull;

    final filtered = _teacherAssignTasks
        .where(_qlTaskMatchesAssignmentFilter)
        .toList();

    return RefreshIndicator(
      color: primary,
      onRefresh: () async {
        await _refreshOnboardingState();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _assignmentFilterChip(
                  context,
                  index: 0,
                  label: 'All',
                  primary: primary,
                  isDark: isDark,
                  border: border,
                ),
                _assignmentFilterChip(
                  context,
                  index: 1,
                  label: 'Pending',
                  primary: primary,
                  isDark: isDark,
                  border: border,
                ),
                _assignmentFilterChip(
                  context,
                  index: 2,
                  label: 'Completed',
                  primary: primary,
                  isDark: isDark,
                  border: border,
                ),
                _assignmentFilterChip(
                  context,
                  index: 3,
                  label: 'Overdue',
                  primary: primary,
                  isDark: isDark,
                  border: border,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_teacherAssignTasksLoading && _teacherAssignTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(color: primary)),
            )
          else if (_teacherAssignTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'No assignments yet. When your teacher sends you a task, it will show up here.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: context.textSecondary,
                ),
              ),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'No assignments in this filter.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: context.textSecondary,
                ),
              ),
            )
          else
            ...filtered.map((t) {
              final status = (t['status']?.toString() ?? 'assigned')
                  .toLowerCase();
              final title = t['title']?.toString() ?? 'Task';
              final pill = _qlTaskPillStyle(t);
              final due = _qlTaskDueDate(t);
              final overdue = _qlTaskIsOverdue(t);
              final canSubmit = status == 'assigned';
              final subtitle = _qlAssignmentSubtitle(t, surahs);
              final high =
                  (t['priority']?.toString() ?? 'normal').toLowerCase() ==
                  'high';

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () async {
                      final r = await context.pushNamed<bool>(
                        'quranLearningStudentTask',
                        extra: Map<String, dynamic>.from(t),
                      );
                      if (r == true && mounted) {
                        await _loadStudentTeacherTasks();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.22 : 0.06,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: pill.bg,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              pill.icon,
                                              size: 16,
                                              color: pill.fg,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                pill.label,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: pill.fg,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (high) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primary.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          'High',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: context.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.35,
                                      color: context.textSecondary,
                                    ),
                                    children: [
                                      TextSpan(text: subtitle),
                                      if (due != null) ...[
                                        TextSpan(
                                          text: ' · ',
                                          style: TextStyle(
                                            color: context.textSecondary,
                                          ),
                                        ),
                                        TextSpan(
                                          text:
                                              'Due: ${DateFormat('M/d/yyyy').format(due)}',
                                          style: TextStyle(
                                            color: overdue
                                                ? const Color(0xFFC62828)
                                                : context.textSecondary,
                                            fontWeight: overdue
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (canSubmit) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Tap to open — record, then submit for review',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: primary,
                                    ),
                                  ),
                                ] else if (status == 'submitted') ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Waiting for your teacher to review.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ] else if (status == 'reviewed') ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Tap to view assignment and feedback',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.menu_book_rounded,
                              color: primary,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildProgressBody(BuildContext context, Color primary, bool isDark) {
    if (_coursesCatalogLocked) {
      return _buildLockedTabScaffold(
        context,
        title: 'My Progress',
        subtitle:
            'Progress and certificates unlock after your teacher joins your first live class from the Classes tab.',
        primary: primary,
      );
    }
    if (_qlContentLocked) {
      return _buildLockedTabScaffold(
        context,
        title: 'My Progress',
        subtitle:
            'Points, your Quran Learning course lesson progress, and certificates appear after you enroll.',
        primary: primary,
      );
    }
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE8E0D5);
    final userAsync = ref.watch(quranLearningUserProvider);
    final totalPoints = _qlProgressTotalPoints(
      userAsync.valueOrNull,
      _teacherAssignTasks,
    );
    final courseVmAsync = ref.watch(
      quranLearningEnrollmentCourseProgressProvider,
    );

    return RefreshIndicator(
      color: primary,
      onRefresh: () async {
        ref.invalidate(quranLearningEnrollmentCourseProgressProvider);
        await _refreshOnboardingState();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: _qlProgressStatCard(
                  context: context,
                  isDark: isDark,
                  border: border,
                  icon: Icons.star_rounded,
                  iconBg: const Color(0xFFFFF8E1),
                  iconColor: const Color(0xFFF59E0B),
                  value: '$totalPoints',
                  label: 'TOTAL POINTS',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: courseVmAsync.when(
                  loading: () => _qlProgressStatCard(
                    context: context,
                    isDark: isDark,
                    border: border,
                    icon: Icons.menu_book_rounded,
                    iconBg: const Color(0xFFE8F5E9),
                    iconColor: primary,
                    value: '…',
                    label: 'COURSE',
                  ),
                  error: (error, _) => _qlProgressStatCard(
                    context: context,
                    isDark: isDark,
                    border: border,
                    icon: Icons.menu_book_rounded,
                    iconBg: const Color(0xFFE8F5E9),
                    iconColor: primary,
                    value: '—',
                    label: 'COURSE',
                  ),
                  data: (vm) {
                    if (vm == null || vm.totalLessons < 1) {
                      return _qlProgressStatCard(
                        context: context,
                        isDark: isDark,
                        border: border,
                        icon: Icons.menu_book_rounded,
                        iconBg: const Color(0xFFE8F5E9),
                        iconColor: primary,
                        value: '0%',
                        label: 'COURSE',
                      );
                    }
                    return _qlProgressStatCard(
                      context: context,
                      isDark: isDark,
                      border: border,
                      icon: Icons.menu_book_rounded,
                      iconBg: const Color(0xFFE8F5E9),
                      iconColor: primary,
                      value: '${vm.progressPercent}%',
                      label: 'COURSE',
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Course progress',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          courseVmAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(color: primary)),
            ),
            error: (error, _) => Text(
              'Could not load your course progress.',
              style: TextStyle(color: context.textSecondary, fontSize: 14),
            ),
            data: (vm) {
              if (vm == null) {
                return Text(
                  'Enroll in a Quran Learning course to see lesson progress here. '
                  'Open Courses from the bottom bar, choose a course, and complete checkout.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: context.textSecondary,
                  ),
                );
              }
              if (vm.totalLessons < 1) {
                return Text(
                  'No published lessons in your course yet. Your center can add modules and lessons in the LMS.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: context.textSecondary,
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    vm.courseTitle,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: vm.completedLessons / vm.totalLessons,
                      minHeight: 8,
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : primary.withValues(alpha: 0.12),
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${vm.completedLessons} of ${vm.totalLessons} lessons completed',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Placement / entrance exam items are not counted — only your course lessons.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: context.textSecondary.withValues(alpha: 0.9),
                    ),
                  ),
                  if (vm.modules.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Parts',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...vm.modules.map((m) {
                      final frac = m.total > 0 ? m.completed / m.total : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.surfaceDark
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 6,
                                  backgroundColor: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : primary.withValues(alpha: 0.1),
                                  color: primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${m.completed} of ${m.total} lessons',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'Certificates',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (_quranCertificates.isEmpty)
            Text(
              'No certificate yet. Complete your Quran Learning course requirements — your teacher or center can issue a certificate when you are eligible.',
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            )
          else
            ..._quranCertificates.map((c) {
              final title = c['courseTitle']?.toString() ?? 'Course completion';
              final instructor =
                  (c['instructorName']?.toString().trim().isNotEmpty ?? false)
                  ? c['instructorName'].toString().trim()
                  : 'Your instructor';
              final rawDate = c['issuedAt']?.toString() ?? '';
              String dateLine = rawDate;
              final parsed = DateTime.tryParse(rawDate);
              if (parsed != null) {
                dateLine = DateFormat.yMMMMd().format(parsed);
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              primary,
                              Color.lerp(
                                primary,
                                Colors.black,
                                isDark ? 0.15 : 0.08,
                              )!,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.workspace_premium_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Issued by $instructor',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.95),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dateLine,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: -8,
                        bottom: -12,
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          size: 120,
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPlaceholderTab(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.construction_rounded,
              size: 48,
              color: context.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              'Coming soon',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This section will be available in a future update.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _QlProfileCard extends StatelessWidget {
  const _QlProfileCard({
    required this.studentName,
    required this.studentId,
    required this.progressFraction,
    required this.trackTitle,
    this.lessonProgressLine,
  });

  final String studentName;
  final String studentId;
  final double progressFraction;
  final String trackTitle;
  final String? lessonProgressLine;

  @override
  Widget build(BuildContext context) {
    final header = context.primaryColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(header, Colors.black, 0.18)!,
            Color.lerp(header, Colors.black, 0.32)!,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: header.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Assalamu Alaikum,',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            studentName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'STUDENT ID $studentId',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 76,
                        height: 76,
                        child: CircularProgressIndicator(
                          value: progressFraction.clamp(0.0, 1.0),
                          strokeWidth: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          color: AppColors.primaryLight,
                        ),
                      ),
                      Text(
                        '${(progressFraction * 100).round()}%',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Current course',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trackTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (lessonProgressLine != null &&
                          lessonProgressLine!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          lessonProgressLine!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EntranceExamBanner extends StatelessWidget {
  const _EntranceExamBanner({
    required this.onStart,
    required this.primary,
    required this.isDark,
  });

  final VoidCallback onStart;
  final Color primary;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    return Material(
      color: bg,
      child: InkWell(
        onTap: onStart,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Icon(Icons.school_rounded, color: primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Complete your placement exam to finish setup and unlock the rest of Quran Learning.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.primary});

  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primary,
            primary.withValues(alpha: 0.85),
            Color.lerp(primary, AppColors.primaryDark, 0.25)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _StarPatternPainter(
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Welcome to Quran Learning',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryLight.withValues(alpha: 0.95),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select a course to begin your journey',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.92),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StarPatternPainter extends CustomPainter {
  _StarPatternPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 40.0;
    for (var x = 0.0; x < size.width + step; x += step) {
      for (var y = 0.0; y < size.height + step; y += step) {
        final ox = (y ~/ step) % 2 == 0 ? 0.0 : step * 0.5;
        canvas.drawCircle(Offset(x + ox, y), 2.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StarPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.selected,
    required this.onTap,
    required this.isEnrolled,
    required this.isDark,
  });

  final _CourseOffer course;
  final bool selected;
  final VoidCallback onTap;
  final bool isEnrolled;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = selected
        ? context.primaryColor
        : (isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE8E0D5));
    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: selected ? 2 : 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: course.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(course.icon, color: course.accent, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              course.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: context.textPrimary,
                              ),
                            ),
                          ),
                          if (isEnrolled)
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: context.primaryColor.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Enrolled',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: context.primaryColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        course.subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: context.textSecondary,
                        ),
                      ),
                      if (course.linkedCulumaId != null &&
                          course.linkedCulumaId!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CulumaDetailScreen(
                                    culumaId: course.linkedCulumaId!,
                                  ),
                                ),
                              );
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: Icon(
                              Icons.library_books_outlined,
                              size: 16,
                              color: context.primaryColor,
                            ),
                            label: Text(
                              course.linkedCulumaTitle != null &&
                                      course.linkedCulumaTitle!.isNotEmpty
                                  ? 'Culuma: ${course.linkedCulumaTitle}'
                                  : 'Linked Culuma',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.primaryColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: course.isFree
                        ? AppColors.surfaceLight
                        : (isDark
                              ? AppColors.backgroundDark
                              : const Color(0xFFF0EBE3)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    course.priceLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: course.isFree
                          ? context.primaryColor
                          : context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentBottomNav extends StatelessWidget {
  const _StudentBottomNav({
    required this.currentIndex,
    required this.mutedColor,
    required this.onTap,
    this.allowedOnlyIndex,
  });

  final int currentIndex;
  final Color mutedColor;
  final ValueChanged<int> onTap;

  /// When set, only this tab index receives taps (others are dimmed).
  final int? allowedOnlyIndex;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = context.primaryColor;

    Widget item(int index, IconData icon, IconData iconActive, String label) {
      final sel = currentIndex == index;
      final blocked = allowedOnlyIndex != null && index != allowedOnlyIndex;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () {
            if (blocked) return;
            onTap(index);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: sel && !blocked
                        ? activeColor.withValues(alpha: isDark ? 0.16 : 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    sel ? iconActive : icon,
                    size: 21,
                    color: blocked
                        ? mutedColor.withValues(alpha: 0.32)
                        : (sel
                              ? activeColor
                              : mutedColor.withValues(alpha: 0.78)),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    color: blocked
                        ? mutedColor.withValues(alpha: 0.32)
                        : (sel
                              ? activeColor
                              : mutedColor.withValues(alpha: 0.78)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, safeBottom + 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceDark.withValues(alpha: 0.88)
                  : AppColors.surfaceLight.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(40),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : AppColors.dividerLight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                item(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
                item(
                  1,
                  Icons.menu_book_outlined,
                  Icons.menu_book_rounded,
                  'Courses',
                ),
                item(
                  2,
                  Icons.videocam_outlined,
                  Icons.videocam_rounded,
                  'Classes',
                ),
                item(7, Icons.live_tv_outlined, Icons.live_tv_rounded, 'Live'),
                item(
                  5,
                  Icons.chat_bubble_outline_rounded,
                  Icons.chat_bubble_rounded,
                  'Messages',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeQuickActionCard extends StatelessWidget {
  const _HomeQuickActionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
