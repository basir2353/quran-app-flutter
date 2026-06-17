import 'package:equatable/equatable.dart';

class Khatmah extends Equatable {
  final int? id;
  final int durationDays;
  final int pagesPerDay;
  final DateTime startDate;
  final int currentPage;
  final List<String> reminderTimes;
  final String status;
  final DateTime createdAt;

  const Khatmah({
    this.id,
    required this.durationDays,
    required this.pagesPerDay,
    required this.startDate,
    required this.currentPage,
    required this.reminderTimes,
    required this.status,
    required this.createdAt,
  });

  static const int totalPages = 604;
  static const String statusActive = 'active';
  static const String statusCompleted = 'completed';
  static const String statusCancelled = 'cancelled';

  bool get isActive => status == statusActive;
  bool get isCompleted => status == statusCompleted;

  int get dayNumber {
    final diff = DateTime.now().difference(startDate).inDays + 1;
    return diff.clamp(1, durationDays);
  }

  int get daysLeft => (durationDays - dayNumber).clamp(0, durationDays);

  int get todayStartPage =>
      ((dayNumber - 1) * pagesPerDay + 1).clamp(1, totalPages);

  int get todayEndPage => (dayNumber * pagesPerDay).clamp(1, totalPages);

  int get todayPagesTarget => todayEndPage - todayStartPage + 1;

  int get todayPagesRead =>
      (currentPage - todayStartPage).clamp(0, todayPagesTarget);

  double get overallProgress => (currentPage - 1) / totalPages * 100;

  int get currentJuz => ((currentPage - 1) ~/ 20) + 1;

  DateTime get expectedEndDate =>
      startDate.add(Duration(days: durationDays - 1));

  bool get isOnTrack => currentPage >= todayStartPage;

  Khatmah copyWith({
    int? id,
    int? durationDays,
    int? pagesPerDay,
    DateTime? startDate,
    int? currentPage,
    List<String>? reminderTimes,
    String? status,
    DateTime? createdAt,
  }) {
    return Khatmah(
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

  @override
  List<Object?> get props => [
    id,
    durationDays,
    pagesPerDay,
    startDate,
    currentPage,
    reminderTimes,
    status,
    createdAt,
  ];
}
