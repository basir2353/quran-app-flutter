import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/domain/entities/prayer_timings.dart';
import 'package:quran_app/presentation/providers/prayer_times_providers.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';

/// When Adhan notifications are enabled, requests location and reschedules
/// notifications for today's prayer times on app launch and when the date changes.
class AdhanRescheduleWrapper extends ConsumerStatefulWidget {
  const AdhanRescheduleWrapper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AdhanRescheduleWrapper> createState() =>
      _AdhanRescheduleWrapperState();
}

class _AdhanRescheduleWrapperState extends ConsumerState<AdhanRescheduleWrapper>
    with WidgetsBindingObserver {
  bool _requestedLocationForAdhan = false;
  DateTime? _lastScheduledDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the app comes back to foreground, re-check if we need to reschedule
    // (handles the case where the date changed while the app was backgrounded).
    if (state == AppLifecycleState.resumed) {
      final adhanEnabled = ref.read(adhanNotificationsEnabledProvider);
      if (!adhanEnabled) return;

      final today = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );
      if (_lastScheduledDate != null && _lastScheduledDate!.isBefore(today)) {
        debugPrint('[Adhan] App resumed on new day, rescheduling');
        _requestedLocationForAdhan = false;
        _lastScheduledDate = null;
        ref.read(prayerTimingsRefreshProvider.notifier).state++;
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final adhanEnabled = ref.watch(adhanNotificationsEnabledProvider);
    final todayDate = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );

    if (!adhanEnabled) {
      _requestedLocationForAdhan = false;
      _lastScheduledDate = null;
      return widget.child;
    }

    // New day: force refetch of prayer timings (defer to avoid mutating state during build).
    if (_lastScheduledDate != null && _lastScheduledDate!.isBefore(todayDate)) {
      debugPrint('[Adhan] New day detected, refreshing timings');
      _requestedLocationForAdhan = false;
      _lastScheduledDate = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(prayerTimingsRefreshProvider.notifier).state++;
        }
      });
    }

    // First time this session: request location.
    if (!_requestedLocationForAdhan) {
      _requestedLocationForAdhan = true;
      debugPrint('[Adhan] Requesting location for adhan scheduling');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(locationPositionProvider.notifier).requestLocation();
      });
    }

    // Watch the providers to keep them alive.
    ref.watch(locationPositionProvider);
    final timingsAsync = ref.watch(prayerTimingsProvider);

    // When timings arrive, schedule notifications.
    ref.listen<AsyncValue<PrayerTimings?>>(prayerTimingsProvider, (prev, next) {
      next.whenData((PrayerTimings? timings) {
        if (timings != null && ref.read(adhanNotificationsEnabledProvider)) {
          debugPrint('[Adhan] Timings received, scheduling notifications');
          ref
              .read(adhanNotificationServiceProvider)
              .scheduleForTimings(timings);
          _lastScheduledDate = todayDate;
        }
      });
    });

    // Also schedule on first build if timings are already available
    // (ref.listen only fires on *changes*, not the initial value).
    if (_lastScheduledDate == null) {
      final currentTimings = timingsAsync.valueOrNull;
      if (currentTimings != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ref.read(adhanNotificationsEnabledProvider)) {
            debugPrint(
              '[Adhan] Timings already available, scheduling on first build',
            );
            ref
                .read(adhanNotificationServiceProvider)
                .scheduleForTimings(currentTimings);
            _lastScheduledDate = todayDate;
          }
        });
      }
    }

    return widget.child;
  }
}
