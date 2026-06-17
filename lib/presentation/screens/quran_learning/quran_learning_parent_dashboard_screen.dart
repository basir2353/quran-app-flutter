import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/ql_chat_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/surah.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_announcements_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_parent_child_summary_provider.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_parent_notifications_provider.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_announcements_carousel.dart';
import 'package:quran_app/presentation/screens/quran_learning/ql_chat_conversations_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_parent_task_detail_screen.dart';

/// Parent home after Quran Learning login — shows linked student from `/api/user/me`.
class QuranLearningParentDashboardScreen extends ConsumerStatefulWidget {
  const QuranLearningParentDashboardScreen({super.key});

  @override
  ConsumerState<QuranLearningParentDashboardScreen> createState() =>
      _QuranLearningParentDashboardScreenState();
}

class _QuranLearningParentDashboardScreenState
    extends ConsumerState<QuranLearningParentDashboardScreen> {
  int _navIndex = 0;
  int _selectedChildIndex = 0;

  List<Map<String, dynamic>> _homeAnnouncements = [];
  bool _homeAnnouncementsLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadParentHomeAnnouncements());
    });
  }

  Future<void> _loadParentHomeAnnouncements() async {
    if (!mounted) return;
    setState(() => _homeAnnouncementsLoading = true);
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final rows = await fetchAnnouncementsMobile(auth.dio);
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

  List<Map<String, dynamic>> _linkedStudentsFromUser(Map<String, dynamic>? u) {
    if (u == null) return [];
    final raw = u['linkedStudents'];
    if (raw is List) {
      final out = <Map<String, dynamic>>[];
      for (final e in raw) {
        if (e is Map) {
          out.add(Map<String, dynamic>.from(e));
        }
      }
      if (out.isNotEmpty) return out;
    }
    final one = u['linkedStudent'];
    if (one is Map) {
      return [Map<String, dynamic>.from(one)];
    }
    return [];
  }

  Future<void> _signOut() async {
    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.logout();
    await sl<QlChatNotificationService>().stop();
    ref.invalidate(quranLearningUserProvider);
    if (mounted) context.go('/quran-learning');
  }

  Future<void> _showLinkChildDialog() async {
    final studentId = await showDialog<String>(
      context: context,
      builder: (ctx) => const _ParentLinkStudentDialog(),
    );
    if (studentId == null || !mounted) return;

    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final alreadyLinked = await auth.linkParentStudent(studentId);
      ref.invalidate(quranLearningUserProvider);
      final u = await ref.read(quranLearningUserProvider.future);
      final linked = _linkedStudentsFromUser(u);
      if (!mounted) return;
      setState(() {
        _selectedChildIndex = linked.isEmpty ? 0 : linked.length - 1;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            alreadyLinked
                ? 'That student is already linked to your account.'
                : 'Child linked successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      var msg = 'Could not link student. Try again.';
      if (e is DioException && e.response?.data is Map) {
        final err = (e.response!.data as Map)['error'];
        if (err != null) msg = err.toString();
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  String _parentFirstName(Map<String, dynamic>? u) {
    final raw = u?['name']?.toString().trim();
    if (raw != null && raw.isNotEmpty) {
      return raw.split(RegExp(r'\s+')).first;
    }
    final email = u?['email']?.toString() ?? 'Parent';
    final local = email.split('@').first;
    return local.isNotEmpty ? local : 'Parent';
  }

  String _initialFromUser(Map<String, dynamic>? u) {
    final name = u?['name']?.toString().trim();
    final email = u?['email']?.toString().trim();
    final s = (name != null && name.isNotEmpty) ? name : (email ?? 'P');
    return s.isNotEmpty ? s[0].toUpperCase() : 'P';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final pageBg = isDark ? context.backgroundColor : AppColors.bgBase;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final onCard = context.textPrimary;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final primary = context.primaryColor;

    final userAsync = ref.watch(quranLearningUserProvider);

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: userAsync.when(
                data: (u) {
                  final linked = _linkedStudentsFromUser(u);
                  final safeIdx = linked.isEmpty
                      ? 0
                      : _selectedChildIndex.clamp(0, linked.length - 1);
                  if (_selectedChildIndex != safeIdx) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() => _selectedChildIndex = safeIdx);
                      }
                    });
                  }
                  final childUserId = linked.isEmpty
                      ? ''
                      : (linked[safeIdx]['userId']?.toString().trim() ?? '');
                  void openParentTaskDetail(Map<String, dynamic> task) {
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuranLearningParentTaskDetailScreen(
                          childUserId: childUserId,
                          task: task,
                          studentDisplayName: linked.isEmpty
                              ? null
                              : _ParentHomeTab.displayName(linked[safeIdx]),
                        ),
                      ),
                    );
                  }

                  final summaryAsync = childUserId.isEmpty
                      ? const AsyncValue<QuranLearningParentChildSummary>.data(
                          QuranLearningParentChildSummary.empty,
                        )
                      : ref.watch(
                          quranLearningParentChildSummaryProvider(childUserId),
                        );
                  final surahsAsync = ref.watch(surahsProvider);
                  Future<void> reloadChildSummary() async {
                    if (childUserId.isEmpty) return;
                    ref.invalidate(
                      quranLearningParentChildSummaryProvider(childUserId),
                    );
                    await ref.read(
                      quranLearningParentChildSummaryProvider(
                        childUserId,
                      ).future,
                    );
                  }

                  return IndexedStack(
                    index: _navIndex,
                    children: [
                      _ParentHomeTab(
                        key: ValueKey<String>(u?['id']?.toString() ?? 'me'),
                        parentFirstName: _parentFirstName(u),
                        parentInitial: _initialFromUser(u),
                        linkedStudents: linked,
                        selectedChildIndex: safeIdx,
                        selectedChildUserId: childUserId,
                        onChildSelected: (i) =>
                            setState(() => _selectedChildIndex = i),
                        onAddChild: _showLinkChildDialog,
                        childSummaryAsync: summaryAsync,
                        surahsAsync: surahsAsync,
                        onRefreshChildSummary: () async {
                          await reloadChildSummary();
                          if (mounted) await _loadParentHomeAnnouncements();
                        },
                        onViewAllSurahProgress: () =>
                            setState(() => _navIndex = 1),
                        onOpenTaskDetail: childUserId.isEmpty
                            ? null
                            : openParentTaskDetail,
                        homeAnnouncements: _homeAnnouncements,
                        homeAnnouncementsLoading: _homeAnnouncementsLoading,
                        cardBg: cardBg,
                        onCard: onCard,
                        border: border,
                        isDark: isDark,
                        primary: primary,
                        onSignOut: _signOut,
                      ),
                      _ParentProgressTab(
                        parentInitial: _initialFromUser(u),
                        linkedStudents: linked,
                        selectedChildIndex: safeIdx,
                        selectedChildUserId: childUserId,
                        onChildSelected: (i) =>
                            setState(() => _selectedChildIndex = i),
                        onAddChild: _showLinkChildDialog,
                        childSummaryAsync: summaryAsync,
                        surahsAsync: surahsAsync,
                        onRefreshChildSummary: reloadChildSummary,
                        onOpenTaskDetail: childUserId.isEmpty
                            ? null
                            : openParentTaskDetail,
                        cardBg: cardBg,
                        onCard: onCard,
                        border: border,
                        isDark: isDark,
                        primary: primary,
                        onSignOut: _signOut,
                      ),
                      const QlChatConversationsScreen(embedded: true),
                      _ParentAlertsTab(
                        parentInitial: _initialFromUser(u),
                        linkedStudents: linked,
                        selectedChildIndex: safeIdx,
                        onChildSelected: (i) =>
                            setState(() => _selectedChildIndex = i),
                        onAddChild: _showLinkChildDialog,
                        cardBg: cardBg,
                        onCard: onCard,
                        border: border,
                        isDark: isDark,
                        primary: primary,
                        onSignOut: _signOut,
                      ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Text(
                    'Could not load profile',
                    style: TextStyle(color: onCard),
                  ),
                ),
              ),
            ),
            _ParentBottomNav(
              currentIndex: _navIndex,
              onTap: (i) => setState(() => _navIndex = i),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParentHomeTab extends StatelessWidget {
  const _ParentHomeTab({
    super.key,
    required this.parentFirstName,
    required this.parentInitial,
    required this.linkedStudents,
    required this.selectedChildIndex,
    required this.selectedChildUserId,
    required this.onChildSelected,
    required this.onAddChild,
    required this.childSummaryAsync,
    required this.surahsAsync,
    required this.onRefreshChildSummary,
    required this.onViewAllSurahProgress,
    this.onOpenTaskDetail,
    required this.homeAnnouncements,
    required this.homeAnnouncementsLoading,
    required this.cardBg,
    required this.onCard,
    required this.border,
    required this.isDark,
    required this.primary,
    required this.onSignOut,
  });

  final String parentFirstName;
  final String parentInitial;
  final List<Map<String, dynamic>> linkedStudents;
  final int selectedChildIndex;
  final String selectedChildUserId;
  final ValueChanged<int> onChildSelected;
  final VoidCallback onAddChild;
  final AsyncValue<QuranLearningParentChildSummary> childSummaryAsync;
  final AsyncValue<List<Surah>> surahsAsync;
  final Future<void> Function() onRefreshChildSummary;
  final VoidCallback onViewAllSurahProgress;
  final void Function(Map<String, dynamic> task)? onOpenTaskDetail;
  final List<Map<String, dynamic>> homeAnnouncements;
  final bool homeAnnouncementsLoading;
  final Color cardBg;
  final Color onCard;
  final Color border;
  final bool isDark;
  final Color primary;
  final VoidCallback onSignOut;

  static String displayName(Map<String, dynamic> ls) {
    final n = ls['displayName']?.toString().trim();
    if (n != null && n.isNotEmpty) return n;
    final e = ls['email']?.toString().trim();
    if (e != null && e.isNotEmpty) return e.split('@').first;
    return 'Student';
  }

  static String initialForStudent(Map<String, dynamic> ls) {
    final n = displayName(ls);
    return n.isNotEmpty ? n[0].toUpperCase() : '?';
  }

  String _progressSubtitle() {
    final list = linkedStudents;
    if (list.isEmpty) {
      return 'Link a student to see their progress here.';
    }
    final idx = selectedChildIndex.clamp(0, list.length - 1);
    return "Here is ${displayName(list[idx])}'s progress";
  }

  @override
  Widget build(BuildContext context) {
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.12);
    final onHero = context.primaryCardText;
    final deep = Color.lerp(
      primary,
      AppColors.primaryDark,
      isDark ? 0.45 : 0.2,
    )!;
    final selectedPublicId =
        linkedStudents.isNotEmpty && selectedChildIndex < linkedStudents.length
        ? linkedStudents[selectedChildIndex]['studentPublicId']
              ?.toString()
              .trim()
        : null;
    final studentIdLine =
        (selectedPublicId != null && selectedPublicId.isNotEmpty)
        ? selectedPublicId
        : '—';

    Widget heroStatsAndSurah() {
      return childSummaryAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Could not load this student’s assignments.\n$err',
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: onCard.withValues(alpha: 0.75),
            ),
          ),
        ),
        data: (summary) => surahsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Could not load surah metadata from the local Quran database.',
              style: TextStyle(
                fontSize: 13,
                color: onCard.withValues(alpha: 0.75),
              ),
            ),
          ),
          data: (surahs) {
            final rows = _parentSurahProgressFromTasks(summary.tasks, surahs);
            final frac = _parentHeroProgressFraction(summary.tasks, rows);
            final pctLabel = '${(frac * 100).round()}%';
            final level = _parentLevelLabelFromFraction(frac);
            final pts = _parentQlDisplayPointsFromTasks(
              summary.studentCoinBalance,
              summary.tasks,
            );
            final certLabel = summary.certificateCount == 0
                ? 'None yet'
                : '${summary.certificateCount} earned';
            final focus = _parentFocusMemorizationLine(summary.tasks, surahs);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                context.primaryCardBackground,
                                AppColors.primaryDark,
                              ]
                            : [AppColors.primary, deep],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: CustomPaint(
                      painter: _StarPatternPainter(
                        color: onHero.withValues(alpha: 0.08),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assalamu Alaikum, $parentFirstName',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: onHero,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _progressSubtitle(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: onHero.withValues(alpha: 0.9),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 88,
                                  height: 88,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SizedBox(
                                        width: 88,
                                        height: 88,
                                        child: CircularProgressIndicator(
                                          value: frac.clamp(0.0, 1.0),
                                          strokeWidth: 7,
                                          backgroundColor: onHero.withValues(
                                            alpha: 0.2,
                                          ),
                                          color: AppColors.favoriteColor,
                                          strokeCap: StrokeCap.round,
                                        ),
                                      ),
                                      Text(
                                        pctLabel,
                                        style: TextStyle(
                                          color: onHero,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 17,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Overall Progress',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: onHero.withValues(alpha: 0.85),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        level,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: onHero,
                                        ),
                                      ),
                                    ],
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
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _ParentStatCard(
                        icon: Icons.star_rounded,
                        iconBg: primarySoft,
                        iconColor: primary,
                        label: 'Total Points',
                        value: '$pts',
                        cardBg: cardBg,
                        border: border,
                        valueColor: onCard,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ParentStatCard(
                        icon: Icons.workspace_premium_rounded,
                        iconBg: AppColors.favoriteColor.withValues(alpha: 0.2),
                        iconColor: AppColors.favoriteColor,
                        label: 'Certificates',
                        value: certLabel,
                        cardBg: cardBg,
                        border: border,
                        valueColor: onCard,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'Current Surah',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: onCard,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onViewAllSurahProgress,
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
                const SizedBox(height: 10),
                Builder(
                  builder: (ctx) {
                    final canOpen =
                        focus?.task != null &&
                        onOpenTaskDetail != null &&
                        selectedChildUserId.isNotEmpty;
                    Widget inner = Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.menu_book_rounded,
                              color: primary,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  focus?.title ?? '—',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: onCard,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  focus?.subtitle ??
                                      'No active memorization assignment from the teacher.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: onCard.withValues(alpha: 0.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: primarySoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              focus?.badgeLabel ?? '—',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (canOpen) {
                      final task = focus!.task;
                      inner = Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onOpenTaskDetail!(task),
                          child: inner,
                        ),
                      );
                    }
                    return inner;
                  },
                ),
              ],
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      color: primary,
      onRefresh: onRefreshChildSummary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Parent Dashboard',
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
                        child: const Text(
                          '6',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  offset: const Offset(0, 40),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: primarySoft,
                    child: Text(
                      parentInitial,
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  onSelected: (v) {
                    if (v == 'signout') onSignOut();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'signout',
                      child: Text('Sign out'),
                    ),
                  ],
                ),
              ],
            ),
            if (linkedStudents.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Child:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: onCard.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < linkedStudents.length; i++)
                            _ParentSingleChildChip(
                              name: _ParentHomeTab.displayName(
                                linkedStudents[i],
                              ),
                              initial: _ParentHomeTab.initialForStudent(
                                linkedStudents[i],
                              ),
                              selected: i == selectedChildIndex,
                              primary: primary,
                              border: border,
                              cardBg: cardBg,
                              isDark: isDark,
                              onCard: onCard,
                              primarySoft: primarySoft,
                              onTap: () => onChildSelected(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Link another child',
                    onPressed: onAddChild,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: primary,
                      size: 28,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Student ID: $studentIdLine',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: onCard.withValues(alpha: 0.5),
                ),
              ),
            ],
            if (linkedStudents.isEmpty) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Child:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: onCard.withValues(alpha: 0.85),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Link a child',
                    onPressed: onAddChild,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: primary,
                      size: 28,
                    ),
                  ),
                ],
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
                  'No student is linked yet. Tap + to enter your child\'s Student ID, add one during parent sign-up, or ask an administrator to link your child.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: onCard.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
            if (linkedStudents.isNotEmpty) ...[
              const SizedBox(height: 20),
              heroStatsAndSurah(),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Icon(Icons.campaign_outlined, size: 22, color: primary),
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
              items: homeAnnouncements,
              loading: homeAnnouncementsLoading,
              cardBg: cardBg,
              border: border,
              onCard: onCard,
              primary: primary,
              emptyMessage:
                  'No announcements yet. Your center publishes these from the admin portal.',
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared child pill for Home and Progress tabs.
class _ParentSingleChildChip extends StatelessWidget {
  const _ParentSingleChildChip({
    required this.name,
    required this.initial,
    required this.selected,
    required this.primary,
    required this.border,
    required this.cardBg,
    required this.isDark,
    required this.onCard,
    required this.primarySoft,
    required this.onTap,
  });

  final String name;
  final String initial;
  final bool selected;
  final Color primary;
  final Color border;
  final Color cardBg;
  final bool isDark;
  final Color onCard;
  final Color primarySoft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final chipBg = selected
        ? primary
        : (isDark ? cardBg : const Color(0xFFECE8E2));
    final chipBorder = selected ? primary : border;
    final labelColor = selected ? Colors.white : onCard;
    final avatarBg = selected
        ? Colors.white.withValues(alpha: 0.28)
        : primarySoft;
    final initialColor = selected ? Colors.white : primary;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: chipBorder, width: selected ? 2 : 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: avatarBg,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: initialColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 148),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: labelColor,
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

enum _ParentAyahChipKind { completed, inProgress, notStarted }

class _ParentSurahProgressItem {
  const _ParentSurahProgressItem({
    required this.number,
    required this.nameEn,
    required this.nameAr,
    required this.totalAyahs,
    required this.completedAyahs,
    required this.ayahStatuses,
    required this.expanded,
  });

  final int number;
  final String nameEn;
  final String nameAr;
  final int totalAyahs;
  final int completedAyahs;
  final List<_ParentAyahChipKind> ayahStatuses;
  final bool expanded;
}

class _ParentFocusMemorizationLine {
  const _ParentFocusMemorizationLine({
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.task,
  });

  final String title;
  final String subtitle;
  final String badgeLabel;
  final Map<String, dynamic> task;
}

int? _parentParsePositiveInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim());
}

