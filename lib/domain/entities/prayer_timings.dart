import 'package:equatable/equatable.dart';

/// Domain entity for daily prayer times.
class PrayerTimings extends Equatable {
  const PrayerTimings({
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

  final String date;
  final String fajr;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;
  final String? sunrise;
  final String? sunset;
  final String? timezone;

  List<({String name, String time})> get orderedPrayers => [
    (name: 'Fajr', time: fajr),
    (name: 'Dhuhr', time: dhuhr),
    (name: 'Asr', time: asr),
    (name: 'Maghrib', time: maghrib),
    (name: 'Isha', time: isha),
  ];

  @override
  List<Object?> get props => [date, fajr, dhuhr, asr, maghrib, isha];
}
