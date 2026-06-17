import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/khatmah_notification_service.dart';
import 'package:quran_app/domain/entities/khatmah.dart';
import 'package:quran_app/domain/repositories/khatmah_repository.dart';

final khatmahRepositoryProvider = Provider<KhatmahRepository>((ref) {
  return sl<KhatmahRepository>();
});

final khatmahNotificationServiceProvider = Provider<KhatmahNotificationService>(
  (ref) {
    return sl<KhatmahNotificationService>();
  },
);

class KhatmahNotifier extends StateNotifier<AsyncValue<Khatmah?>> {
  final KhatmahRepository _repository;
  final KhatmahNotificationService _notificationService;

  KhatmahNotifier(this._repository, this._notificationService)
    : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    final result = await _repository.getActiveKhatmah();
    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (khatmah) {
        // Reschedule reminders when we have an active khatmah (e.g. app reopened next day).
        // Native alarm is one-shot, so we need to schedule the next occurrence.
        if (khatmah != null &&
            khatmah.status == Khatmah.statusActive &&
            khatmah.reminderTimes.isNotEmpty) {
          _notificationService.scheduleReminders(khatmah.reminderTimes);
        }
        return AsyncValue.data(khatmah);
      },
    );
  }

  Future<bool> create({
    required int durationDays,
    required int pagesPerDay,
    required List<String> reminderTimes,
  }) async {
    final khatmah = Khatmah(
      durationDays: durationDays,
      pagesPerDay: pagesPerDay,
      startDate: DateTime.now(),
      currentPage: 1,
      reminderTimes: reminderTimes,
      status: Khatmah.statusActive,
      createdAt: DateTime.now(),
    );
    final result = await _repository.createKhatmah(khatmah);
    if (result.isLeft()) return false;
    if (reminderTimes.isNotEmpty) {
      try {
        await _notificationService.scheduleReminders(reminderTimes);
      } catch (e, st) {
        debugPrint('[Khatmah] scheduleReminders error: $e $st');
      }
    }
    load();
    return true;
  }

  Future<void> updatePage(int page) async {
    final current = state.valueOrNull;
    if (current == null || current.id == null) return;

    // Update DB silently - don't reload to avoid destroying the PageView
    await _repository.updateCurrentPage(current.id!, page);

    if (page >= Khatmah.totalPages) {
      await _repository.updateStatus(current.id!, Khatmah.statusCompleted);
      await _notificationService.cancelAll();
      load();
      return;
    }

    // Optimistic state update (no loading flicker)
    state = AsyncValue.data(current.copyWith(currentPage: page));
  }

  Future<void> cancel() async {
    final current = state.valueOrNull;
    if (current == null || current.id == null) return;

    await _repository.updateStatus(current.id!, Khatmah.statusCancelled);
    await _notificationService.cancelAll();
    load();
  }

  void refresh() => load();
}

final khatmahNotifierProvider =
    StateNotifierProvider<KhatmahNotifier, AsyncValue<Khatmah?>>((ref) {
      final repository = ref.watch(khatmahRepositoryProvider);
      final notificationService = ref.watch(khatmahNotificationServiceProvider);
      return KhatmahNotifier(repository, notificationService);
    });