int _parentQlDisplayPointsFromTasks(
  int coin,
  List<Map<String, dynamic>> tasks,
) {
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
  return coin + taskPts;
}

double _parentHeroProgressFraction(
  List<Map<String, dynamic>> tasks,
  List<_ParentSurahProgressItem> surahRows,
) {
  if (surahRows.isNotEmpty) {
    var n = 0;
    var d = 0;
    for (final r in surahRows) {
      n += r.completedAyahs;
      d += r.totalAyahs;
    }
    if (d > 0) return (n / d).clamp(0.0, 1.0);
  }
  if (tasks.isEmpty) return 0;
  final reviewed = tasks
      .where((t) => (t['status']?.toString().toLowerCase() == 'reviewed'))
      .length;
  return (reviewed / tasks.length).clamp(0.0, 1.0);
}

String _parentLevelLabelFromFraction(double f) {
  if (f >= 0.85) return 'Advanced';
  if (f >= 0.45) return 'Intermediate';
  return 'Beginner Level';
}

bool _parentTaskCoversAyah(Map<String, dynamic> t, int ayah, int total) {
  var start = _parentParsePositiveInt(t['startAyah']) ?? 1;
  var end = _parentParsePositiveInt(t['endAyah']) ?? total;
  if (start < 1) start = 1;
  if (end > total) end = total;
  if (end < start) end = start;
  return ayah >= start && ayah <= end;
}

