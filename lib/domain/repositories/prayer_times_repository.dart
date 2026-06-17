import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/prayer_timings.dart';

abstract class PrayerTimesRepository {
  ResultFuture<PrayerTimings> getTimings({
    required double latitude,
    required double longitude,
    String? date,
  });
}
