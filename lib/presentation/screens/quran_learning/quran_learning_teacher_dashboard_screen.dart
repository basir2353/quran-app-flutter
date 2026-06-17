import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_sessions_api.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_teacher_kyc_api.dart';
import 'package:quran_app/features/quran_learning/presentation/helpers/quran_learning_profile_photo_helper.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_announcements_carousel.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_header_profile_avatar.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/teacher_create_task_sheet.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/teacher_messages_tab.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_live_stream_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/zego_call_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// Gold accent for course-level review items (matches Review Queue mockups).
const Color _kReviewQueueGold = Color(0xFFC5A048);

bool _qlReviewIsAyahSubmission(Map<String, dynamic> r) {
  final sn = r['surahNumber'];
  final n = sn is num
      ? sn.toInt()
      : (sn is int ? sn : int.tryParse(sn?.toString() ?? ''));
  return n != null && n >= 1 && n <= 114;
}

String? _qlMediaUrlFromStudentNote(String? note) {
  final s = note?.trim() ?? '';
  if (s.isEmpty) return null;
  final resolved = resolveImageUrl(s);
  if (resolved != null && resolved.isNotEmpty) return resolved;
  if (s.startsWith('http://') || s.startsWith('https://')) return s;
  return null;
}

/// Surah display name for ayah submission cards (matches Review Queue mockups).
String _qlAyahSurahTitle(Map<String, dynamic> r, List<Surah>? surahs) {
  final sn = (r['surahNumber'] as num?)?.toInt();
  if (sn == null || sn < 1 || sn > 114) {
    return r['taskTitle']?.toString() ?? 'Submission';
  }
  var name = 'Surah $sn';
  if (surahs != null) {
    for (final s in surahs) {
      if (s.id == sn) {
        name = s.nameEnglish;
        break;
      }
    }
  }
  return name;
}

/// Second line under surah title, e.g. "Ayah 5" or "Ayahs 2–5".
String _qlAyahRangeSubtitle(Map<String, dynamic> r) {
  final start = (r['startAyah'] as num?)?.toInt();
  final end = (r['endAyah'] as num?)?.toInt();
  if (start == null) return '';
  if (end != null && end != start) return 'Ayahs $start–$end';
  return 'Ayah $start';
}

int? _qlTeacherScore(Map<String, dynamic> r) {
  final v = r['teacherScore'];
  if (v is num) return v.round().clamp(1, 10);
  if (v is String) {
    final n = int.tryParse(v.trim());
    if (n != null) return n.clamp(1, 10);
  }
  return null;
}

Future<void> _openQlMediaUrl(BuildContext context, String? url) async {
  final u = url?.trim();
  if (u == null || u.isEmpty) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No recording link on this submission.')),
    );
    return;
  }
  final uri = Uri.tryParse(u);
  if (uri == null) return;
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!context.mounted) return;
  if (!ok) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Could not open the link.')));
  }
}

/// Quran Learning teacher home — layout matches product mockups; colors match app theme.
class QuranLearningTeacherDashboardScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherDashboardScreen({super.key});

  @override
  ConsumerState<QuranLearningTeacherDashboardScreen> createState() =>
      _QuranLearningTeacherDashboardScreenState();
}

