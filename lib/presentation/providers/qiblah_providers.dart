import 'dart:async';

import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/utils/qiblah_math.dart' as qiblah_math;

/// Compass heading stream (0–360, null if unavailable).
final compassHeadingProvider = StreamProvider.autoDispose<double?>((ref) {
  final events = FlutterCompass.events;
  if (events == null) return Stream<double?>.empty();
  return events.map((e) => e.heading).where((h) => h != null).map((h) => h!);
});

/// Last known or fetched position; request via [QiblahLocationNotifier].requestLocation().
final locationPositionProvider =
    StateNotifierProvider.autoDispose<
      QiblahLocationNotifier,
      AsyncValue<Position?>
    >((ref) {
      return QiblahLocationNotifier();
    });

class QiblahLocationNotifier extends StateNotifier<AsyncValue<Position?>> {
  QiblahLocationNotifier() : super(const AsyncValue.data(null));

  Future<void> requestLocation() async {
    state = const AsyncValue.loading();
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = AsyncValue.error(
        Exception(
          'Location service is disabled. Please enable it in settings.',
        ),
        StackTrace.current,
      );
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      state = AsyncValue.error(
        Exception(
          'Location permission permanently denied. Open app settings to enable.',
        ),
        StackTrace.current,
      );
      return;
    }
    if (permission == LocationPermission.denied) {
      state = const AsyncValue.data(null);
      return;
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 15));
      state = AsyncValue.data(position);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

/// Opens system location/settings so user can enable location or grant permission.
Future<void> openLocationSettings() => Geolocator.openLocationSettings();

/// Combined Qiblah state for the UI.
class QiblahState {
  const QiblahState({
    this.heading,
    this.bearingToMakkah,
    this.distanceKm,
    this.angleToQiblah,
    this.hasCompass = false,
    this.hasLocation = false,
    this.locationError,
  });

  final double? heading;
  final double? bearingToMakkah;
  final double? distanceKm;
  final double? angleToQiblah;
  final bool hasCompass;
  final bool hasLocation;
  final String? locationError;

  bool get canShowDirection =>
      hasCompass && bearingToMakkah != null && angleToQiblah != null;
}

final qiblahStateProvider = Provider.autoDispose<QiblahState>((ref) {
  final headingAsync = ref.watch(compassHeadingProvider);
  final positionAsync = ref.watch(locationPositionProvider);

  final heading = headingAsync.value;
  final position = positionAsync.value;

  double? bearingToMakkah;
  double? distanceKm;
  double? angleToQiblah;
  String? locationError;

  if (position != null) {
    bearingToMakkah = qiblah_math.bearingDegrees(
      position.latitude,
      position.longitude,
      qiblah_math.kaabaLat,
      qiblah_math.kaabaLon,
    );
    distanceKm = qiblah_math.distanceKm(
      position.latitude,
      position.longitude,
      qiblah_math.kaabaLat,
      qiblah_math.kaabaLon,
    );
  }

  if (heading != null && bearingToMakkah != null) {
    angleToQiblah = qiblah_math.angleToQiblah(heading, bearingToMakkah);
  }

  if (positionAsync.hasError) {
    locationError =
        positionAsync.error?.toString().replaceFirst('Exception: ', '') ??
        'Unknown error';
  }

  return QiblahState(
    heading: heading,
    bearingToMakkah: bearingToMakkah,
    distanceKm: distanceKm,
    angleToQiblah: angleToQiblah,
    hasCompass: heading != null,
    hasLocation: position != null,
    locationError: locationError,
  );
});