List<_ParentSurahProgressItem> _parentSurahProgressFromTasks(
  List<Map<String, dynamic>> tasks,
  List<Surah> surahs,
) {
  final byId = {for (final s in surahs) s.id: s};
  final surahNums = <int>{};
  for (final t in tasks) {
    final typ = (t['taskType']?.toString() ?? '').toLowerCase();
    if (typ != 'memorize' && typ != 'recitation') continue;
    final sn = _parentParsePositiveInt(t['surahNumber']);
    if (sn != null && sn >= 1 && sn <= 114) surahNums.add(sn);
  }
  final sorted = surahNums.toList()..sort();
  if (sorted.isEmpty) return [];

  final rows = <_ParentSurahProgressItem>[];
  for (final num in sorted) {
    final surah = byId[num];
    if (surah == null) continue;
    final total = surah.ayahCount;
    if (total < 1) continue;
    final tasksHere = tasks.where((t) {
      final typ = (t['taskType']?.toString() ?? '').toLowerCase();
      if (typ != 'memorize' && typ != 'recitation') return false;
      return _parentParsePositiveInt(t['surahNumber']) == num;
    }).toList();

    final statuses = List<_ParentAyahChipKind>.generate(total, (ayahIdx) {
      final ayah = ayahIdx + 1;
      var best = _ParentAyahChipKind.notStarted;
      for (final t in tasksHere) {
        if (!_parentTaskCoversAyah(t, ayah, total)) continue;
        final st = (t['status']?.toString() ?? '').toLowerCase();
        if (st == 'reviewed') {
          best = _ParentAyahChipKind.completed;
        } else if ((st == 'submitted' || st == 'assigned') &&
            best != _ParentAyahChipKind.completed) {
          best = _ParentAyahChipKind.inProgress;
        }
      }
      return best;
    });

    final completedCount = statuses
        .where((s) => s == _ParentAyahChipKind.completed)
        .length;

    rows.add(
      _ParentSurahProgressItem(
        number: num,
        nameEn: surah.nameEnglish,
        nameAr: surah.nameArabic,
        totalAyahs: total,
        completedAyahs: completedCount,
        ayahStatuses: statuses,
        expanded: false,
      ),
    );
  }

  var fi = rows.indexWhere(
    (r) => r.ayahStatuses.any((s) => s != _ParentAyahChipKind.notStarted),
  );
  if (fi < 0) fi = 0;
  return [
    for (var i = 0; i < rows.length; i++)
      _ParentSurahProgressItem(
        number: rows[i].number,
        nameEn: rows[i].nameEn,
        nameAr: rows[i].nameAr,
        totalAyahs: rows[i].totalAyahs,
        completedAyahs: rows[i].completedAyahs,
        ayahStatuses: rows[i].ayahStatuses,
        expanded:
            i == fi &&
            rows[i].ayahStatuses.any(
              (s) => s != _ParentAyahChipKind.notStarted,
            ),
      ),
  ];
}

