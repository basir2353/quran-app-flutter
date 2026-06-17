import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/adhan_notification_service.dart';

/// Schedules daily khatmah reading reminders.
/// On Android uses the same native exact AlarmManager as adhan so alarms fire on time
/// (flutter_local_notifications inexact alarms are delayed/killed in Doze, e.g. at 1:15 AM).
/// Uses IDs 100-109 to avoid conflicts with adhan IDs (1-5) and test IDs (90-91).
class KhatmahNotificationService {
  static const String _channelId = 'khatmah_reminders';
  static const String _channelName = 'Khatmah Reminders';
  static const String _channelDesc = 'Daily Quran reading reminders';
  static const int _baseId = 100;
  static const int _maxReminders = 10;

  static const _nativeAlarm = MethodChannel('com.quranapp/adhan_alarm');

  FlutterLocalNotificationsPlugin get _plugin =>
      sl<AdhanNotificationService>().plugin;

  NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  /// Schedule the next occurrence of each reminder time.
  /// On Android uses native exact alarm so it fires at 1:15 AM even in Doze.
  /// [times] is a list of "HH:mm" strings (24-hour format).
  Future<void> scheduleReminders(List<String> times) async {
    await cancelAll();

    if (times.isEmpty) {
      debugPrint('[Khatmah] No reminders to schedule');
      return;
    }

    for (var i = 0; i < times.length && i < _maxReminders; i++) {
      final parts = times[i].split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final id = _baseId + i;
      if (Platform.isAndroid) {
        await _scheduleNative(id, hour, minute);
      } else {
        await _scheduleIos(id, hour, minute);
      }
    }

    debugPrint('[Khatmah] Scheduled ${times.length} reminder(s)');
  }

  /// Android: use same native AlarmManager as adhan so alarm fires exactly (e.g. 1:15 AM).
  Future<void> _scheduleNative(int id, int hour, int minute) async {
    try {
      final now = DateTime.now();
      var fireAt = DateTime(now.year, now.month, now.day, hour, minute);
      if (fireAt.isBefore(now) || fireAt.isAtSameMomentAs(now)) {
        fireAt = fireAt.add(const Duration(days: 1));
      }
      final triggerAtMillis = fireAt.millisecondsSinceEpoch;

      await _nativeAlarm.invokeMethod('scheduleAlarm', <String, dynamic>{
        'id': id,
        'title': 'Khatmah Reminder',
        'body': 'Time to read your daily Quran pages!',
        'triggerAtMillis': triggerAtMillis,
        'customSound': false,
      });

      debugPrint(
        '[Khatmah] Native alarm set: id=$id at $hour:$minute → $fireAt (exact)',
      );
    } catch (e) {
      debugPrint('[Khatmah] FAILED native alarm id=$id: $e');
    }
  }

  /// iOS: use plugin (exact scheduling works on iOS).
  Future<void> _scheduleIos(int id, int hour, int minute) async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      var fireAt = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (fireAt.isBefore(now)) {
        fireAt = fireAt.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id,
        'Khatmah Reminder',
        'Time to read your daily Quran pages!',
        fireAt,
        _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );

      debugPrint('[Khatmah] iOS scheduled reminder id=$id at $hour:$minute');
    } catch (e) {
      debugPrint('[Khatmah] FAILED iOS schedule id=$id: $e');
    }
  }

  /// Schedules a one-off test notification in 1 minute. Use to verify alarms work.
  Future<void> scheduleTestInOneMinute() async {
    if (!Platform.isAndroid) return;
    try {
      final fireAt = DateTime.now().add(const Duration(minutes: 1));
      await _nativeAlarm.invokeMethod('scheduleAlarm', <String, dynamic>{
        'id': _baseId,
        'title': 'Khatmah Reminder',
        'body': 'Test notification – if you see this, reminders are working!',
        'triggerAtMillis': fireAt.millisecondsSinceEpoch,
        'customSound': false,
      });
      debugPrint('[Khatmah] Test alarm set for ${fireAt.toIso8601String()}');
    } catch (e) {
      debugPrint('[Khatmah] Test schedule failed: $e');
      rethrow;
    }
  }

  /// Cancel all khatmah reminder notifications.
  /// On Android must cancel the native alarms (IDs 100–109).
  Future<void> cancelAll() async {
    if (Platform.isAndroid) {
      try {
        final ids = List.generate(_maxReminders, (i) => _baseId + i);
        await _nativeAlarm.invokeMethod('cancelAll', <String, dynamic>{
          'ids': ids,
        });
        debugPrint('[Khatmah] Cancelled native alarms 100–109');
      } catch (e) {
        debugPrint('[Khatmah] cancelAll native error: $e');
      }
    }
    for (var i = 0; i < _maxReminders; i++) {
      await _plugin.cancel(_baseId + i);
    }
  }
}