class _QuranLearningTeacherDashboardScreenState
    extends ConsumerState<QuranLearningTeacherDashboardScreen> {
  int _navIndex = 0;

  Map<String, dynamic>? _dash;
  bool _dashLoading = true;
  String? _dashError;

  List<Map<String, dynamic>> _reviews = [];
  List<Map<String, dynamic>> _courseLessonReviews = [];
  List<Map<String, dynamic>> _teacherTasks = [];
  List<Map<String, dynamic>> _teacherSessions = [];
  bool _loadingReviews = false;
  bool _loadingTeacherTasks = false;
  bool _teacherSessionsLoading = false;

  /// 0 = hide, 1 = pending review, 2 = rejected, 3 = not submitted (fields exist).
  int _kycBanner = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadDashboard());
      unawaited(_loadKycBanner());
    });
  }

  Future<void> _loadKycBanner() async {
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final bundle = await fetchTeacherKycBundle(auth.dio);
      if (!mounted) return;
      final fieldsRaw = bundle['fields'];
      final n = fieldsRaw is List ? fieldsRaw.length : 0;
      if (n == 0) {
        setState(() => _kycBanner = 0);
        return;
      }
      final sub = bundle['submission'];
      final status = sub is Map ? sub['status']?.toString() : null;
      if (status == 'approved') {
        setState(() => _kycBanner = 0);
        return;
      }
      if (status == 'pending') {
        setState(() => _kycBanner = 1);
        return;
      }
      if (status == 'rejected') {
        setState(() => _kycBanner = 2);
        return;
      }
      setState(() => _kycBanner = 3);
    } catch (_) {
      if (mounted) setState(() => _kycBanner = 0);
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _dashLoading = true;
      _dashError = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final d = await fetchQuranTeacherDashboard(auth.dio);
      if (!mounted) return;
      setState(() {
        _dash = d;
        _dashLoading = false;
      });
      unawaited(_loadReviews());
      unawaited(_loadCourseLessonReviews());
      unawaited(_loadTeacherTasks());
      unawaited(_loadTeacherSessions());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dashLoading = false;
        _dashError = e.toString();
      });
    }
  }

  Future<void> _loadReviews() async {
    setState(() => _loadingReviews = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranTeacherReviews(auth.dio);
      if (!mounted) return;
      setState(() {
        _reviews = rows;
        _loadingReviews = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reviews = [];
        _loadingReviews = false;
      });
    }
  }

  Future<void> _loadCourseLessonReviews() async {
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final resp = await auth.dio.get('/api/lms/verse-submissions/review');
      final list = resp.data?['submissions'] as List?;
      if (list != null && mounted) {
        setState(() {
          _courseLessonReviews = list
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (e) {
      debugPrint('[_loadCourseLessonReviews] error: $e');
      if (mounted) setState(() => _courseLessonReviews = []);
    }
  }

  Future<void> _loadTeacherTasks() async {
    setState(() => _loadingTeacherTasks = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranTeacherTasks(auth.dio);
      if (!mounted) return;
      setState(() {
        _teacherTasks = rows;
        _loadingTeacherTasks = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _teacherTasks = [];
        _loadingTeacherTasks = false;
      });
    }
  }

  Future<void> _loadTeacherSessions() async {
    setState(() => _teacherSessionsLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchQuranTeacherSessions(auth.dio);
      if (!mounted) return;
      setState(() {
        _teacherSessions = rows;
        _teacherSessionsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _teacherSessions = [];
        _teacherSessionsLoading = false;
      });
    }
  }

  String _reviewContextLine(Map<String, dynamic> r, List<Surah>? surahs) {
    final sn = (r['surahNumber'] as num?)?.toInt();
    final start = (r['startAyah'] as num?)?.toInt();
    if (sn == null || sn < 1 || sn > 114) {
      final t = r['taskTitle']?.toString().trim();
      return (t != null && t.isNotEmpty) ? t : 'Submission';
    }
    var surahLabel = 'Surah $sn';
    if (surahs != null) {
      for (final s in surahs) {
        if (s.id == sn) {
          surahLabel = s.nameEnglish;
          break;
        }
      }
    }
    if (start != null) {
      return '$surahLabel • Ayah $start';
    }
    return surahLabel;
  }

  Future<void> _signOut() async {
    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.logout();
    await sl<QlChatNotificationService>().stop();
    ref.invalidate(quranLearningUserProvider);
    if (mounted) context.go('/quran-learning');
  }

  String _initialFromUser(Map<String, dynamic>? u) {
    final name = u?['name']?.toString().trim();
    final email = u?['email']?.toString().trim();
    final s = (name != null && name.isNotEmpty) ? name : (email ?? 'T');
    return s.isNotEmpty ? s[0].toUpperCase() : 'T';
  }

  String? _qlProfilePhotoUrl(Map<String, dynamic>? u) {
    final raw = u?['profilePhoto']?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    return resolveImageUrl(raw) ?? raw;
  }

  void _openTeacherAccountMenu(BuildContext anchor) {
    showModalBottomSheet<void>(
      context: anchor,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Change profile photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(
                    pickAndUploadQuranLearningProfilePhoto(context, ref),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('KYC details'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('/quran-learning/teacher-kyc-details');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.logout_rounded, color: AppColors.error),
                title: Text(
                  'Sign out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(_signOut());
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTeacherKycBanner(
    BuildContext context, {
    required Color primary,
  }) {
    final (String title, String subtitle) = switch (_kycBanner) {
      1 => (
        'Verification in progress',
        'Your teacher KYC is being reviewed. We will notify you when it is complete.',
      ),
      2 => (
        'Verification needs attention',
        'Your previous KYC submission was rejected. Please update your details and resubmit.',
      ),
      3 => (
        'Complete teacher verification',
        'Submit your KYC details so we can verify your teacher account.',
      ),
      _ => ('', ''),
    };
    final bg = primary.withValues(alpha: 0.12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            context.push('/quran-learning/teacher-kyc-onboarding').then((_) {
              if (mounted) unawaited(_loadKycBanner());
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, color: primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final pageBg = context.backgroundColor;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final onCard = context.textPrimary;
    final border = isDark
        ? context.dividerColor.withValues(alpha: 0.45)
        : AppColors.textPrimary.withValues(alpha: 0.12);

    final userAsync = ref.watch(quranLearningUserProvider);
    final surahs = ref.watch(surahsProvider).value;

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Column(
          children: [
            if (_kycBanner != 0)
              _buildTeacherKycBanner(context, primary: context.primaryColor),
            Expanded(
              child: userAsync.when(
                data: (u) => IndexedStack(
                  index: _navIndex,
                  children: [
                    _TeacherDashboardHome(
                      initial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      cardBg: cardBg,
                      onCard: onCard,
                      border: border,
                      isDark: isDark,
                      onQuickNav: (i) => setState(() => _navIndex = i),
                      bottomNavIndex: _navIndex,
                      dash: _dash,
                      dashLoading: _dashLoading,
                      dashError: _dashError,
                      onRefreshDashboard: _loadDashboard,
                      onOpenEarningsDetails: () =>
                          context.push('/quran-learning/teacher-earnings'),
                      reviewsPreview: _reviews.take(3).toList(),
                      reviewContextLine: (r) => _reviewContextLine(r, surahs),
                    ),
                    _TeacherReviewsTab(
                      onCard: onCard,
                      cardBg: cardBg,
                      border: border,
                      isDark: isDark,
                      reviews: _reviews,
                      courseLessonReviews: _courseLessonReviews,
                      loading: _loadingReviews,
                      onRefresh: () async {
                        await _loadReviews();
                        await _loadCourseLessonReviews();
                      },
                      surahs: surahs,
                      userInitial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      primary: context.primaryColor,
                      pendingReviewsBadge:
                          _reviews.length + _courseLessonReviews.length,
                      onReviewCompleted: () async {
                        await _loadReviews();
                        await _loadCourseLessonReviews();
                        await _loadDashboard();
                      },
                    ),
                    _TeacherTasksTab(
                      userInitial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      pendingReviewsBadge:
                          (_dash?['pendingReviews'] as num?)?.toInt() ?? 0,
                      onCard: onCard,
                      cardBg: cardBg,
                      border: border,
                      primary: context.primaryColor,
                      tasks: _teacherTasks,
                      loading: _loadingTeacherTasks,
                      teacherCourses:
                          (_dash?['teacherCourses'] as List?)
                              ?.map((e) => Map<String, dynamic>.from(e as Map))
                              .toList() ??
                          const [],
                      teacherCourseIds:
                          (_dash?['teacherCourseIds'] as List?)
                              ?.map((e) => e.toString())
                              .toList() ??
                          const [],
                      onRefresh: _loadTeacherTasks,
                      onCreated: () async {
                        await _loadTeacherTasks();
                        await _loadDashboard();
                      },
                    ),
                    _TeacherClassesTab(
                      primary: context.primaryColor,
                      onCard: onCard,
                      cardBg: cardBg,
                      border: border,
                      isDark: isDark,
                      liveStreamOnly: false,
                      myStudents:
                          (_dash?['myStudents'] as List?)
                              ?.map((e) => Map<String, dynamic>.from(e as Map))
                              .toList() ??
                          const [],
                      sessions: _teacherSessions,
                      loading: _teacherSessionsLoading,
                      onRefresh: _loadTeacherSessions,
                      userInitial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      notificationBadge:
                          (_dash?['pendingReviews'] as num?)?.toInt() ?? 0,
                      onScheduleNewClass: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                QuranLearningTeacherLiveStreamScreen(
                                  myStudents:
                                      (_dash?['myStudents'] as List?)
                                          ?.map(
                                            (e) => Map<String, dynamic>.from(
                                              e as Map,
                                            ),
                                          )
                                          .toList() ??
                                      const [],
                                ),
                          ),
                        );
                        await _loadTeacherSessions();
                        await _loadDashboard();
                      },
                      onPatchSessionBooking: (sessionId, action) async {
                        final auth = ref.read(quranLearningAuthServiceProvider);
                        await auth.ensureAuthTokenOnDio();
                        await patchQuranTeacherSessionBooking(
                          auth.dio,
                          sessionId,
                          action: action,
                        );
                        await _loadTeacherSessions();
                      },
                    ),
                    _TeacherClassesTab(
                      primary: context.primaryColor,
                      onCard: onCard,
                      cardBg: cardBg,
                      border: border,
                      isDark: isDark,
                      liveStreamOnly: true,
                      myStudents:
                          (_dash?['myStudents'] as List?)
                              ?.map((e) => Map<String, dynamic>.from(e as Map))
                              .toList() ??
                          const [],
                      sessions: _teacherSessions,
                      loading: _teacherSessionsLoading,
                      onRefresh: _loadTeacherSessions,
                      userInitial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      notificationBadge:
                          (_dash?['pendingReviews'] as num?)?.toInt() ?? 0,
                      onScheduleNewClass: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                QuranLearningTeacherLiveStreamScreen(
                                  myStudents:
                                      (_dash?['myStudents'] as List?)
                                          ?.map(
                                            (e) => Map<String, dynamic>.from(
                                              e as Map,
                                            ),
                                          )
                                          .toList() ??
                                      const [],
                                ),
                          ),
                        );
                        await _loadTeacherSessions();
                        await _loadDashboard();
                      },
                      onPatchSessionBooking: (sessionId, action) async {
                        final auth = ref.read(quranLearningAuthServiceProvider);
                        await auth.ensureAuthTokenOnDio();
                        await patchQuranTeacherSessionBooking(
                          auth.dio,
                          sessionId,
                          action: action,
                        );
                        await _loadTeacherSessions();
                      },
                    ),
                    TeacherMessagesTab(
                      key: const ValueKey<Object>('ql_teacher_messages_v2'),
                      primary: context.primaryColor,
                      onCard: onCard,
                      cardBg: cardBg,
                      border: border,
                      isDark: isDark,
                      userInitial: _initialFromUser(u),
                      profilePhotoUrl: _qlProfilePhotoUrl(u),
                      onOpenProfileMenu: () => _openTeacherAccountMenu(context),
                      notificationBadge:
                          (_dash?['pendingReviews'] as num?)?.toInt() ?? 0,
                      myStudents:
                          (_dash?['myStudents'] as List?)
                              ?.map((e) => Map<String, dynamic>.from(e as Map))
                              .toList() ??
                          const [],
                    ),
                  ],
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Text(
                    'Could not load profile',
                    style: TextStyle(color: onCard),
                  ),
                ),
              ),
            ),
            _TeacherBottomNav(
              currentIndex: _navIndex,
              onTap: (i) => setState(() => _navIndex = i),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherDashboardHome extends StatelessWidget {
  const _TeacherDashboardHome({
    required this.initial,
    required this.profilePhotoUrl,
    required this.onOpenProfileMenu,
    required this.cardBg,
    required this.onCard,
    required this.border,
    required this.isDark,
    required this.onQuickNav,
    required this.bottomNavIndex,
    required this.dash,
    required this.dashLoading,
    required this.dashError,
    required this.onRefreshDashboard,
    required this.onOpenEarningsDetails,
    required this.reviewsPreview,
    required this.reviewContextLine,
  });

  final String initial;
  final String? profilePhotoUrl;
  final VoidCallback onOpenProfileMenu;
  final Color cardBg;
  final Color onCard;
  final Color border;
  final bool isDark;
  final ValueChanged<int> onQuickNav;
  final int bottomNavIndex;
  final Map<String, dynamic>? dash;
  final bool dashLoading;
  final String? dashError;
  final Future<void> Function() onRefreshDashboard;
  final VoidCallback onOpenEarningsDetails;
  final List<Map<String, dynamic>> reviewsPreview;
  final String Function(Map<String, dynamic> r) reviewContextLine;

  @override
  Widget build(BuildContext context) {
    final primary = context.primaryColor;
    final secondary = AppColors.secondary;
    final secondarySoft = secondary.withValues(alpha: isDark ? 0.28 : 0.14);
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.12);

    final earningsMap = dash?['earnings'] is Map
        ? Map<String, dynamic>.from(dash!['earnings'] as Map)
        : null;
    final recentRaw = earningsMap?['recent'];
    final recentEnrollments = recentRaw is List
        ? recentRaw
              .map(
                (e) => e is Map
                    ? Map<String, dynamic>.from(e)
                    : <String, dynamic>{},
              )
              .where((m) => m.isNotEmpty)
              .toList()
        : <Map<String, dynamic>>[];

    final pending = (dash?['pendingReviews'] as num?)?.toInt() ?? 0;
    final active = (dash?['activeStudents'] as num?)?.toInt() ?? 0;
    final announcements =
        (dash?['announcements'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        <Map<String, dynamic>>[];
    final myStudents =
        (dash?['myStudents'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        <Map<String, dynamic>>[];
    const pointsGold = Color(0xFFC9A227);

    return RefreshIndicator(
      color: primary,
      onRefresh: onRefreshDashboard,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (dashError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  dashError!,
                  style: TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Teacher Dashboard',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: onCard,
                          letterSpacing: -0.5,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Manage your students and earnings',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: onCard.withValues(alpha: 0.6),
                          letterSpacing: 0.05,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: context.isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : AppColors.bgSubtle.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () => onQuickNav(1),
                        icon: Icon(
                          Icons.notifications_outlined,
                          color: onCard.withValues(alpha: 0.85),
                          size: 22,
                        ),
                      ),
                    ),
                    if (pending > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB85C5C),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: cardBg,
                              width: 1.5,
                            ),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            '$pending',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 6),
                QuranLearningHeaderProfileAvatar(
                  initial: initial,
                  profilePhotoUrl: profilePhotoUrl,
                  primary: primary,
                  primarySoft: primarySoft,
                  tooltip: 'Profile & settings',
                  onTap: onOpenProfileMenu,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    iconBg: secondarySoft,
                    icon: Icons.schedule_rounded,
                    iconColor: secondary,
                    value: dashLoading ? '…' : '$pending',
                    label: 'PENDING REVIEWS',
                    cardBg: cardBg,
                    border: border,
                    valueColor: onCard,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    iconBg: primarySoft,
                    icon: Icons.groups_rounded,
                    iconColor: primary,
                    value: dashLoading ? '…' : '$active',
                    label: 'ACTIVE STUDENTS',
                    cardBg: cardBg,
                    border: border,
                    valueColor: onCard,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _EarningsCard(
              monthTotal: earningsMap?['monthTotal'],
              allTimeTotal: earningsMap?['allTimeTotal'],
              currency: earningsMap?['currency']?.toString() ?? 'ETB',
              percentVsLastMonth: earningsMap?['percentVsLastMonth'] as num?,
              onViewDetails: onOpenEarningsDetails,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 50) / 2,
                  child: _QuickChip(
                    label: 'Tasks',
                    icon: Icons.assignment_turned_in_outlined,
                    selected: bottomNavIndex == 2,
                    onTap: () => onQuickNav(2),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 50) / 2,
                  child: _QuickChip(
                    label: 'Classes',
                    icon: Icons.videocam_outlined,
                    selected: bottomNavIndex == 3,
                    onTap: () => onQuickNav(3),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 50) / 2,
                  child: _QuickChip(
                    label: 'Schedule',
                    icon: Icons.calendar_month_outlined,
                    selected: false,
                    onTap: () =>
                        context.push('/quran-learning/teacher-schedule'),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - 50) / 2,
                  child: _QuickChip(
                    label: 'Live Stream',
                    icon: Icons.live_tv_rounded,
                    selected: bottomNavIndex == 4,
                    onTap: () => onQuickNav(4),
                  ),
                ),
              ],
            ),
            if (recentEnrollments.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 20,
                    color: onCard.withValues(alpha: 0.9),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Recent enrollments',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: onCard,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenEarningsDetails,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'View all',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Your share from recent paid enrollments.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: onCard.withValues(alpha: 0.55),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              ...recentEnrollments.take(2).map(
                (row) {
                  final studentName =
                      row['studentName']?.toString().trim() ?? '';
                  final courseTitle =
                      row['courseTitle']?.toString() ?? 'Course';
                  final initialChar = studentName.isNotEmpty
                      ? studentName[0].toUpperCase()
                      : '•';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: context.isDark ? 0.28 : 0.04,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  primary.withValues(alpha: 0.16),
                                  primary.withValues(alpha: 0.06),
                                ],
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: primary.withValues(alpha: 0.18),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              initialChar,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: primary,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  courseTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: onCard,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  studentName.isEmpty ? 'Student' : studentName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: onCard.withValues(alpha: 0.65),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: primary.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Text(
                              '${earningsMap?['currency']?.toString() ?? 'ETB'} '
                              '${((row['amountEtb'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: primary,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(
                  Icons.campaign_outlined,
                  size: 22,
                  color: onCard.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Announcements',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: onCard,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      context.push('/quran-learning/announcements'),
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
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            QuranLearningAnnouncementsCarousel(
              items: announcements,
              loading: dashLoading && announcements.isEmpty,
              cardBg: cardBg,
              border: border,
              onCard: onCard,
              primary: primary,
              emptyMessage: dashLoading
                  ? 'Loading announcements…'
                  : 'No announcements published yet.',
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'Action Required',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: onCard,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => onQuickNav(1),
                  child: Text(
                    'View all',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (reviewsPreview.isEmpty)
              Text(
                pending > 0
                    ? 'You have $pending submission(s) waiting in Reviews.'
                    : 'No submissions waiting for review.',
                style: TextStyle(
                  fontSize: 14,
                  color: onCard.withValues(alpha: 0.72),
                ),
              )
            else
              ...reviewsPreview.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _TeacherActionReviewCard(
                    cardBg: cardBg,
                    border: border,
                    onCard: onCard,
                    primary: primary,
                    studentName: r['studentName']?.toString() ?? 'Student',
                    photoUrl: r['studentProfilePhoto']?.toString(),
                    contextLine: reviewContextLine(r),
                    onReview: () => onQuickNav(1),
                  ),
                ),
              ),
            const SizedBox(height: 28),
            Text(
              'My Students',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: onCard,
              ),
            ),
            const SizedBox(height: 12),
            if (dashLoading && myStudents.isEmpty)
              Text(
                'Loading students…',
                style: TextStyle(
                  fontSize: 14,
                  color: onCard.withValues(alpha: 0.65),
                ),
              )
            else if (myStudents.isEmpty)
              Text(
                'No students on your courses yet. They appear after enrollment or when you assign tasks.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: onCard.withValues(alpha: 0.65),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.2 : 0.04,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < myStudents.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: border),
                      _TeacherStudentRow(
                        name: myStudents[i]['name']?.toString() ?? 'Student',
                        level: myStudents[i]['level']?.toString() ?? 'Student',
                        points: (myStudents[i]['points'] as num?)?.toInt() ?? 0,
                        photoUrl: myStudents[i]['profileImageUrl']?.toString(),
                        onCard: onCard,
                        pointsColor: pointsGold,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeacherActionReviewCard extends StatelessWidget {
  const _TeacherActionReviewCard({
    required this.cardBg,
    required this.border,
    required this.onCard,
    required this.primary,
    required this.studentName,
    required this.contextLine,
    required this.onReview,
    this.photoUrl,
  });

  final Color cardBg;
  final Color border;
  final Color onCard;
  final Color primary;
  final String studentName;
  final String contextLine;
  final VoidCallback onReview;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final primarySoft = primary.withValues(
      alpha: Theme.of(context).brightness == Brightness.dark ? 0.28 : 0.12,
    );
    final initial = studentName.isNotEmpty ? studentName[0].toUpperCase() : '?';
    final url = photoUrl?.trim();
    final hasPhoto =
        url != null &&
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onReview,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.18
                      : 0.06,
                ),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: primarySoft,
                backgroundImage: hasPhoto ? NetworkImage(url) : null,
                child: hasPhoto
                    ? null
                    : Text(
                        initial,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: primary,
                          fontSize: 18,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studentName,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: onCard,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      contextLine,
                      style: TextStyle(
                        fontSize: 13,
                        color: onCard.withValues(alpha: 0.58),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onReview,
                style: TextButton.styleFrom(
                  foregroundColor: primary,
                  backgroundColor: primarySoft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Review',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherStudentRow extends StatelessWidget {
  const _TeacherStudentRow({
    required this.name,
    required this.level,
    required this.points,
    required this.onCard,
    required this.pointsColor,
    this.photoUrl,
  });

  final String name;
  final String level;
  final int points;
  final Color onCard;
  final Color pointsColor;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final url = photoUrl?.trim();
    final hasPhoto =
        url != null &&
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'));
    final primary = context.primaryColor;
    final soft = primary.withValues(
      alpha: Theme.of(context).brightness == Brightness.dark ? 0.28 : 0.12,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: soft,
            backgroundImage: hasPhoto ? NetworkImage(url) : null,
            child: hasPhoto
                ? null
                : Text(
                    initial,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: primary,
                      fontSize: 18,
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
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: onCard,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  level,
                  style: TextStyle(
                    fontSize: 13,
                    color: onCard.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$points pts',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: pointsColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.iconBg,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.cardBg,
    required this.border,
    required this.valueColor,
  });

  final Color iconBg;
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final Color cardBg;
  final Color border;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  iconBg,
                  iconColor.withValues(alpha: isDark ? 0.18 : 0.12),
                ],
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: iconColor.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(icon, color: iconColor, size: 21),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: valueColor,
              letterSpacing: -0.8,
              height: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: valueColor.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  const _EarningsCard({
    this.monthTotal,
    this.allTimeTotal,
    this.currency = 'ETB',
    this.percentVsLastMonth,
    required this.onViewDetails,
  });

  final dynamic monthTotal;
  final dynamic allTimeTotal;
  final String currency;
  final num? percentVsLastMonth;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primary = context.primaryColor;
    final onEarnings = context.primaryCardText;
    final deep = Color.lerp(
      primary,
      AppColors.primaryDark,
      isDark ? 0.45 : 0.25,
    )!;

    final monthValue = monthTotal is num ? monthTotal.toDouble() : 0.0;
    final allTimeValue = allTimeTotal is num
        ? (allTimeTotal as num).toDouble()
        : 0.0;
    final pct = percentVsLastMonth;
    final trendUp = pct != null && pct >= 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [context.primaryCardBackground, AppColors.primaryDark]
                : [AppColors.primary, deep],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.28),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              right: -60,
              bottom: -60,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'EARNINGS',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                      color: onEarnings,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "This month's earnings",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: onEarnings.withValues(alpha: 0.86),
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  currency,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: onEarnings.withValues(alpha: 0.9),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  monthValue.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    color: onEarnings,
                                    letterSpacing: -0.8,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                            if (allTimeValue > 0) ...[
                              const SizedBox(height: 8),
                              Text(
                                'All-time total · $currency ${allTimeValue.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      onEarnings.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (pct != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.black.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      trendUp
                                          ? Icons.trending_up_rounded
                                          : Icons.trending_down_rounded,
                                      color: onEarnings,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)}% vs last month',
                                      style: TextStyle(
                                        color: onEarnings,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Text(
                                'From paid Quran Learning course enrollments.',
                                style: TextStyle(
                                  color: onEarnings.withValues(alpha: 0.85),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white.withValues(alpha: 0.28),
                                  Colors.white.withValues(alpha: 0.10),
                                ],
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Icon(
                              Icons.attach_money_rounded,
                              color: onEarnings,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _MiniBars(color: onEarnings),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    color: onEarnings.withValues(alpha: 0.18),
                    height: 1,
                  ),
                  const SizedBox(height: 6),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onViewDetails,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'View detailed earnings',
                              style: TextStyle(
                                color: onEarnings,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: onEarnings,
                              size: 18,
                            ),
                          ],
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
    );
  }
}

class _MiniBars extends StatelessWidget {
  const _MiniBars({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final heights = <double>[18, 30, 22, 38, 28, 44];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: heights.asMap().entries.map((entry) {
        final i = entry.key;
        final h = entry.value;
        final isLast = i == heights.length - 1;
        return Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Container(
            width: 7,
            height: h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: isLast ? 0.95 : 0.6),
                  color.withValues(alpha: isLast ? 0.55 : 0.25),
                ],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primary = context.primaryColor;
    final onCard = context.textPrimary;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark
        ? context.dividerColor.withValues(alpha: 0.45)
        : AppColors.goldFaint;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? primary.withValues(alpha: 0.6) : border,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? primary.withValues(alpha: 0.2)
                    : Colors.black.withValues(alpha: isDark ? 0.30 : 0.04),
                blurRadius: selected ? 18 : 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: selected
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [primary, AppColors.primaryDark],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            primary.withValues(alpha: isDark ? 0.18 : 0.12),
                            primary.withValues(alpha: isDark ? 0.08 : 0.05),
                          ],
                        ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.32),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  icon,
                  color: selected ? Colors.white : primary,
                  size: 22,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  color: onCard,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherReviewsTab extends StatelessWidget {
  const _TeacherReviewsTab({
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.isDark,
    required this.reviews,
    this.courseLessonReviews = const [],
    required this.loading,
    required this.onRefresh,
    required this.onReviewCompleted,
    required this.surahs,
    required this.userInitial,
    required this.profilePhotoUrl,
    required this.onOpenProfileMenu,
    required this.primary,
    required this.pendingReviewsBadge,
  });

  final Color onCard;
  final Color cardBg;
  final Color border;
  final bool isDark;
  final List<Map<String, dynamic>> reviews;
  final List<Map<String, dynamic>> courseLessonReviews;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onReviewCompleted;
  final List<Surah>? surahs;
  final String userInitial;
  final String? profilePhotoUrl;
  final VoidCallback onOpenProfileMenu;
  final Color primary;
  final int pendingReviewsBadge;

  static const _pendingBadgeBg = Color(0xFFE3F2FD);
  static const _pendingBadgeFg = Color(0xFF1565C0);
  static const _detailBgLight = Color(0xFFF5F5F5);

  @override
  Widget build(BuildContext context) {
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.14);
    final detailBg = isDark ? onCard.withValues(alpha: 0.06) : _detailBgLight;
    final examReviews = reviews
        .where((r) => !_qlReviewIsAyahSubmission(r))
        .toList();
    final ayahReviews = reviews.where(_qlReviewIsAyahSubmission).toList();

    if (loading && reviews.isEmpty) {
      return Center(child: CircularProgressIndicator(color: primary));
    }

    Widget sectionTitle(String title, IconData icon, Color iconColor) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 4),
        child: Row(
          children: [
            Icon(icon, size: 22, color: iconColor),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: onCard,
              ),
            ),
          ],
        ),
      );
    }

    Widget pendingChip() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _pendingBadgeBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule_rounded, size: 14, color: _pendingBadgeFg),
            const SizedBox(width: 4),
            Text(
              'Pending Review',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _pendingBadgeFg,
              ),
            ),
          ],
        ),
      );
    }

    String submittedLine(Map<String, dynamic> r) {
      final raw = r['completedAt']?.toString();
      final dt = raw != null ? DateTime.tryParse(raw) : null;
      if (dt == null) return '—';
      return DateFormat('hh:mm a').format(dt.toLocal());
    }

    Widget reviewCard({required Map<String, dynamic> r, required bool isAyah}) {
      final name = r['studentName']?.toString() ?? 'Student';
      final photoRaw = r['studentProfilePhoto']?.toString().trim();
      final photoResolved = (photoRaw != null && photoRaw.isNotEmpty)
          ? resolveImageUrl(photoRaw)
          : null;
      final hasPhoto =
          photoResolved != null &&
          photoResolved.isNotEmpty &&
          (photoResolved.startsWith('http://') ||
              photoResolved.startsWith('https://'));
      final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
      final mediaUrl = _qlMediaUrlFromStudentNote(r['studentNote']?.toString());
      final courseTitle = r['courseTitle']?.toString().trim();
      final taskTitle = r['taskTitle']?.toString().trim() ?? '';
      final courseLine = (courseTitle != null && courseTitle.isNotEmpty)
          ? courseTitle
          : taskTitle;
      final teacherScore = _qlTeacherScore(r);
      final ayahSubtitle = _qlAyahRangeSubtitle(r);

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: primarySoft,
                    backgroundImage: hasPhoto
                        ? NetworkImage(photoResolved)
                        : null,
                    child: hasPhoto
                        ? null
                        : Text(
                            initial,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: primary,
                              fontSize: 18,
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
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: onCard,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          submittedLine(r),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: onCard.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  pendingChip(),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: detailBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: isAyah
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _qlAyahSurahTitle(r, surahs),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: onCard,
                                  ),
                                ),
                                if (ayahSubtitle.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    ayahSubtitle,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: onCard.withValues(alpha: 0.55),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.mic_rounded,
                                      size: 16,
                                      color: mediaUrl != null
                                          ? primary.withValues(alpha: 0.85)
                                          : onCard.withValues(alpha: 0.35),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        mediaUrl != null
                                            ? 'Voice recording'
                                            : 'No recording linked yet',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: onCard.withValues(
                                            alpha: mediaUrl != null
                                                ? 0.6
                                                : 0.45,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: mediaUrl != null
                                ? primary.withValues(alpha: 0.2)
                                : onCard.withValues(alpha: 0.08),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () =>
                                  unawaited(_openQlMediaUrl(context, mediaUrl)),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  color: mediaUrl != null
                                      ? primary
                                      : onCard.withValues(alpha: 0.35),
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  courseLine,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: onCard,
                                  ),
                                ),
                              ),
                              if (teacherScore != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F5E9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Score: $teacherScore/10',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (taskTitle.isNotEmpty &&
                              taskTitle.toLowerCase() !=
                                  courseLine.toLowerCase()) ...[
                            const SizedBox(height: 6),
                            Text(
                              taskTitle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: onCard.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                          if (mediaUrl != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  Icons.mic_rounded,
                                  size: 16,
                                  color: _kReviewQueueGold,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Includes voice recording',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: onCard.withValues(alpha: 0.62),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () async {
                    final ok = await context.push<bool>(
                      '/quran-learning/teacher-review-submission',
                      extra: r,
                    );
                    if (ok == true && context.mounted) {
                      await onReviewCompleted();
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isAyah ? primary : _kReviewQueueGold,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    isAyah ? 'Start Review' : 'Review Exam',
                    style: const TextStyle(
                      fontSize: 16,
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Review Queue',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: onCard,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: Icon(
                        Icons.notifications_outlined,
                        color: onCard.withValues(alpha: 0.85),
                        size: 26,
                      ),
                    ),
                    if (pendingReviewsBadge > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB85C5C),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            '${pendingReviewsBadge > 99 ? '99+' : pendingReviewsBadge}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                QuranLearningHeaderProfileAvatar(
                  initial: userInitial,
                  profilePhotoUrl: profilePhotoUrl,
                  primary: primary,
                  primarySoft: primarySoft,
                  tooltip: 'Profile & settings',
                  onTap: onOpenProfileMenu,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: primary,
              onRefresh: onRefresh,
              child: reviews.isEmpty && courseLessonReviews.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.35,
                          child: Center(
                            child: Text(
                              'No submissions to review yet.',
                              style: TextStyle(
                                color: onCard.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      children: [
                        sectionTitle(
                          'Course Final Exams',
                          Icons.workspace_premium_rounded,
                          _kReviewQueueGold,
                        ),
                        if (examReviews.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Text(
                              'No course final exams pending.',
                              style: TextStyle(
                                fontSize: 14,
                                color: onCard.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        else
                          ...examReviews.map(
                            (r) => reviewCard(r: r, isAyah: false),
                          ),
                        sectionTitle(
                          'Ayah Submissions',
                          Icons.menu_book_rounded,
                          primary,
                        ),
                        if (ayahReviews.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'No ayah submissions pending.',
                              style: TextStyle(
                                fontSize: 14,
                                color: onCard.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        else
                          ...ayahReviews.map(
                            (r) => reviewCard(r: r, isAyah: true),
                          ),
                        sectionTitle(
                          'Course Lesson Recordings',
                          Icons.record_voice_over_rounded,
                          const Color(0xFF6A1B9A),
                        ),
                        if (courseLessonReviews.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'No course lesson recordings pending.',
                              style: TextStyle(
                                fontSize: 14,
                                color: onCard.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        else
                          ...courseLessonReviews.map(
                            (r) => _CourseLessonReviewCard(
                              submission: r,
                              onCard: onCard,
                              cardBg: cardBg,
                              border: border,
                              primary: primary,
                              onReviewed: onReviewCompleted,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _TeacherTaskFilter { all, pending, completed, overdue }

class _TeacherTasksTab extends ConsumerStatefulWidget {
  const _TeacherTasksTab({
    required this.userInitial,
    required this.profilePhotoUrl,
    required this.onOpenProfileMenu,
    required this.pendingReviewsBadge,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.primary,
    required this.tasks,
    required this.loading,
    required this.teacherCourses,
    required this.teacherCourseIds,
    required this.onRefresh,
    required this.onCreated,
  });

  final String userInitial;
  final String? profilePhotoUrl;
  final VoidCallback onOpenProfileMenu;
  final int pendingReviewsBadge;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final Color primary;
  final List<Map<String, dynamic>> tasks;
  final bool loading;

  /// From dashboard API: `{ id, title }` per teachable course.
  final List<Map<String, dynamic>> teacherCourses;
  final List<String> teacherCourseIds;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onCreated;

  @override
  ConsumerState<_TeacherTasksTab> createState() => _TeacherTasksTabState();
}

class _TeacherTasksTabState extends ConsumerState<_TeacherTasksTab> {
  _TeacherTaskFilter _filter = _TeacherTaskFilter.all;

  static int _assigned(Map<String, dynamic> t) =>
      (t['assignedCount'] as num?)?.toInt() ?? 0;
  static int _submitted(Map<String, dynamic> t) =>
      (t['submittedCount'] as num?)?.toInt() ?? 0;
  static int _reviewed(Map<String, dynamic> t) =>
      (t['reviewedCount'] as num?)?.toInt() ?? 0;

  bool _matchesFilter(Map<String, dynamic> t, _TeacherTaskFilter f) {
    final a = _assigned(t);
    final s = _submitted(t);
    final r = _reviewed(t);
    final overdue = t['isOverdue'] == true;
    switch (f) {
      case _TeacherTaskFilter.all:
        return true;
      case _TeacherTaskFilter.pending:
        return a > 0 || s > 0;
      case _TeacherTaskFilter.completed:
        return a == 0 && s == 0 && r > 0;
      case _TeacherTaskFilter.overdue:
        return overdue;
    }
  }

  int _countForFilter(_TeacherTaskFilter f) {
    if (f == _TeacherTaskFilter.all) return widget.tasks.length;
    return widget.tasks.where((t) => _matchesFilter(t, f)).length;
  }

  List<Map<String, dynamic>> get _filteredTasks {
    return widget.tasks.where((t) => _matchesFilter(t, _filter)).toList();
  }

  Future<void> _openCreate() async {
    final ids = widget.teacherCourseIds;
    if (ids.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No courses assigned to your email yet. Ask an admin to set you as instructor on a Quran Learning course.',
          ),
        ),
      );
      return;
    }
    await showTeacherCreateTaskSheet(
      context: context,
      primary: widget.primary,
      onCard: widget.onCard,
      cardBg: widget.cardBg,
      border: widget.border,
      teacherCourses: widget.teacherCourses,
      teacherCourseIds: widget.teacherCourseIds,
      onCreated: widget.onCreated,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primarySoft = widget.primary.withValues(alpha: isDark ? 0.28 : 0.14);
    final filtered = _filteredTasks;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreate,
        backgroundColor: widget.primary,
        child: const Icon(Icons.add),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Task Management',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: widget.onCard,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: Icon(
                        Icons.notifications_outlined,
                        color: widget.onCard.withValues(alpha: 0.85),
                        size: 26,
                      ),
                    ),
                    if (widget.pendingReviewsBadge > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB85C5C),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            '${widget.pendingReviewsBadge > 99 ? '99+' : widget.pendingReviewsBadge}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                QuranLearningHeaderProfileAvatar(
                  initial: widget.userInitial,
                  profilePhotoUrl: widget.profilePhotoUrl,
                  primary: widget.primary,
                  primarySoft: primarySoft,
                  tooltip: 'Profile & settings',
                  onTap: widget.onOpenProfileMenu,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChipQl(
                  label: 'All (${_countForFilter(_TeacherTaskFilter.all)})',
                  selected: _filter == _TeacherTaskFilter.all,
                  primary: widget.primary,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                  border: widget.border,
                  onTap: () => setState(() => _filter = _TeacherTaskFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChipQl(
                  label:
                      'Pending (${_countForFilter(_TeacherTaskFilter.pending)})',
                  selected: _filter == _TeacherTaskFilter.pending,
                  primary: widget.primary,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                  border: widget.border,
                  onTap: () =>
                      setState(() => _filter = _TeacherTaskFilter.pending),
                ),
                const SizedBox(width: 8),
                _FilterChipQl(
                  label:
                      'Completed (${_countForFilter(_TeacherTaskFilter.completed)})',
                  selected: _filter == _TeacherTaskFilter.completed,
                  primary: widget.primary,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                  border: widget.border,
                  onTap: () =>
                      setState(() => _filter = _TeacherTaskFilter.completed),
                ),
                const SizedBox(width: 8),
                _FilterChipQl(
                  label:
                      'Overdue (${_countForFilter(_TeacherTaskFilter.overdue)})',
                  selected: _filter == _TeacherTaskFilter.overdue,
                  primary: widget.primary,
                  onCard: widget.onCard,
                  cardBg: widget.cardBg,
                  border: widget.border,
                  onTap: () =>
                      setState(() => _filter = _TeacherTaskFilter.overdue),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: widget.loading && widget.tasks.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: widget.primary,
                    onRefresh: widget.onRefresh,
                    child: filtered.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.sizeOf(context).height * 0.35,
                                child: Center(
                                  child: Text(
                                    widget.tasks.isEmpty
                                        ? 'No tasks yet. Tap + to create one.'
                                        : 'No tasks in this filter.',
                                    style: TextStyle(
                                      color: widget.onCard.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
                            itemCount: filtered.length,
                            itemBuilder: (context, i) {
                              final t = filtered[i];
                              final type =
                                  t['taskType']?.toString() ?? 'custom';
                              final sn = t['surahNumber'];
                              final sa = t['startAyah'];
                              final ea = t['endAyah'];
                              final pri =
                                  (t['priority']?.toString() ?? 'normal')
                                      .toLowerCase();
                              final bits = <String>[];
                              if (sn != null) bits.add('Surah $sn');
                              if (sa != null && ea != null) {
                                bits.add('Ayahs $sa–$ea');
                              }
                              if (pri == 'high') bits.add('High priority');
                              final metaExtra = bits.isEmpty
                                  ? ''
                                  : ' · ${bits.join(' · ')}';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => context.push(
                                      '/quran-learning/teacher-task-detail',
                                      extra: Map<String, dynamic>.from(t),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: widget.cardBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: widget.border,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t['title']?.toString() ?? '',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: widget.onCard,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${t['courseTitle']?.toString() ?? ''} · $type$metaExtra',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: widget.onCard.withValues(
                                                alpha: 0.6,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${t['completionsCount'] ?? 0} students · '
                                            '${_assigned(t)} assigned · '
                                            '${_submitted(t)} submitted · '
                                            '${_reviewed(t)} reviewed',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: widget.onCard.withValues(
                                                alpha: 0.5,
                                              ),
                                            ),
                                          ),
                                          if (t['isOverdue'] == true)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 6,
                                              ),
                                              child: Text(
                                                'Overdue',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.warning,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                'View details',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: widget.primary,
                                                ),
                                              ),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: widget.primary,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TeacherClassesTab extends ConsumerStatefulWidget {
  const _TeacherClassesTab({
    required this.primary,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.isDark,
    required this.liveStreamOnly,
    required this.myStudents,
    required this.sessions,
    required this.loading,
    required this.onRefresh,
    required this.userInitial,
    required this.profilePhotoUrl,
    required this.onOpenProfileMenu,
    required this.notificationBadge,
    required this.onScheduleNewClass,
    required this.onPatchSessionBooking,
  });

  final Color primary;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final bool isDark;
  final bool liveStreamOnly;
  final List<Map<String, dynamic>> myStudents;
  final List<Map<String, dynamic>> sessions;
  final bool loading;
  final Future<void> Function() onRefresh;
  final String userInitial;
  final String? profilePhotoUrl;
  final VoidCallback onOpenProfileMenu;
  final int notificationBadge;
  final Future<void> Function() onScheduleNewClass;
  final Future<void> Function(String sessionId, String action)
  onPatchSessionBooking;

  @override
  ConsumerState<_TeacherClassesTab> createState() => _TeacherClassesTabState();
}

class _TeacherClassesTabState extends ConsumerState<_TeacherClassesTab> {
  String? _busySessionId;
  String? _joinRequestBusySessionId;

  DateTime? _parseIso(String? s) {
    if (s == null || s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  String _bookingStatus(Map<String, dynamic> s) {
    return (s['bookingStatus']?.toString().toLowerCase() ?? 'confirmed').trim();
  }

  bool _isDeclined(Map<String, dynamic> s) => _bookingStatus(s) == 'declined';

  int _durationMinutes(Map<String, dynamic> s) {
    final a = _parseIso(s['startsAt']?.toString());
    final b = _parseIso(s['endsAt']?.toString());
    if (a == null || b == null) return 0;
    return b.difference(a).inMinutes.clamp(0, 24 * 120);
  }

  List<Map<String, dynamic>> _assessmentBookings() {
    final out = widget.sessions
        .where((s) => s['kind']?.toString() == 'assessment' && !_isDeclined(s))
        .toList();
    out.sort((a, b) {
      final pa = _bookingStatus(a) == 'pending' ? 0 : 1;
      final pb = _bookingStatus(b) == 'pending' ? 0 : 1;
      if (pa != pb) return pa.compareTo(pb);
      final ax = _parseIso(a['startsAt']?.toString());
      final ay = _parseIso(b['startsAt']?.toString());
      if (ax == null || ay == null) return 0;
      return ax.compareTo(ay);
    });
    return out;
  }

  int _pendingAssessmentCount() {
    return widget.sessions
        .where(
          (s) =>
              s['kind']?.toString() == 'assessment' &&
              _bookingStatus(s) == 'pending',
        )
        .length;
  }

  List<Map<String, dynamic>> _yourClassSessions(DateTime now) {
    final out = <Map<String, dynamic>>[];
    for (final s in widget.sessions) {
      if (s['kind']?.toString() != 'class') continue;
      if (_isDeclined(s)) continue;
      final b = _parseIso(s['endsAt']?.toString());
      if (b != null && b.isAfter(now)) out.add(s);
    }
    out.sort((x, y) {
      final ax = _parseIso(x['startsAt']?.toString());
      final ay = _parseIso(y['startsAt']?.toString());
      if (ax == null || ay == null) return 0;
      return ax.compareTo(ay);
    });
    return out;
  }

  String _requestedLine(Map<String, dynamic> r) {
    final raw = r['requestedAt']?.toString() ?? r['createdAt']?.toString();
    final dt = raw != null ? DateTime.tryParse(raw) : null;
    if (dt == null) return 'Requested';
    return 'Requested ${DateFormat('M/d/yyyy').format(dt.toLocal())}';
  }

  Future<void> _openJoin(
    BuildContext context,
    Map<String, dynamic> session,
  ) async {
    final sessionId = session['id']?.toString().trim() ?? '';
    if (sessionId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session is not available yet.')),
      );
      return;
    }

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

    if (!context.mounted) return;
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
  }

  String _studentUserId(Map<String, dynamic> session) {
    for (final key in const [
      'studentUserId',
      'studentId',
      'student_id',
      'student',
      'studentUser',
    ]) {
      final raw = session[key];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      if (raw is Map<String, dynamic>) {
        final id =
            raw['id']?.toString().trim() ?? raw['_id']?.toString().trim();
        if (id != null && id.isNotEmpty) return id;
      }
    }
    return '';
  }

  Future<void> _sendJoinRequest(
    BuildContext context,
    Map<String, dynamic> session,
  ) async {
    final sid = session['id']?.toString().trim() ?? '';
    if (sid.isEmpty || _joinRequestBusySessionId != null) return;
    final studentUserId = _studentUserId(session);
    if (studentUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Student is unavailable for this session.'),
        ),
      );
      return;
    }

    setState(() => _joinRequestBusySessionId = sid);
    try {
      final chat = ref.read(qlChatServiceProvider);
      final room = await chat.getOrCreateRoom(studentUserId);
      final roomId = room['roomId']?.toString().trim() ?? '';
      if (roomId.isEmpty) {
        throw StateError('Chat room is unavailable for this student.');
      }
      final title = session['title']?.toString().trim();
      final text = (title != null && title.isNotEmpty)
          ? 'Please join the live stream now for "$title".'
          : 'Please join the live stream now.';
      await chat.sendMessage(roomId: roomId, text: text);
      ref.read(qlChatRoomsTickProvider.notifier).state++;
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join request sent to the student.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send join request: $e')),
      );
    } finally {
      if (mounted) setState(() => _joinRequestBusySessionId = null);
    }
  }

  Future<void> _patchBooking(
    BuildContext context,
    String id,
    String action,
  ) async {
    if (_busySessionId != null) return;
    setState(() => _busySessionId = id);
    try {
      await widget.onPatchSessionBooking(id, action);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not update booking: $e')));
      }
    } finally {
      if (mounted) setState(() => _busySessionId = null);
    }
  }

  Future<void> _openSessionDetail(Map<String, dynamic> s) async {
    if (widget.liveStreamOnly) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => QuranLearningTeacherLiveStreamScreen(
            myStudents: widget.myStudents,
            initialSession: Map<String, dynamic>.from(s),
          ),
        ),
      );
      if (mounted) await widget.onRefresh();
      return;
    }
    final r = await context.push<bool>(
      '/quran-learning/teacher-live-session',
      extra: Map<String, dynamic>.from(s),
    );
    if (r == true && mounted) await widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.primary;
    final onCard = widget.onCard;
    final cardBg = widget.cardBg;
    final border = widget.border;
    final isDark = widget.isDark;
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.14);
    final detailBg = isDark
        ? onCard.withValues(alpha: 0.06)
        : const Color(0xFFF5F5F5);
    const bookingOrange = Color(0xFFE65100);
    const bookingOrangeLight = Color(0xFFFFE0B2);
    const confirmedGreenBg = Color(0xFFC8E6C9);
    const confirmedGreenFg = Color(0xFF1B5E20);
    const scheduledBlue = Color(0xFF1565C0);

    final now = DateTime.now();
    final assessments = _assessmentBookings();
    final pendingAssessCount = _pendingAssessmentCount();
    final classSessions = _yourClassSessions(now);
    final dateFmt = DateFormat('EEE, MMM d, h:mm a');

    Widget statusBadge(String status) {
      final u = status.toUpperCase();
      if (u == 'PENDING') {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bookingOrangeLight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'PENDING',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: bookingOrange,
            ),
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: confirmedGreenBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'CONFIRMED',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: confirmedGreenFg,
          ),
        ),
      );
    }

    Widget assessmentCard(Map<String, dynamic> s) {
      final name = s['studentName']?.toString().trim() ?? 'Student';
      final photoRaw = s['studentProfilePhoto']?.toString().trim();
      final resolved = (photoRaw != null && photoRaw.isNotEmpty)
          ? resolveImageUrl(photoRaw)
          : null;
      final hasPhoto =
          resolved != null &&
          resolved.isNotEmpty &&
          (resolved.startsWith('http://') || resolved.startsWith('https://'));
      final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
      final st = _bookingStatus(s);
      final isPending = st == 'pending';
      final start = _parseIso(s['startsAt']?.toString());
      final mins = _durationMinutes(s);
      final desc = s['description']?.toString().trim() ?? '';
      final timeLine = start != null
          ? '${dateFmt.format(start.toLocal())}${mins > 0 ? ' ($mins min)' : ''}'
          : '—';
      final sid = s['id']?.toString() ?? '';
      final busy = _busySessionId == sid;

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => unawaited(_openSessionDetail(s)),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: primarySoft,
                        backgroundImage: hasPhoto
                            ? NetworkImage(resolved)
                            : null,
                        child: hasPhoto
                            ? null
                            : Text(
                                initial,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: primary,
                                  fontSize: 18,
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
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: onCard,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _requestedLine(s),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: onCard.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      statusBadge(st),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: detailBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 18,
                              color: onCard.withValues(alpha: 0.45),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                timeLine,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: onCard.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (desc.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            desc,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              fontStyle: FontStyle.italic,
                              color: onCard.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isPending) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => unawaited(
                                    _patchBooking(context, sid, 'decline'),
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: onCard.withValues(alpha: 0.75),
                              side: BorderSide(color: border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Decline',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: busy
                                ? null
                                : () => unawaited(
                                    _patchBooking(context, sid, 'confirm'),
                                  ),
                            style: FilledButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: busy
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.check_rounded, size: 20),
                            label: const Text(
                              'Confirm',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget classSessionCard(Map<String, dynamic> s) {
      final start = _parseIso(s['startsAt']?.toString());
      final mins = _durationMinutes(s);
      final stu = s['studentName']?.toString().trim() ?? '';
      final photoRaw = s['studentProfilePhoto']?.toString().trim();
      final resolved = (photoRaw != null && photoRaw.isNotEmpty)
          ? resolveImageUrl(photoRaw)
          : null;
      final hasPhoto =
          resolved != null &&
          resolved.isNotEmpty &&
          (resolved.startsWith('http://') || resolved.startsWith('https://'));
      final initial = stu.isNotEmpty ? stu[0].toUpperCase() : '?';
      final sid = s['id']?.toString().trim() ?? '';
      final joinReqBusy = _joinRequestBusySessionId == sid;

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => unawaited(_openSessionDetail(s)),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 6),
                              decoration: const BoxDecoration(
                                color: scheduledBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'SCHEDULED',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: scheduledBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: primary.withValues(alpha: 0.15),
                        shape: const CircleBorder(),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.videocam_rounded,
                            color: primary,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s['title']?.toString() ?? 'Class',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: onCard,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: onCard.withValues(alpha: 0.45),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          start != null
                              ? '${dateFmt.format(start.toLocal())}${mins > 0 ? ' ($mins min)' : ''}'
                              : '—',
                          style: TextStyle(
                            fontSize: 13,
                            color: onCard.withValues(alpha: 0.62),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: primarySoft,
                            backgroundImage: hasPhoto
                                ? NetworkImage(resolved)
                                : null,
                            child: hasPhoto
                                ? null
                                : Text(
                                    initial,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                          ),
                          if (stu.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 120,
                              child: Text(
                                stu,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: onCard.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: joinReqBusy
                                ? null
                                : () => unawaited(
                                    _sendJoinRequest(
                                      context,
                                      Map<String, dynamic>.from(s),
                                    ),
                                  ),
                            style: TextButton.styleFrom(
                              backgroundColor: primary.withValues(alpha: 0.08),
                              foregroundColor: primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: joinReqBusy
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 16),
                            label: const Text(
                              'Request Join',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => unawaited(
                              _openJoin(context, Map<String, dynamic>.from(s)),
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: primary.withValues(alpha: 0.12),
                              foregroundColor: primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Start Session',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.liveStreamOnly ? 'Live Stream' : 'Online Classes',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: onCard,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Schedule & availability',
                  onPressed: () =>
                      context.push('/quran-learning/teacher-schedule'),
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    color: widget.primary,
                  ),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: Icon(
                        Icons.notifications_outlined,
                        color: onCard.withValues(alpha: 0.85),
                        size: 26,
                      ),
                    ),
                    if (widget.notificationBadge > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB85C5C),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            '${widget.notificationBadge > 99 ? '99+' : widget.notificationBadge}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                QuranLearningHeaderProfileAvatar(
                  initial: widget.userInitial,
                  profilePhotoUrl: widget.profilePhotoUrl,
                  primary: primary,
                  primarySoft: primarySoft,
                  tooltip: 'Profile & settings',
                  onTap: widget.onOpenProfileMenu,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: primary,
              onRefresh: widget.onRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => unawaited(widget.onScheduleNewClass()),
                      style: FilledButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        widget.liveStreamOnly
                            ? Icons.live_tv_rounded
                            : Icons.add_rounded,
                        size: 22,
                      ),
                      label: Text(
                        widget.liveStreamOnly
                            ? 'Open Live Class'
                            : 'Schedule New Class',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (widget.loading && widget.sessions.isEmpty)
                    SizedBox(
                      height: 160,
                      child: Center(
                        child: CircularProgressIndicator(color: primary),
                      ),
                    ),
                  if (!(widget.loading && widget.sessions.isEmpty)) ...[
                    if (!widget.liveStreamOnly) ...[
                      Row(
                        children: [
                          Text(
                            'Assessment Bookings',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: onCard,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (pendingAssessCount > 0)
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: bookingOrangeLight,
                              child: Text(
                                '$pendingAssessCount',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: bookingOrange,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (assessments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'No assessment bookings.',
                            style: TextStyle(
                              fontSize: 14,
                              color: onCard.withValues(alpha: 0.55),
                            ),
                          ),
                        )
                      else
                        ...assessments.map(assessmentCard),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      widget.liveStreamOnly
                          ? 'Your Live Sessions'
                          : 'Your Sessions',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: onCard,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (classSessions.isEmpty)
                      Text(
                        widget.liveStreamOnly
                            ? 'No live sessions available.'
                            : 'No upcoming sessions.',
                        style: TextStyle(
                          fontSize: 14,
                          color: onCard.withValues(alpha: 0.55),
                        ),
                      )
                    else
                      ...classSessions.map(classSessionCard),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipQl extends StatelessWidget {
  const _FilterChipQl({
    required this.label,
    required this.selected,
    required this.primary,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color primary;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? primary : cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? primary : border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: selected
                  ? (Theme.of(context).brightness == Brightness.dark
                        ? AppColors.primaryDark
                        : Colors.white)
                  : onCard.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeacherBottomNav extends StatelessWidget {
  const _TeacherBottomNav({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final inactive = context.textSecondary.withValues(alpha: 0.72);
    final primary = context.primaryColor;

    Widget item(int i, IconData icon, String label) {
      final sel = currentIndex == i;
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: () => onTap(i),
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
                      color: sel
                          ? primary.withValues(alpha: isDark ? 0.16 : 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      icon,
                      size: 21,
                      color: sel ? primary : inactive,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: label.length > 8 ? 9.2 : 10,
                      fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      color: sel ? primary : inactive,
                    ),
                  ),
                ],
              ),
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
                item(0, Icons.home_rounded, 'Dashboard'),
                item(1, Icons.notifications_none_rounded, 'Reviews'),
                item(2, Icons.assignment_turned_in_outlined, 'Tasks'),
                item(3, Icons.videocam_outlined, 'Classes'),
                item(4, Icons.live_tv_rounded, 'Live'),
                item(5, Icons.chat_bubble_outline_rounded, 'Messages'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Course Lesson Verse Review Card ────────────────────────────────

class _CourseLessonReviewCard extends ConsumerStatefulWidget {
  const _CourseLessonReviewCard({
    required this.submission,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.primary,
    required this.onReviewed,
  });
  final Map<String, dynamic> submission;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final Color primary;
  final Future<void> Function() onReviewed;

  @override
  ConsumerState<_CourseLessonReviewCard> createState() =>
      _CourseLessonReviewCardState();
}

class _CourseLessonReviewCardState
    extends ConsumerState<_CourseLessonReviewCard> {
  bool _submitting = false;
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _s => widget.submission;

  String get _verseKey => _s['verseKey']?.toString() ?? '';
  String get _audioUrl => _s['audioUrl']?.toString() ?? '';
  String get _lessonTitle =>
      (_s['lesson'] as Map?)?['title']?.toString() ?? 'Lesson';
  String get _courseTitle =>
      ((_s['lesson'] as Map?)?['course'] as Map?)?['title']?.toString() ?? '';
  String get _studentName => _s['studentName']?.toString() ?? '';

  Future<void> _playAudio() async {
    if (_audioUrl.isEmpty) return;
    if (_playing) {
      await _player.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    try {
      await _player.setUrl(_audioUrl);
      _player.play();
      _player.playerStateStream.listen((s) {
        if (s.processingState == ProcessingState.completed && mounted) {
          setState(() => _playing = false);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _submitReview(String status) async {
    setState(() => _submitting = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await auth.dio.patch(
        '/api/lms/verse-submissions/${_s['id']}/review',
        data: {'status': status},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reviewed as ${status.replaceAll('_', ' ')}')),
        );
      }
      await widget.onReviewed();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF6A1B9A).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.record_voice_over_rounded,
                  size: 18,
                  color: Color(0xFF6A1B9A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verse $_verseKey',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: widget.onCard,
                      ),
                    ),
                    if (_studentName.isNotEmpty)
                      Text(
                        _studentName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: widget.onCard.withValues(alpha: 0.8),
                        ),
                      ),
                    if (_courseTitle.isNotEmpty)
                      Text(
                        '$_courseTitle — $_lessonTitle',
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.onCard.withValues(alpha: 0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Pending',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1565C0),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Audio player
          if (_audioUrl.isNotEmpty)
            GestureDetector(
              onTap: _playAudio,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F8E9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      color: const Color(0xFF15803D),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _playing ? 'Stop Recording' : 'Play Student Recording',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),

          // Review buttons
          if (_submitting)
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _submitReview('approved'),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _submitReview('needs_repetition'),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Repeat'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFE65100)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 44,
                  child: IconButton(
                    onPressed: () => _submitReview('rejected'),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.red.withValues(alpha: 0.1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