_ParentFocusMemorizationLine? _parentFocusMemorizationLine(
  List<Map<String, dynamic>> tasks,
  List<Surah> surahs,
) {
  Map<String, dynamic>? best;
  DateTime? bestAt;
  for (final t in tasks) {
    if ((t['taskType']?.toString().toLowerCase() ?? '') != 'memorize') continue;
    if (t['surahNumber'] == null) continue;
    final st = (t['status']?.toString().toLowerCase() ?? '');
    if (st != 'assigned' && st != 'submitted') continue;
    final ca = DateTime.tryParse(t['createdAt']?.toString() ?? '');
    if (ca != null && (bestAt == null || ca.isAfter(bestAt))) {
      bestAt = ca;
      best = t;
    }
  }
  if (best == null) return null;
  final sn = _parentParsePositiveInt(best['surahNumber']);
  if (sn == null) return null;
  Surah? found;
  for (final s in surahs) {
    if (s.id == sn) {
      found = s;
      break;
    }
  }
  if (found == null) return null;
  final start = _parentParsePositiveInt(best['startAyah']) ?? 1;
  var end = _parentParsePositiveInt(best['endAyah']) ?? found.ayahCount;
  if (end > found.ayahCount) end = found.ayahCount;
  if (start > end) return null;
  final st = (best['status']?.toString().toLowerCase() ?? '');
  final badge = st == 'submitted' ? 'Awaiting review' : 'In Progress';
  return _ParentFocusMemorizationLine(
    title: found.nameEnglish,
    subtitle: 'Ayahs $start–$end of ${found.ayahCount}',
    badgeLabel: badge,
    task: best,
  );
}

