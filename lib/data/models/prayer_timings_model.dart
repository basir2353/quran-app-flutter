import 'package:equatable/equatable.dart';

/// Prayer times for a single day (five daily prayers).
/// Times are stored as "HH:mm" (24h) from the API; parse to DateTime with today's date when needed.
class PrayerTimingsModel extends Equatable {
  const PrayerTimingsModel({
    required this.date,
    required this.fajr,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    this.sunrise,
    this.sunset,
    this.timezone,
  });

  /// Date for these timings (yyyy-MM-dd or day identifier).
  final String date;

  /// Fajr time "HH:mm"
  final String fajr;

  /// Dhuhr time "HH:mm"
  final String dhuhr;

  /// Asr time "HH:mm"
  final String asr;

  /// Maghrib time "HH:mm"
  final String maghrib;

  /// Isha time "HH:mm"
  final String isha;

  final String? sunrise;
  final String? sunset;
  final String? timezone;

  @override
  List<Object?> get props => [
    date,
    fajr,
    dhuhr,
    asr,
    maghrib,
    isha,
    sunrise,
    sunset,
    timezone,
  ];

  /// Ordered list of prayer names and their time strings for today.
  List<({String name, String time})> get orderedPrayers => [
    (name: 'Fajr', time: fajr),
    (name: 'Dhuhr', time: dhuhr),
    (name: 'Asr', time: asr),
    (name: 'Maghrib', time: maghrib),
    (name: 'Isha', time: isha),
  ];
}
