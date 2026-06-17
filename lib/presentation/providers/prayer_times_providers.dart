import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/domain/entities/prayer_timings.dart';
import 'package:quran_app/domain/repositories/prayer_times_repository.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';

// ==================== Location name (reverse geocoding) ====================

/// Human-readable location name for given coordinates (e.g. "City, Region, Country").
final locationNameProvider = FutureProvider.autoDispose
    .family<String?, ({double lat, double lng})>((ref, coords) async {
      try {
        final placemarks = await placemarkFromCoordinates(
          coords.lat,
          coords.lng,
        );
        if (placemarks.isEmpty) return null;
        final p = placemarks.first;
        final parts = [
          p.locality,
          p.administrativeArea,
          p.country,
        ].whereType<String>().where((s) => s.isNotEmpty);
        return parts.isEmpty ? null : parts.join(', ');
      } catch (_) {
        return null;
      }
    });

// ==================== Repository ====================

final prayerTimesRepositoryProvider = Provider<PrayerTimesRepository>((ref) {
  return sl<PrayerTimesRepository>();
});

// ==================== Timings by location ====================

/// Increment to force refetch of timings (e.g. after user taps Refresh).
final prayerTimingsRefreshProvider = StateProvider<int>((ref) => 0);

final _prayerTimingsForLocationProvider = FutureProvider.autoDispose
    .family<PrayerTimings?, ({double lat, double lng})>((ref, coords) async {
      ref.watch(
        prayerTimingsRefreshProvider,
      ); // refetch when refresh is triggered
      final repo = ref.watch(prayerTimesRepositoryProvider);
      final result = await repo.getTimings(
        latitude: coords.lat,
        longitude: coords.lng,
      );
      return result.fold((_) => null, (r) => r);
    });

/// Prayer timings for current location. Depends on [locationPositionProvider].
/// Request location first via [QiblahLocationNotifier.requestLocation].
final prayerTimingsProvider = Provider.autoDispose<AsyncValue<PrayerTimings?>>((
  ref,
) {
  final positionAsync = ref.watch(locationPositionProvider);
  return positionAsync.when(
    data: (position) {
      if (position == null) return const AsyncValue.data(null);
      return ref.watch(
        _prayerTimingsForLocationProvider((
          lat: position.latitude,
          lng: position.longitude,
        )),
      );
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});

// ==================== Next prayer & countdown ====================

/// Emits current time immediately and then every second so countdown UI can update.
final _currentTimeStreamProvider = StreamProvider.autoDispose<DateTime>((ref) {
  return Stream.value(DateTime.now()).asyncExpand(
    (_) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
  );
});

/// State for next prayer and countdown.
class NextPrayerState {
  const NextPrayerState({
    required this.currentPrayerName,
    required this.currentPrayerTime,
    required this.currentPrayerTimeFormatted,
    required this.nextPrayerName,
    required this.nextPrayerTime,
    required this.nextPrayerTimeFormatted,
    required this.countdown,
    required this.countdownFormatted,
  });

  final String currentPrayerName;
  final String currentPrayerTime;

  /// 12h formatted for display (e.g. "5:11 AM").
  final String currentPrayerTimeFormatted;
  final String nextPrayerName;
  final String nextPrayerTime;

  /// 12h formatted for display (e.g. "12:14 PM").
  final String nextPrayerTimeFormatted;
  final Duration countdown;

  /// e.g. "2h 15m" or "15m".
  final String countdownFormatted;
}

/// Formats Duration as "Xh Ym Zs" or "Ym Zs" or "Xs" or "Now".
String _formatCountdown(Duration d) {
  if (d.inSeconds <= 0) return 'Now';
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);

  final parts = <String>[];
  if (hours > 0) parts.add('${hours}h');
  if (hours > 0 || minutes > 0) parts.add('${minutes}m');
  parts.add('${seconds}s');
  return parts.join(' ');
}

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

final nextPrayerStateProvider = Provider.autoDispose<NextPrayerState?>((ref) {
  final timingsAsync = ref.watch(prayerTimingsProvider);
  final now =
      ref.watch(_currentTimeStreamProvider).valueOrNull ?? DateTime.now();

  final timings = timingsAsync.valueOrNull;
  if (timings == null) return null;

  final ordered = timings.orderedPrayers;
  // Build list of (name, time as DateTime) using today's date, so countdown
  // is always relative to the device's current day (avoids API date drift).
  final times = <({String name, String timeStr, DateTime dt})>[];
  for (final p in ordered) {
    final parts = p.time.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final dt = DateTime(now.year, now.month, now.day, hour, minute);
    times.add((name: p.name, timeStr: p.time, dt: dt));
  }

  // After Isha, next is tomorrow's Fajr.
  DateTime? nextDt;
  String nextName = '';
  String nextTimeStr = '';
  String currentName = '';
  String currentTimeStr = '';

  for (int i = 0; i < times.length; i++) {
    if (now.isBefore(times[i].dt)) {
      nextDt = times[i].dt;
      nextName = times[i].name;
      nextTimeStr = times[i].timeStr;
      if (i > 0) {
        currentName = times[i - 1].name;
        currentTimeStr = times[i - 1].timeStr;
      } else {
        currentName = 'Isha'; // previous day's Isha
        currentTimeStr = ordered.last.time;
      }
      break;
    }
  }
  if (nextDt == null) {
    // After Isha: next is Fajr (tomorrow) using tomorrow's calendar date.
    nextName = 'Fajr';
    nextTimeStr = ordered.first.time;
    currentName = 'Isha';
    currentTimeStr = ordered.last.time;
    final parts = nextTimeStr.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final tomorrow = DateTime(now.year, now.month, now.day + 1, hour, minute);

    nextDt = tomorrow;
  }

  final countdown = nextDt.difference(now);
  if (countdown.isNegative && nextName != 'Fajr') {
    return null; // shouldn't happen
  }

  return NextPrayerState(
    currentPrayerName: currentName,
    currentPrayerTime: currentTimeStr,
    currentPrayerTimeFormatted: _formatTime12h(currentTimeStr),
    nextPrayerName: nextName,
    nextPrayerTime: nextTimeStr,
    nextPrayerTimeFormatted: _formatTime12h(nextTimeStr),
    countdown: countdown.isNegative ? Duration.zero : countdown,
    countdownFormatted: _formatCountdown(
      countdown.isNegative ? Duration.zero : countdown,
    ),
  );
});