/// Picks one memorize task for a surah for parent detail (active first, then reviewed).
Map<String, dynamic>? _parentPickTaskForSurahDetail(
  int surahNumber,
  List<Map<String, dynamic>> tasks,
) {
  final candidates = <Map<String, dynamic>>[];
  for (final t in tasks) {
    if ((t['taskType']?.toString().toLowerCase() ?? '') != 'memorize') continue;
    if (_parentParsePositiveInt(t['surahNumber']) != surahNumber) continue;
    candidates.add(t);
  }
  if (candidates.isEmpty) return null;

  int score(Map<String, dynamic> t) {
    final st = (t['status']?.toString().toLowerCase() ?? '');
    if (st == 'assigned' || st == 'submitted') return 2;
    if (st == 'reviewed') return 1;
    return 0;
  }

  candidates.sort((a, b) {
    final cs = score(b).compareTo(score(a));
    if (cs != 0) return cs;
    final da =
        DateTime.tryParse(a['createdAt']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final db =
        DateTime.tryParse(b['createdAt']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return db.compareTo(da);
  });
  return candidates.first;
}

class _ParentProgressTab extends StatelessWidget {
  const _ParentProgressTab({
    required this.parentInitial,
    required this.linkedStudents,
    required this.selectedChildIndex,
    required this.selectedChildUserId,
    required this.onChildSelected,
    required this.onAddChild,
    required this.childSummaryAsync,
    required this.surahsAsync,
    required this.onRefreshChildSummary,
    this.onOpenTaskDetail,
    required this.cardBg,
    required this.onCard,
    required this.border,
    required this.isDark,
    required this.primary,
    required this.onSignOut,
  });

  final String parentInitial;
  final List<Map<String, dynamic>> linkedStudents;
  final int selectedChildIndex;
  final String selectedChildUserId;
  final ValueChanged<int> onChildSelected;
  final VoidCallback onAddChild;
  final AsyncValue<QuranLearningParentChildSummary> childSummaryAsync;
  final AsyncValue<List<Surah>> surahsAsync;
  final Future<void> Function() onRefreshChildSummary;
  final void Function(Map<String, dynamic> task)? onOpenTaskDetail;
  final Color cardBg;
  final Color onCard;
  final Color border;
  final bool isDark;
  final Color primary;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.12);
    final idx = linkedStudents.isEmpty
        ? 0
        : selectedChildIndex.clamp(0, linkedStudents.length - 1);
    final child = linkedStudents.isEmpty ? null : linkedStudents[idx];
    final titleChild = child == null
        ? 'Progress'
        : "${_ParentHomeTab.displayName(child)}'s Progress";

    return RefreshIndicator(
      color: primary,
      onRefresh: onRefreshChildSummary,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          titleChild,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: onCard,
                            letterSpacing: -0.4,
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
                              child: const Text(
                                '6',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      PopupMenuButton<String>(
                        offset: const Offset(0, 40),
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: primarySoft,
                          child: Text(
                            parentInitial,
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        onSelected: (v) {
                          if (v == 'signout') onSignOut();
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'signout',
                            child: Text('Sign out'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (linkedStudents.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 22,
                          color: onCard.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (var i = 0; i < linkedStudents.length; i++)
                                  _ParentSingleChildChip(
                                    name: _ParentHomeTab.displayName(
                                      linkedStudents[i],
                                    ),
                                    initial: _ParentHomeTab.initialForStudent(
                                      linkedStudents[i],
                                    ),
                                    selected: i == selectedChildIndex,
                                    primary: primary,
                                    border: border,
                                    cardBg: cardBg,
                                    isDark: isDark,
                                    onCard: onCard,
                                    primarySoft: primarySoft,
                                    onTap: () => onChildSelected(i),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Link another child',
                          onPressed: onAddChild,
                          icon: Icon(
                            Icons.add_circle_outline_rounded,
                            color: primary,
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (linkedStudents.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Link a child',
                        onPressed: onAddChild,
                        icon: Icon(
                          Icons.add_circle_outline_rounded,
                          color: primary,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tap + and enter your child\'s Student ID to view memorization progress here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: onCard.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            childSummaryAsync.when(
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
              error: (err, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Could not load this student’s assignments.\n$err',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: onCard.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
              ),
              data: (summary) => surahsAsync.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
                error: (err, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Could not load surah metadata from the local Quran database.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: onCard.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ),
                ),
                data: (surahs) {
                  final rows = _parentSurahProgressFromTasks(
                    summary.tasks,
                    surahs,
                  );
                  if (rows.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No memorization assignments yet for this student. When the teacher assigns surahs, progress will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: onCard.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = rows[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index < rows.length - 1 ? 12 : 0,
                          ),
                          child: _ParentSurahProgressCard(
                            item: item,
                            primary: primary,
                            border: border,
                            cardBg: cardBg,
                            onCard: onCard,
                            isDark: isDark,
                            onTap: selectedChildUserId.isEmpty
                                ? null
                                : () {
                                    final task = _parentPickTaskForSurahDetail(
                                      item.number,
                                      summary.tasks,
                                    );
                                    if (task == null) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'No assignment found for this surah.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    onOpenTaskDetail?.call(task);
                                  },
                          ),
                        );
                      }, childCount: rows.length),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ParentSurahProgressCard extends StatelessWidget {
  const _ParentSurahProgressCard({
    required this.item,
    required this.primary,
    required this.border,
    required this.cardBg,
    required this.onCard,
    required this.isDark,
    this.onTap,
  });

  final _ParentSurahProgressItem item;
  final Color primary;
  final Color border;
  final Color cardBg;
  final Color onCard;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final numberBg = primary.withValues(alpha: isDark ? 0.22 : 0.14);
    final frac = item.totalAyahs == 0
        ? 0.0
        : (item.completedAyahs / item.totalAyahs).clamp(0.0, 1.0);

    Widget inner = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: numberBg,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${item.number}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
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
                      item.nameEn,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: onCard,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.totalAyahs} Ayahs',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: onCard.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                item.nameAr,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: primary,
                  height: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              backgroundColor: onCard.withValues(alpha: 0.08),
              color: primary,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${item.completedAyahs}/${item.totalAyahs}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: onCard.withValues(alpha: 0.55),
              ),
            ),
          ),
          if (item.expanded && item.ayahStatuses.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Recent Ayahs',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: onCard.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.hardEdge,
                itemCount: item.ayahStatuses.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  return _ParentAyahStatusCell(
                    ayahNumber: i + 1,
                    kind: item.ayahStatuses[i],
                    primary: primary,
                    onCard: onCard,
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap != null) {
      inner = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: inner,
        ),
      );
    }
    return inner;
  }
}

class _ParentAyahStatusCell extends StatelessWidget {
  const _ParentAyahStatusCell({
    required this.ayahNumber,
    required this.kind,
    required this.primary,
    required this.onCard,
  });

  final int ayahNumber;
  final _ParentAyahChipKind kind;
  final Color primary;
  final Color onCard;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color iconColor, IconData? icon) = switch (kind) {
      _ParentAyahChipKind.completed => (
        primary.withValues(alpha: 0.18),
        primary,
        Icons.check_rounded,
      ),
      _ParentAyahChipKind.inProgress => (
        const Color(0xFFFFF4D6),
        const Color(0xFFD98A00),
        Icons.schedule_rounded,
      ),
      _ParentAyahChipKind.notStarted => (
        onCard.withValues(alpha: 0.08),
        onCard.withValues(alpha: 0.35),
        null,
      ),
    };

    return SizedBox(
      width: 44,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  '$ayahNumber',
                  maxLines: 1,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: kind == _ParentAyahChipKind.notStarted
                        ? onCard.withValues(alpha: 0.45)
                        : onCard.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Icon(
            icon ?? Icons.circle,
            size: kind == _ParentAyahChipKind.notStarted ? 6 : 16,
            color: iconColor,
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
    final rnd = math.Random(42);
    for (var i = 0; i < 18; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height * 0.55;
      final r = 3.0 + rnd.nextDouble() * 5;
      _drawStar(canvas, Offset(x, y), r, color);
    }
  }

  void _drawStar(Canvas canvas, Offset c, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 5; i++) {
      final a = (i * 4 * math.pi / 5) - math.pi / 2;
      final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ParentStatCard extends StatelessWidget {
  const _ParentStatCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.cardBg,
    required this.border,
    required this.valueColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final Color cardBg;
  final Color border;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _QlNotifStyle {
  const _QlNotifStyle({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.highlightBorder,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color? highlightBorder;
}

_QlNotifStyle _parentQlNotifStyle(String type, Color primary) {
  final greenH = primary.withValues(alpha: 0.55);
  const redH = Color(0xFFE57373);
  var tail = type.toLowerCase().trim();
  if (tail.startsWith('quran_learning_')) {
    tail = tail.substring('quran_learning_'.length);
  }
  switch (tail) {
    case 'child_new_assignment':
      return _QlNotifStyle(
        icon: Icons.assignment_rounded,
        iconBg: primary.withValues(alpha: 0.14),
        iconColor: primary,
      );
    case 'child_submitted':
      return _QlNotifStyle(
        icon: Icons.upload_file_rounded,
        iconBg: const Color(0xFFE8F5E9),
        iconColor: const Color(0xFF2E7D32),
      );
    case 'child_reviewed':
      return _QlNotifStyle(
        icon: Icons.fact_check_rounded,
        iconBg: const Color(0xFFE3F2FD),
        iconColor: const Color(0xFF1565C0),
      );
    case 'child_level_up':
      return _QlNotifStyle(
        icon: Icons.trending_up_rounded,
        iconBg: const Color(0xFFFFF8E1),
        iconColor: const Color(0xFFF57F17),
        highlightBorder: greenH,
      );
    case 'success':
      return _QlNotifStyle(
        icon: Icons.check_circle_outline_rounded,
        iconBg: primary.withValues(alpha: 0.14),
        iconColor: primary,
      );
    case 'warning':
      return _QlNotifStyle(
        icon: Icons.notifications_active_rounded,
        iconBg: const Color(0xFFFFF8E1),
        iconColor: const Color(0xFFF9A825),
        highlightBorder: greenH,
      );
    case 'danger':
      return _QlNotifStyle(
        icon: Icons.schedule_rounded,
        iconBg: const Color(0xFFFFEBEE),
        iconColor: const Color(0xFFC62828),
        highlightBorder: redH,
      );
    case 'info':
    default:
      return _QlNotifStyle(
        icon: Icons.campaign_outlined,
        iconBg: const Color(0xFFE3F2FD),
        iconColor: const Color(0xFF1976D2),
        highlightBorder: greenH,
      );
  }
}

String _parentFormatNotifDate(DateTime d) => '${d.month}/${d.day}/${d.year}';

class _ParentNotificationCard extends StatelessWidget {
  const _ParentNotificationCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.date,
    required this.body,
    required this.cardBg,
    required this.onCard,
    required this.border,
    required this.highlightBorder,
    this.onTap,
    this.unread = false,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String date;
  final String body;
  final Color cardBg;
  final Color onCard;
  final Color border;
  final Color? highlightBorder;
  final VoidCallback? onTap;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final edge = highlightBorder ?? border;
    final card = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: edge,
          width: highlightBorder != null ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: unread
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: onCard,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: onCard.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: onCard.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: card,
      ),
    );
  }
}

class _ParentAlertsTab extends ConsumerStatefulWidget {
  const _ParentAlertsTab({
    required this.parentInitial,
    required this.linkedStudents,
    required this.selectedChildIndex,
    required this.onChildSelected,
    required this.onAddChild,
    required this.cardBg,
    required this.onCard,
    required this.border,
    required this.isDark,
    required this.primary,
    required this.onSignOut,
  });

  final String parentInitial;
  final List<Map<String, dynamic>> linkedStudents;
  final int selectedChildIndex;
  final ValueChanged<int> onChildSelected;
  final VoidCallback onAddChild;
  final Color cardBg;
  final Color onCard;
  final Color border;
  final bool isDark;
  final Color primary;
  final VoidCallback onSignOut;

  @override
  ConsumerState<_ParentAlertsTab> createState() => _ParentAlertsTabState();
}

class _ParentAlertsTabState extends ConsumerState<_ParentAlertsTab> {
  Future<void> _reloadNotifications() async {
    ref.invalidate(quranLearningParentNotificationsProvider);
    await ref.read(quranLearningParentNotificationsProvider.future);
  }

  Future<void> _markOneRead(QuranLearningParentNotification n) async {
    if (n.isRead) return;
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await auth.markParentQlNotificationRead(n.id);
      ref.invalidate(quranLearningParentNotificationsProvider);
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      await auth.markAllParentQlNotificationsRead();
      ref.invalidate(quranLearningParentNotificationsProvider);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final primarySoft = widget.primary.withValues(
      alpha: widget.isDark ? 0.28 : 0.12,
    );
    final notifAsync = ref.watch(quranLearningParentNotificationsProvider);

    return ColoredBox(
      color: widget.isDark ? context.backgroundColor : AppColors.bgBase,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Notifications',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: widget.onCard,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                notifAsync.when(
                  data: (state) {
                    final n = state.unreadCount;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          onPressed: n > 0 ? _markAllRead : null,
                          icon: Icon(
                            Icons.notifications_outlined,
                            color: widget.onCard.withValues(alpha: 0.85),
                            size: 26,
                          ),
                        ),
                        if (n > 0)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB85C5C),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                n > 99 ? '99+' : '$n',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                  loading: () => IconButton(
                    onPressed: null,
                    icon: Icon(
                      Icons.notifications_outlined,
                      color: widget.onCard.withValues(alpha: 0.85),
                      size: 26,
                    ),
                  ),
                  error: (_, _) => IconButton(
                    onPressed: null,
                    icon: Icon(
                      Icons.notifications_outlined,
                      color: widget.onCard.withValues(alpha: 0.85),
                      size: 26,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  offset: const Offset(0, 40),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: primarySoft,
                    child: Text(
                      widget.parentInitial,
                      style: TextStyle(
                        color: widget.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  onSelected: (v) async {
                    if (v == 'signout') {
                      widget.onSignOut();
                    } else if (v == 'read_all') {
                      await _markAllRead();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'read_all',
                      child: Text('Mark all as read'),
                    ),
                    const PopupMenuItem(
                      value: 'signout',
                      child: Text('Sign out'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (widget.linkedStudents.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    Icons.people_outline_rounded,
                    size: 22,
                    color: widget.onCard.withValues(alpha: 0.75),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Child:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: widget.onCard.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.linkedStudents.length; i++)
                            _ParentSingleChildChip(
                              name: _ParentHomeTab.displayName(
                                widget.linkedStudents[i],
                              ),
                              initial: _ParentHomeTab.initialForStudent(
                                widget.linkedStudents[i],
                              ),
                              selected: i == widget.selectedChildIndex,
                              primary: widget.primary,
                              border: widget.border,
                              cardBg: widget.cardBg,
                              isDark: widget.isDark,
                              onCard: widget.onCard,
                              primarySoft: primarySoft,
                              onTap: () => widget.onChildSelected(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Link another child',
                    onPressed: widget.onAddChild,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: widget.primary,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Expanded(
            child: RefreshIndicator(
              color: widget.primary,
              onRefresh: _reloadNotifications,
              child: notifAsync.when(
                loading: () => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 120),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(
                      'Could not load notifications.\n$err',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: widget.onCard.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
                data: (state) {
                  if (state.items.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                      children: [
                        Text(
                          'No alerts yet. You’ll see updates here when your child gets a new assignment, submits work, receives teacher feedback, levels up in memorization progress, or when your school sends a message from the admin portal (Quran Learning → Parent app alerts).',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: widget.onCard.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    children: [
                      for (final n in state.items)
                        Builder(
                          builder: (context) {
                            final s = _parentQlNotifStyle(
                              n.type,
                              widget.primary,
                            );
                            return _ParentNotificationCard(
                              icon: s.icon,
                              iconBg: s.iconBg,
                              iconColor: s.iconColor,
                              title: n.title,
                              date: _parentFormatNotifDate(n.createdAt),
                              body: n.body,
                              cardBg: widget.cardBg,
                              onCard: widget.onCard,
                              border: widget.border,
                              highlightBorder: s.highlightBorder,
                              unread: !n.isRead,
                              onTap: () => _markOneRead(n),
                            );
                          },
                        ),
                    ],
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

class _ParentBottomNav extends StatelessWidget {
  const _ParentBottomNav({required this.currentIndex, required this.onTap});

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
                      fontSize: 10,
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
                item(0, Icons.home_rounded, 'Home'),
                item(1, Icons.show_chart_rounded, 'Progress'),
                item(2, Icons.chat_bubble_outline_rounded, 'Messages'),
                item(3, Icons.notifications_none_rounded, 'Alerts'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Owns [TextEditingController] so it is disposed only after the dialog route
/// has torn down (avoids disposing while [TextField] still listens).
class _ParentLinkStudentDialog extends StatefulWidget {
  const _ParentLinkStudentDialog();

  @override
  State<_ParentLinkStudentDialog> createState() =>
      _ParentLinkStudentDialogState();
}

class _ParentLinkStudentDialogState extends State<_ParentLinkStudentDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.72);
    return AlertDialog(
      title: const Text('Link a child'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enter the 6-character Student ID from your child\'s profile (admin portal or app). Full User ID or Registration ID still work if needed.',
            style: TextStyle(fontSize: 13, height: 1.35, color: muted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              hintText: 'e.g. K7P2M9',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.characters,
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final t = _controller.text.trim();
            if (t.isEmpty) return;
            Navigator.pop(context, t);
          },
          child: const Text('Link'),
        ),
      ],
    );
  }
}
