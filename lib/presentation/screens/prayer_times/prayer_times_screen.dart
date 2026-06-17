import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/domain/entities/prayer_timings.dart';
import 'package:quran_app/presentation/providers/prayer_times_providers.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';

/// Formats "HH:mm" as 12h with AM/PM.
String _formatTime12h(String time24) {
  final parts = time24.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final isPm = hour >= 12;
  final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
  final m = minute.toString().padLeft(2, '0');
  return '$h:$m ${isPm ? 'PM' : 'AM'}';
}

class PrayerTimesScreen extends ConsumerStatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  ConsumerState<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends ConsumerState<PrayerTimesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(locationPositionProvider.notifier).requestLocation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final timingsAsync = ref.watch(prayerTimingsProvider);
    final nextState = ref.watch(nextPrayerStateProvider);
    final positionAsync = ref.watch(locationPositionProvider);
    final adhanEnabled = ref.watch(adhanNotificationsEnabledProvider);

    ref.listen<AsyncValue<PrayerTimings?>>(prayerTimingsProvider, (prev, next) {
      next.whenData((timings) {
        if (timings != null && adhanEnabled) {
          ref
              .read(adhanNotificationServiceProvider)
              .scheduleForTimings(timings);
        }
      });
    });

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
                    _buildLocationCard(context, r, positionAsync),
                    const SizedBox(height: 24),
                    timingsAsync.when(
                      data: (timings) {
                        if (timings == null) {
                          return _buildNoLocationCta(context, r);
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (nextState != null) ...[
                              _buildCountdownCard(context, r, nextState),
                              const SizedBox(height: 24),
                            ],
                            _buildSectionTitle(
                              context,
                              'Today\'s prayer times',
                            ),
                            const SizedBox(height: 12),
                            _buildPrayerList(context, r, timings, nextState),
                          ],
                        );
                      },
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      error: (e, _) => _buildErrorOrNoLocation(context, r, e),
                    ),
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
            'Prayer Times',
            style: TextStyle(
              fontSize: r.sp(20),
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          IconButtonWithEffect(
            onTap: () {
              ref.read(locationPositionProvider.notifier).requestLocation();
              ref.read(prayerTimingsRefreshProvider.notifier).state++;
            },
            icon: Icons.refresh_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(
    BuildContext context,
    Responsive r,
    AsyncValue<dynamic> positionAsync,
  ) {
    final position = positionAsync.valueOrNull;
    final error = positionAsync.hasError
        ? positionAsync.error?.toString().replaceFirst('Exception: ', '') ??
              'Unknown error'
        : null;

    final locationNameAsync = position != null
        ? ref.watch(
            locationNameProvider((
              lat: position.latitude,
              lng: position.longitude,
            )),
          )
        : null;
    final locationName = locationNameAsync?.valueOrNull;
    final nameLoading = locationNameAsync?.isLoading ?? false;

    String locationTitle = 'Location';
    if (position != null) {
      if (nameLoading) {
        locationTitle = 'Loading location...';
      } else if (locationName != null && locationName.isNotEmpty) {
        locationTitle = locationName;
      } else {
        locationTitle =
            '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.dividerColor),
      ),
      child: Row(
        children: [
          Icon(
            position != null
                ? Icons.location_on_rounded
                : Icons.location_off_rounded,
            color: position != null ? AppColors.primary : context.textSecondary,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  locationTitle,
                  style: TextStyle(
                    fontSize: r.sp(14),
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (error != null)
                  Text(
                    error,
                    style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )
                else if (position != null)
                  Text(
                    'Times based on your location',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownCard(
    BuildContext context,
    Responsive r,
    NextPrayerState nextState,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.2),
            AppColors.primary.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Next prayer',
            style: TextStyle(
              fontSize: 13,
              color: context.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                nextState.nextPrayerName,
                style: TextStyle(
                  fontSize: r.sp(24),
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                nextState.nextPrayerTimeFormatted,
                style: TextStyle(
                  fontSize: r.sp(18),
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'in ${nextState.countdownFormatted}',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: context.textPrimary,
      ),
    );
  }

  Widget _buildPrayerList(
    BuildContext context,
    Responsive r,
    PrayerTimings timings,
    NextPrayerState? nextState,
  ) {
    final ordered = timings.orderedPrayers;
    return Column(
      children: List.generate(ordered.length, (i) {
        final p = ordered[i];
        final name = p.name;
        final timeStr = p.time;
        final formatted = _formatTime12h(timeStr);
        final isNext = nextState?.nextPrayerName == name;
        final isCurrent = nextState?.currentPrayerName == name;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isNext
                ? AppColors.primary.withValues(alpha: 0.12)
                : context.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isNext
                  ? AppColors.primary.withValues(alpha: 0.4)
                  : context.dividerColor,
              width: isNext ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  if (isNext)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Icon(
                        Icons.schedule_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: r.sp(16),
                      fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                  if (isCurrent)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.textSecondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Current',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                formatted,
                style: TextStyle(
                  fontSize: r.sp(16),
                  fontWeight: FontWeight.w600,
                  color: isNext ? AppColors.primary : context.textPrimary,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildNoLocationCta(BuildContext context, Responsive r) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_off_rounded,
              size: 64,
              color: context.textSecondary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              'Enable location to see prayer times',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: r.sp(16),
                color: context.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap Refresh in the header after enabling location.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorOrNoLocation(
    BuildContext context,
    Responsive r,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: Colors.red.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              'Could not load prayer times',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: r.sp(16),
                color: context.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString().replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.textSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                ref.read(locationPositionProvider.notifier).requestLocation();
                ref.read(prayerTimingsRefreshProvider.notifier).state++;
              },
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('Retry'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
