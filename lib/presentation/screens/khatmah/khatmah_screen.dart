import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/domain/entities/khatmah.dart';
import 'package:quran_app/presentation/providers/khatmah_providers.dart';
import 'package:quran_app/presentation/providers/quran_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class KhatmahScreen extends ConsumerWidget {
  const KhatmahScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final khatmahAsync = ref.watch(khatmahNotifierProvider);

    return khatmahAsync.when(
      data: (khatmah) {
        if (khatmah != null && khatmah.isActive) {
          return _KhatmahDashboard(khatmah: khatmah);
        }
        return const _KhatmahLanding();
      },
      loading: () => Scaffold(
        backgroundColor: context.backgroundColor,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (_, _) => const _KhatmahLanding(),
    );
  }
}

class _KhatmahLanding extends ConsumerWidget {
  const _KhatmahLanding();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const _KhatmahHeader(title: 'Khatmah'),
            Expanded(
              child: ResponsiveBody(
                padding: EdgeInsets.fromLTRB(
                  context.responsive.horizontalPadding,
                  12,
                  context.responsive.horizontalPadding,
                  32,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: _softKhatmahDecoration(
                        gradient: Theme.of(context).brightness == Brightness.dark
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [AppColors.surfaceDark, AppColors.backgroundDark2],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [AppColors.bgSubtle, AppColors.softGoldFaint],
                              ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Icon(
                              Icons.auto_stories_rounded,
                              color: AppColors.primary,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Start Your Khatmah Journey',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              color: context.textPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Create a reading plan to complete the Quran at your own pace. Track your progress and stay consistent with daily reminders.',
                            style: TextStyle(
                              fontSize: 15,
                              color: context.textSecondary,
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    _FeatureRow(
                      icon: Icons.calendar_today_rounded,
                      title: 'Flexible Duration',
                      subtitle: 'Choose 7 days to 1 year',
                      color: context.primaryColor,
                    ),
                    const SizedBox(height: 12),
                    _FeatureRow(
                      icon: Icons.trending_up_rounded,
                      title: 'Progress Tracking',
                      subtitle: 'See your daily achievements',
                      color: context.primaryColor,
                    ),
                    const SizedBox(height: 12),
                    _FeatureRow(
                      icon: Icons.notifications_rounded,
                      title: 'Daily Reminders',
                      subtitle: 'Stay on track with notifications',
                      color: context.primaryColor,
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: () => context.push('/khatmah/setup'),
                        icon: const Icon(Icons.person_rounded),
                        label: const Text(
                          'Individual Khatmah',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ],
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

class _KhatmahHeader extends StatelessWidget {
  const _KhatmahHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new_rounded,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: context.textPrimary,
              ),
            ),
          ),
          action ?? const SizedBox(width: 44),
        ],
      ),
    );
  }
}

BoxDecoration _softKhatmahDecoration({
  LinearGradient? gradient,
  Color? color,
  double radius = 22,
}) {
  return BoxDecoration(
    color: gradient == null ? color ?? AppColors.bgSurface : null,
    gradient: gradient,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: AppColors.goldFaint),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.055),
        blurRadius: 24,
        offset: const Offset(0, 10),
        spreadRadius: -10,
      ),
    ],
  );
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _softKhatmahDecoration(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: context.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KhatmahDashboard extends ConsumerWidget {
  final Khatmah khatmah;

  const _KhatmahDashboard({required this.khatmah});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _KhatmahHeader(
              title: 'Khatmah',
              action: IconButtonWithEffect(
                onTap: () => _showScheduleDialog(context),
                icon: Icons.info_outline_rounded,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildProgressCard(context),
                    const SizedBox(height: 16),
                    _buildStatusCard(context),
                    const SizedBox(height: 16),
                    _buildTodayReadingCard(context, ref),
                  ],
                ),
              ),
            ),
            _buildBottomActions(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressCard(BuildContext context) {
    final progress = khatmah.overallProgress;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _softKhatmahDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.surfaceDark, AppColors.backgroundDark2],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.bgSubtle, AppColors.softGoldFaint],
              ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Overall Progress',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              Text(
                '${progress.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress / 100,
              minHeight: 10,
              backgroundColor: isDark
                  ? AppColors.dividerDark
                  : Colors.white.withValues(alpha: 0.65),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _ProgressStat(value: '${khatmah.dayNumber}', label: 'Day'),
              _ProgressStat(value: '${khatmah.daysLeft}', label: 'Days Left'),
              _ProgressStat(
                value: '${khatmah.currentJuz}',
                label: 'Current Juz',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context) {
    final isOnTrack = khatmah.isOnTrack;
    final daysLeft = khatmah.daysLeft;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _softKhatmahDecoration(
        color: isOnTrack
            ? Colors.green.withValues(alpha: 0.1)
            : Colors.orange.withValues(alpha: 0.1),
      ),
      child: Row(
        children: [
          Icon(
            isOnTrack ? Icons.check_circle : Icons.warning_rounded,
            color: isOnTrack ? Colors.green : Colors.orange,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Days due: $daysLeft',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOnTrack
                      ? "You're on track! Keep up the good work"
                      : "You're a bit behind. Try to catch up today!",
                  style: TextStyle(fontSize: 13, color: context.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayReadingCard(BuildContext context, WidgetRef ref) {
    final startPage = khatmah.todayStartPage;
    final endPage = khatmah.todayEndPage;
    final todayPages = khatmah.todayPagesTarget;

    final startPageAyahs = ref.watch(ayahsByPageProvider(startPage));
    final endPageAyahs = ref.watch(ayahsByPageProvider(endPage));

    String startSurahName = '';
    String endSurahName = '';

    startPageAyahs.whenData((ayahs) {
      if (ayahs.isNotEmpty) {
        final surahId = ayahs.first.surahId;
        ref.watch(surahProvider(surahId)).whenData((s) {
          startSurahName = s.nameEnglish;
        });
      }
    });

    endPageAyahs.whenData((ayahs) {
      if (ayahs.isNotEmpty) {
        final surahId = ayahs.first.surahId;
        ref.watch(surahProvider(surahId)).whenData((s) {
          endSurahName = s.nameEnglish;
        });
      }
    });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _softKhatmahDecoration(),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Today's Reading",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: context.primaryColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '$todayPages Pages',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PageInfo(
                icon: Icons.play_arrow_rounded,
                label: 'Start',
                page: 'Page $startPage',
                surahName: startSurahName,
                color: context.primaryColor,
              ),
              Container(
                width: 1,
                height: 60,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                color: context.dividerColor,
              ),
              _PageInfo(
                icon: Icons.stop_rounded,
                label: 'End',
                page: 'Page $endPage',
                surahName: endSurahName,
                color: context.primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: context.dividerColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () => context.push('/khatmah/reader'),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text(
                'Start Reading',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showScheduleDialog(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.primaryColor,
                    side: BorderSide(color: context.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('View Schedule'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showCancelDialog(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showScheduleDialog(BuildContext context) {
    final dateFormat = DateFormat('d/M/yyyy');

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: context.surfaceColor,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Reading Schedule',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _ScheduleRow(
                label: 'Duration',
                value: '${khatmah.durationDays} days',
              ),
              _ScheduleRow(
                label: 'Pages per day',
                value: '${khatmah.pagesPerDay}',
              ),
              _ScheduleRow(label: 'Pages', value: '${Khatmah.totalPages}'),
              _ScheduleRow(
                label: 'Start date',
                value: dateFormat.format(khatmah.startDate),
              ),
              _ScheduleRow(
                label: 'Expected end',
                value: dateFormat.format(khatmah.expectedEndDate),
              ),
              if (khatmah.reminderTimes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Reminder Times',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: khatmah.reminderTimes.map((t) {
                    return Chip(
                      label: Text(t),
                      backgroundColor: context.primaryColor.withValues(
                        alpha: 0.1,
                      ),
                      side: BorderSide.none,
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showCancelDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Cancel Khatmah?'),
          content: const Text(
            'Are you sure you want to cancel your current Khatmah plan? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('No, Keep It'),
            ),
            TextButton(
              onPressed: () {
                ref.read(khatmahNotifierProvider.notifier).cancel();
                Navigator.pop(ctx);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Yes, Cancel'),
            ),
          ],
        );
      },
    );
  }
}

class _ProgressStat extends StatelessWidget {
  final String value;
  final String label;

  const _ProgressStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: context.textSecondary),
        ),
      ],
    );
  }
}

class _PageInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String page;
  final String surahName;
  final Color color;

  const _PageInfo({
    required this.icon,
    required this.label,
    required this.page,
    required this.surahName,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: context.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          page,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: context.textPrimary,
          ),
        ),
        if (surahName.isNotEmpty)
          Text(
            surahName,
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
      ],
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  final String label;
  final String value;

  const _ScheduleRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 15, color: context.textSecondary),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
