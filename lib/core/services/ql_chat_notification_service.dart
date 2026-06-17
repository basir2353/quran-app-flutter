import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/auth_storage.dart';
import '../../features/quran_learning/data/ql_chat_service.dart';
import '../../features/quran_learning/data/quran_learning_auth_service.dart';
import '../navigation/app_router_holder.dart';
import 'device_notification_service.dart';

/// Polls Quran Learning chat rooms and fires device notifications for new messages.
/// Follows the same pattern as [ChatNotificationService] (Sadaqa chat).
class QlChatNotificationService {
  QlChatNotificationService(this._deviceNotif);

  final DeviceNotificationService _deviceNotif;

  final AuthStorage _storage = AuthStorage();
  late final QuranLearningAuthService _auth = QuranLearningAuthService(
    storage: _storage,
  );
  late final QlChatService _chat = QlChatService(_auth);

  static const String _prefsKey = 'ql_chat_notif_last_v2';
  static const Duration _pollInterval = Duration(seconds: 20);

  Timer? _timer;
  bool _started = false;

  Future<void> start() async {
    if (!_started) {
      _started = true;
      _timer?.cancel();
      _timer = Timer.periodic(_pollInterval, (_) => _poll());
    }
    await _handleColdStartTap();
    await _poll();
  }

  Future<void> refresh() => _poll();

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _started = false;
  }

  // ── Cold-start tap ──────────────────────────────────────────────────────────

  Future<void> _handleColdStartTap() async {
    try {
      final details = await _deviceNotif.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return;
      final p = details!.notificationResponse?.payload;
      if (p == null || p.isEmpty) return;
      _navigateFromPayload(p);
    } catch (e) {
      debugPrint('[QlChatNotifService] cold start: $e');
    }
  }

  void onNotificationTapped(NotificationResponse response) {
    final p = response.payload;
    if (p == null || p.isEmpty) return;
    try {
      final map = jsonDecode(p);
      if (map is Map && map['qlChat'] == true) {
        _navigateFromPayload(p);
      }
    } catch (_) {}
  }

  void _navigateFromPayload(String payload) {
    void schedule() {
      final router = AppRouterHolder.router;
      if (router == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => schedule());
        return;
      }
      try {
        final map = jsonDecode(payload) as Map<String, dynamic>;
        if (map['qlChat'] != true) return;
        final roomId = map['roomId']?.toString() ?? '';
        if (roomId.isEmpty) return;
        AppRouterHolder.pushQlChatRoom({
          'roomId': roomId,
          'targetName': map['targetName']?.toString() ?? 'Chat',
          'targetUserId': map['targetUserId']?.toString(),
        });
      } catch (e) {
        debugPrint('[QlChatNotifService] bad payload: $e');
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => schedule());
  }

  // ── Polling ─────────────────────────────────────────────────────────────────

  bool _shouldAlert() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null) return true;
    return state != AppLifecycleState.resumed;
  }

  Future<Map<String, String>> _loadLastMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveLastMap(Map<String, String> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(map));
  }

  Future<void> _poll() async {
    final token = await _storage.getAnyQuranLearningToken();
    if (token == null || token.trim().isEmpty) return;

    await _auth.ensureAuthTokenOnDio();

    try {
      final rooms = await _chat.getRooms();
      if (rooms.isEmpty) return;

      final lastMap = await _loadLastMap();
      final nextMap = Map<String, String>.from(lastMap);
      final allowBanner = _shouldAlert();

      for (final room in rooms) {
        final atKey = room.lastMessageAt?.toIso8601String() ?? '';
        if (atKey.isNotEmpty) nextMap[room.id] = atKey;

        if (room.unread <= 0) continue;

        final prev = lastMap[room.id] ?? '';
        if (atKey.isNotEmpty && atKey == prev) continue;
        if (!allowBanner) continue;

        final nid = room.id.hashCode & 0x3FFFFFFF;
        final body = room.lastMessage.isNotEmpty
            ? room.lastMessage
            : 'New message from ${room.otherUserName}';

        final payload = jsonEncode({
          'qlChat': true,
          'roomId': room.id,
          'targetName': room.otherUserName,
          'targetUserId': room.otherUserId,
        });

        await _deviceNotif.showQlChatMessage(
          notificationId: nid,
          title: room.otherUserName,
          body: body,
          payload: payload,
        );
      }

      await _saveLastMap(nextMap);
    } catch (e) {
      debugPrint('[QlChatNotifService] poll: $e');
    }
  }
}
