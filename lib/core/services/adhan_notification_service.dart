import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:quran_app/domain/entities/prayer_timings.dart';

class AdhanNotificationService {
  AdhanNotificationService() {
    _plugin = FlutterLocalNotificationsPlugin();
  }

  static const int _idFajr = 1;
  static const int _idDhuhr = 2;
  static const int _idAsr = 3;
  static const int _idMaghrib = 4;
  static const int _idIsha = 5;
  static const int _idTestImmediate = 90;
  static const int _idTestScheduled = 91;

  static const String _channelId = 'adhan_v3';
  static const String _channelName = 'Adhan Notifications';
  static const String _channelDesc = 'Prayer time Adhan alerts';

  static const _nativeAlarm = MethodChannel('com.quranapp/adhan_alarm');

  late final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _hasCustomSound = false;
  int _scheduledCount = 0;

  FlutterLocalNotificationsPlugin get plugin => _plugin;

  // ─── Initialization ───────────────────────────────────────────────

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    try {
      final info = await FlutterTimezone.getLocalTimezone();
      debugPrint('[Adhan] Device timezone: ${info.identifier}');
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('[Adhan] Timezone fallback to UTC ($e)');
      tz.setLocalLocation(tz.UTC);
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
    );
    const settings = InitializationSettings(
      android: android,
      iOS: ios,
      macOS: ios,
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (_) {},
    );

