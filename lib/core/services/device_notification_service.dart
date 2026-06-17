import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/auth_storage.dart';
import 'notification_service.dart';

class DeviceNotificationService {
  DeviceNotificationService({
    AuthStorage? storage,
    NotificationService? notificationService,
    FlutterLocalNotificationsPlugin? plugin,
  }) : _storage = storage ?? AuthStorage(),
       _notificationService = notificationService ?? NotificationService(),
       _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final AuthStorage _storage;
  final NotificationService _notificationService;
  final FlutterLocalNotificationsPlugin _plugin;

  static const String _channelId = 'quran_app_updates';
  static const String _channelName = 'Quran App Updates';
  static const String _chatChannelId = 'quran_app_chat';
  static const String _chatChannelName = 'Chat messages';
  static const String _qlChatChannelId = 'quran_app_ql_chat';
  static const String _qlChatChannelName = 'Quran Learning chat';
  static const String _seenIdsKey = 'device_notif_seen_ids_v1';
  static const int _maxSeenIds = 250;

  final Set<String> _seenNotificationIds = <String>{};
  Timer? _pollTimer;
  bool _initialized = false;
  bool _isPolling = false;
  int _nextNotificationId = 1000;

  /// Chat / deep-link taps (set before [initialize] runs — see [main.dart] order).
  void Function(NotificationResponse response)? onNotificationTap;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        onNotificationTap?.call(response);
      },
    );

    await _requestNotificationPermission();
    await _loadSeenNotificationIds();
    _initialized = true;
  }

  Future<void> start() async {
    await initialize();
    await _bootstrapWithoutPushing();

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _pollForNewNotifications();
    });
  }

  Future<void> stop() async {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> onUserLoggedIn({String? userLabel}) async {
    await start();
    final suffix = (userLabel != null && userLabel.trim().isNotEmpty)
        ? ' as ${userLabel.trim()}'
        : '';
    await showNow(
      title: 'Logged in successfully',
      body: 'You are now signed in$suffix.',
    );
  }

  Future<void> onUserLoggedOut() async {
    await stop();
  }

  Future<void> showDonationSuccess({
    required double amount,
    required String recipientName,
    String currency = 'Br ',
  }) async {
    await initialize();
    final amountText = amount.truncateToDouble() == amount
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    final recipient = recipientName.trim().isEmpty
        ? 'your cause'
        : recipientName.trim();
    await showNow(
      title: 'Donation successful',
      body: '$currency$amountText donated to $recipient.',
    );
  }

  Future<void> showNow({required String title, required String body}) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Notifications for donations, events and campaigns',
      importance: Importance.max,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(_nextNotificationId++, title, body, details);
  }

  /// System tray notification for a new chat message; [payload] is passed back on tap (JSON).
  Future<void> showChatMessage({
    required int notificationId,
    required String title,
    required String body,
    required String payload,
  }) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      _chatChannelId,
      _chatChannelName,
      channelDescription: 'New messages in Sadaqa chat',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(notificationId, title, body, details, payload: payload);
  }

  /// System tray notification for a new Quran Learning chat message.
  Future<void> showQlChatMessage({
    required int notificationId,
    required String title,
    required String body,
    required String payload,
  }) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      _qlChatChannelId,
      _qlChatChannelName,
      channelDescription: 'New messages in Quran Learning chat',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.show(notificationId, title, body, details, payload: payload);
  }

  /// Whether the app was opened from a notification (cold start).
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async {
    await initialize();
    return _plugin.getNotificationAppLaunchDetails();
  }

  Future<void> _requestNotificationPermission() async {
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.requestNotificationsPermission();

    final iosImpl = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosImpl?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> _bootstrapWithoutPushing() async {
    final token = await _storage.getToken();
    if (token == null || token.trim().isEmpty) {
      return;
    }

    try {
      final result = await _notificationService.fetchNotifications();
      for (final notification in result.notifications) {
        _seenNotificationIds.add(notification.id);
      }
      await _persistSeenNotificationIds();
    } catch (e) {
      debugPrint('[DeviceNotificationService] bootstrap failed: $e');
    }
  }

  Future<void> _pollForNewNotifications() async {
    if (_isPolling) return;
    _isPolling = true;

    try {
      final token = await _storage.getToken();
      if (token == null || token.trim().isEmpty) return;

      final result = await _notificationService.fetchNotifications();
      final newUnread =
          result.notifications
              .where((n) => !n.isRead && !_seenNotificationIds.contains(n.id))
              .toList()
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      for (final n in newUnread) {
        await showNow(title: n.title, body: n.body);
      }

      for (final n in result.notifications) {
        _seenNotificationIds.add(n.id);
      }
      await _persistSeenNotificationIds();
    } catch (e) {
      debugPrint('[DeviceNotificationService] poll failed: $e');
    } finally {
      _isPolling = false;
    }
  }

  Future<void> _loadSeenNotificationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_seenIdsKey) ?? <String>[];
      _seenNotificationIds
        ..clear()
        ..addAll(ids);
    } catch (e) {
      debugPrint('[DeviceNotificationService] load seen IDs failed: $e');
    }
  }

  Future<void> _persistSeenNotificationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _seenNotificationIds.toList();
      if (list.length > _maxSeenIds) {
        final trimmed = list.sublist(list.length - _maxSeenIds);
        _seenNotificationIds
          ..clear()
          ..addAll(trimmed);
      }
      await prefs.setStringList(_seenIdsKey, _seenNotificationIds.toList());
    } catch (e) {
      debugPrint('[DeviceNotificationService] save seen IDs failed: $e');
    }
  }
}
