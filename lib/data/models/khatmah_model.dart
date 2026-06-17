import 'dart:convert';

import 'package:quran_app/core/utils/typedefs.dart';
import 'package:quran_app/domain/entities/khatmah.dart';

class KhatmahModel extends Khatmah {
  const KhatmahModel({
    super.id,
    required super.durationDays,
    required super.pagesPerDay,
    required super.startDate,
    required super.currentPage,
    required super.reminderTimes,
    required super.status,
    required super.createdAt,
  });

  factory KhatmahModel.fromJson(DataMap json) {
    List<String> reminders = [];
    final raw = json['reminder_times'];
    if (raw is String && raw.isNotEmpty) {
      reminders = (jsonDecode(raw) as List).cast<String>();
    }

    return KhatmahModel(
      id: json['id'] as int?,
      durationDays: json['duration_days'] as int,
      pagesPerDay: json['pages_per_day'] as int,
      startDate: DateTime.parse(json['start_date'] as String),
      currentPage: json['current_page'] as int,
      reminderTimes: reminders,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  factory KhatmahModel.fromEntity(Khatmah khatmah) {
    return KhatmahModel(
      id: khatmah.id,
      durationDays: khatmah.durationDays,
      pagesPerDay: khatmah.pagesPerDay,
      startDate: khatmah.startDate,
      currentPage: khatmah.currentPage,
      reminderTimes: khatmah.reminderTimes,
      status: khatmah.status,
      createdAt: khatmah.createdAt,
    );
  }

  DataMap toJson() {
    return {
      if (id != null) 'id': id,
      'duration_days': durationDays,
      'pages_per_day': pagesPerDay,
      'start_date': startDate.toIso8601String(),
      'current_page': currentPage,
      'reminder_times': jsonEncode(reminderTimes),
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  KhatmahModel copyWith({
    int? id,
    int? durationDays,
    int? pagesPerDay,
    DateTime? startDate,
    int? currentPage,
    List<String>? reminderTimes,
    String? status,
    DateTime? createdAt,
  }) {
    return KhatmahModel(
      id: id ?? this.id,
      durationDays: durationDays ?? this.durationDays,
      pagesPerDay: pagesPerDay ?? this.pagesPerDay,
      startDate: startDate ?? this.startDate,
      currentPage: currentPage ?? this.currentPage,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
