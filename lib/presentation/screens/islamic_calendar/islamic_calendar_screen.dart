import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

class IslamicCalendarScreen extends ConsumerStatefulWidget {
  const IslamicCalendarScreen({super.key});

  @override
  ConsumerState<IslamicCalendarScreen> createState() =>
      _IslamicCalendarScreenState();
}

class _IslamicCalendarScreenState extends ConsumerState<IslamicCalendarScreen> {
  late HijriCalendar _currentMonth;
  late int _displayYear;
  late int _displayMonth;

  @override
  void initState() {
    super.initState();
    final now = HijriCalendar.now();
    _currentMonth = HijriCalendar.now();
    _displayYear = now.hYear;
    _displayMonth = now.hMonth;
  }

  void _goPrevMonth() {
    setState(() {
      if (_displayMonth == 1) {
        _displayMonth = 12;
        _displayYear--;
      } else {
        _displayMonth--;
      }
      _currentMonth = HijriCalendar()
        ..hYear = _displayYear
        ..hMonth = _displayMonth
        ..hDay = 1;
      if (!_currentMonth.isValid()) {
        _currentMonth.hDay = 1;
      }
    });
  }

  void _goNextMonth() {
    setState(() {
      if (_displayMonth == 12) {
        _displayMonth = 1;
        _displayYear++;
      } else {
        _displayMonth++;
      }
      _currentMonth = HijriCalendar()
        ..hYear = _displayYear
        ..hMonth = _displayMonth
        ..hDay = 1;
      if (!_currentMonth.isValid()) {
        _currentMonth.hDay = 1;
      }
    });
  }

  void _goToToday() {
    setState(() {
      final now = HijriCalendar.now();
      _displayYear = now.hYear;
      _displayMonth = now.hMonth;
      _currentMonth = HijriCalendar.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final today = HijriCalendar.now();
    final arabicFont = ref.watch(arabicFontProvider);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, r),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    _buildTodayCard(context, r, today, arabicFont),
                    const SizedBox(height: 24),
                    _buildMonthNavigator(context, r),
                    const SizedBox(height: 16),
                    _buildMonthGrid(context, r, arabicFont),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Responsive r) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new,
          ),
          Text(
            'Islamic Calendar',
            style: TextStyle(
              fontSize: r.sp(18),
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildTodayCard(
    BuildContext context,
    Responsive r,
    HijriCalendar today,
    String arabicFont,
  ) {
    final gregorian = DateTime.now();
    final gregorianStr =
        '${_monthName(gregorian.month)} ${gregorian.day}, ${gregorian.year}';
    final hijriFull = today.fullDate();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primaryLight.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            'Today',
            style: TextStyle(
              fontSize: r.sp(12),
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hijriFull,
            style: TextStyle(
              fontSize: r.sp(20),
              fontWeight: FontWeight.w700,
              fontFamily: AppTextStyles.resolveArabicFontFamily(arabicFont),
              color: context.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            gregorianStr,
            style: TextStyle(fontSize: r.sp(14), color: context.textSecondary),
          ),
        ],
      ),
    );
  }

  String _monthName(int month) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month - 1];
  }

  Widget _buildMonthNavigator(BuildContext context, Responsive r) {
    final gFirst = HijriCalendar().hijriToGregorian(
      _displayYear,
      _displayMonth,
      1,
    );
    final monthName = HijriCalendar.fromDate(gFirst).getLongMonthName();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.dividerColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: _goPrevMonth,
            icon: Icons.chevron_left_rounded,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  monthName,
                  style: TextStyle(
                    fontSize: r.sp(16),
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                Text(
                  '$_displayYear AH',
                  style: TextStyle(
                    fontSize: r.sp(12),
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButtonWithEffect(
            onTap: _goNextMonth,
            icon: Icons.chevron_right_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildMonthGrid(
    BuildContext context,
    Responsive r,
    String arabicFont,
  ) {
    final len = HijriCalendar().getDaysInMonth(_displayYear, _displayMonth);
    final today = HijriCalendar.now();
    final firstGregorianDay = HijriCalendar().hijriToGregorian(
      _displayYear,
      _displayMonth,
      1,
    );
    // DateTime.weekday: Monday=1 ... Sunday=7. We want Sunday-based index 0..6.
    final leadingEmptyDays = firstGregorianDay.weekday % 7;
    final isCurrentMonth =
        _displayYear == today.hYear && _displayMonth == today.hMonth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Hijri month',
              style: TextStyle(
                fontSize: r.sp(14),
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            if (isCurrentMonth)
              TextButton(
                onPressed: _goToToday,
                child: Text(
                  'Today',
                  style: TextStyle(
                    fontSize: r.sp(12),
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.85,
          ),
          itemCount: len + 7 + leadingEmptyDays,
          itemBuilder: (context, index) {
            if (index < 7) {
              const headers = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
              return Center(
                child: Text(
                  headers[index],
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondary,
                  ),
                ),
              );
            }
            // Empty cells before the first day of the Hijri month so that
            // the 1st aligns with the correct weekday column.
            if (index < 7 + leadingEmptyDays) {
              return const SizedBox.shrink();
            }

            final day = (index - 7 - leadingEmptyDays) + 1;
            final hijriDay = HijriCalendar()
              ..hYear = _displayYear
              ..hMonth = _displayMonth
              ..hDay = day;
            if (!hijriDay.isValid()) {
              return const SizedBox.shrink();
            }
            final gregorian = hijriDay.hijriToGregorian(
              _displayYear,
              _displayMonth,
              day,
            );
            final isToday =
                isCurrentMonth &&
                day == today.hDay &&
                _displayYear == today.hYear &&
                _displayMonth == today.hMonth;

            return Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isToday ? AppColors.primary : context.surfaceColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isToday ? AppColors.primary : context.dividerColor,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isToday ? Colors.white : context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${gregorian.day}',
                    style: TextStyle(
                      fontSize: 10,
                      color: isToday ? Colors.white70 : context.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