    if (Platform.isAndroid) {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      for (final old in [
        'adhan_channel',
        'adhan_sound_channel',
        'adhan_v2',
        'adhan_v3',
        'adhan_alarm_v1',
      ]) {
        await impl?.deleteNotificationChannel(old);
      }
      await impl?.requestNotificationsPermission();
      final canExact = await impl?.canScheduleExactNotifications() ?? false;
      debugPrint('[Adhan] canScheduleExactNotifications=$canExact');
      if (!canExact) {
        await impl?.requestExactAlarmsPermission();
      }
      _hasCustomSound = true;
      debugPrint('[Adhan] hasCustomSound=$_hasCustomSound');
    }
    if (Platform.isIOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _hasCustomSound = true;
    }
    _initialized = true;
    debugPrint('[Adhan] Initialized OK (engine=nativeAlarmClock)');
  }

  // ─── Permissions ──────────────────────────────────────────────────

  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await impl?.requestNotificationsPermission();
      final notifOk = await impl?.areNotificationsEnabled() ?? false;
      var exactOk = await impl?.canScheduleExactNotifications() ?? false;
      if (!exactOk) {
        await impl?.requestExactAlarmsPermission();
        exactOk = await impl?.canScheduleExactNotifications() ?? false;
      }
      debugPrint('[Adhan] requestPermission: notif=$notifOk exact=$exactOk');
      return notifOk;
    }
    if (Platform.isIOS) {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await impl?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  // ─── Cancel ───────────────────────────────────────────────────────

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
    if (Platform.isAndroid) {
      try {
        await _nativeAlarm.invokeMethod('cancelAll', <String, dynamic>{
          'ids': [
            _idFajr,
            _idDhuhr,
            _idAsr,
            _idMaghrib,
            _idIsha,
            _idTestImmediate,
            _idTestScheduled,
          ],
        });
      } catch (e) {
        debugPrint('[Adhan] cancelAll native error: $e');
      }
    }
    _scheduledCount = 0;
    debugPrint('[Adhan] Cancelled all');
  }

  // ─── Debug status ─────────────────────────────────────────────────

  Future<String> getDebugStatus() async {
    bool? notifOk;
    bool? exactOk;
    if (Platform.isAndroid) {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      notifOk = await impl?.areNotificationsEnabled();
      exactOk = await impl?.canScheduleExactNotifications();
    }
    return 'notif=${notifOk ?? '?'} exact=${exactOk ?? 'n/a'} '
        'scheduled=$_scheduledCount engine=AlarmClock '
        'sound=${_hasCustomSound ? 'custom' : 'default'} '
        'tz=${tz.local.name}';
  }

  // ─── Notification details (used for instant test & iOS scheduling) ─

  NotificationDetails _details() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.max,
        priority: Priority.max,
        playSound: false,
        enableVibration: true,
        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: _hasCustomSound ? 'adhan_full.wav' : null,
      ),
    );
  }

  // ─── Immediate test (uses plugin.show — works everywhere) ─────────

  Future<void> showTestNow() async {
    if (!_initialized) return;
    debugPrint('[Adhan] Showing immediate test notification');
    try {
      await _plugin.show(
        _idTestImmediate,
        'Adhan Test',
        'If you see this, notifications are working!',
        _details(),
      );
    } catch (e) {
      debugPrint('[Adhan] Immediate test FAILED: $e');
    }
  }

  // ─── Scheduled test (uses native alarm on Android) ────────────────

  Future<void> showTestIn60Seconds() async {
    if (!_initialized) return;

    if (Platform.isAndroid) {
      final triggerAt = DateTime.now()
          .add(const Duration(seconds: 60))
          .millisecondsSinceEpoch;
      debugPrint('[Adhan] Native alarm test at $triggerAt (60s from now)');
      try {
        await _nativeAlarm.invokeMethod('scheduleAlarm', <String, dynamic>{
          'id': _idTestScheduled,
          'title': 'Adhan Test (Scheduled)',
          'body':
              'This fired 60 seconds after you tapped — AlarmClock API works!',
          'triggerAtMillis': triggerAt,
          'customSound': _hasCustomSound,
        });
        debugPrint('[Adhan] Native alarm test scheduled OK');
      } catch (e) {
        debugPrint('[Adhan] Native alarm test FAILED: $e');
      }
    } else {
      final fireAt = tz.TZDateTime.now(
        tz.local,
      ).add(const Duration(seconds: 60));
      debugPrint('[Adhan] iOS test at $fireAt');
      await _plugin.zonedSchedule(
        _idTestScheduled,
        'Adhan Test (Scheduled)',
        'This fired 60 seconds after you tapped.',
        fireAt,
        _details(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  // ─── Schedule prayer notifications ────────────────────────────────

  Future<void> scheduleForTimings(PrayerTimings timings) async {
    if (!_initialized) {
      debugPrint('[Adhan] Not initialized');
      return;
    }
    try {
      await cancelAll();

      final now = DateTime.now();
      debugPrint('[Adhan] Scheduling for ${now.year}-${now.month}-${now.day}');
      debugPrint(
        '[Adhan] Fajr=${timings.fajr} Dhuhr=${timings.dhuhr} '
        'Asr=${timings.asr} Maghrib=${timings.maghrib} Isha=${timings.isha}',
      );

      await _schedulePrayer(_idFajr, 'Fajr', timings.fajr, now);
      await _schedulePrayer(_idDhuhr, 'Dhuhr', timings.dhuhr, now);
      await _schedulePrayer(_idAsr, 'Asr', timings.asr, now);
      await _schedulePrayer(_idMaghrib, 'Maghrib', timings.maghrib, now);
      await _schedulePrayer(_idIsha, 'Isha', timings.isha, now);

      debugPrint('[Adhan] $_scheduledCount alarms registered');
    } catch (e, st) {
      debugPrint('[Adhan] scheduleForTimings failed: $e\n$st');
    }
  }

  Future<void> _schedulePrayer(
    int id,
    String name,
    String timeStr,
    DateTime today,
  ) async {
    final t = _parseTime(timeStr);
    if (t == null) {
      debugPrint('[Adhan] Could not parse "$timeStr" for $name');
      return;
    }

    var fireAt = DateTime(today.year, today.month, today.day, t.$1, t.$2);
    final now = DateTime.now();

    if (fireAt.isBefore(now)) {
      fireAt = fireAt.add(const Duration(days: 1));
      debugPrint('[Adhan] $name passed, scheduling for tomorrow $fireAt');
    }

    final delay = fireAt.difference(now);
    debugPrint(
      '[Adhan] $name → ${delay.inHours}h ${delay.inMinutes % 60}m '
      '(id=$id, epoch=${fireAt.millisecondsSinceEpoch})',
    );

    if (Platform.isAndroid) {
      try {
        await _nativeAlarm.invokeMethod('scheduleAlarm', <String, dynamic>{
          'id': id,
          'title': 'Adhan - $name',
          'body': 'Time for $name prayer',
          'triggerAtMillis': fireAt.millisecondsSinceEpoch,
          'customSound': _hasCustomSound,
        });
        _scheduledCount++;
      } catch (e) {
        debugPrint('[Adhan] FAILED native alarm for $name: $e');
      }
    } else {
      try {
        final tzFireAt = tz.TZDateTime.from(fireAt, tz.local);
        await _plugin.zonedSchedule(
          id,
          'Adhan - $name',
          'Time for $name prayer',
          tzFireAt,
          _details(),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
        _scheduledCount++;
      } catch (e) {
        debugPrint('[Adhan] FAILED iOS schedule for $name: $e');
      }
    }
  }

  // ─── OEM optimization (Xiaomi, Oppo, Vivo, etc.) ───────────────

  Future<bool> needsOemOptimization() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _nativeAlarm.invokeMethod<bool>('needsOemOptimization') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBatteryOptimized() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _nativeAlarm.invokeMethod<bool>('isBatteryOptimized') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestBatteryOptimization() async {
    if (!Platform.isAndroid) return;
    try {
      await _nativeAlarm.invokeMethod('requestBatteryOptimization');
    } catch (e) {
      debugPrint('[Adhan] requestBatteryOptimization error: $e');
    }
  }

  Future<bool> openAutoStartSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _nativeAlarm.invokeMethod<bool>('openAutoStartSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _nativeAlarm.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  (int, int)? _parseTime(String timeStr) {
    final cleaned = timeStr.split(' ').first.trim();
    final parts = cleaned.split(':');
    if (parts.isEmpty) return null;
    final hour = int.tryParse(parts[0].trim());
    final minute = parts.length > 1 ? int.tryParse(parts[1].trim()) : 0;
    if (hour == null) return null;
    return (hour, minute ?? 0);
  }
}
