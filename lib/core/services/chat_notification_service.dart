import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/auth_service.dart';
import '../../features/auth/data/auth_storage.dart';
import '../../features/chat/data/chat_service.dart';
import '../navigation/app_router_holder.dart';
import 'device_notification_service.dart';

/// Polls Sadaqa chat rooms and shows local notifications when the other party sends a message.
/// Tapping a notification opens [ChatRoomScreen] via [/chat/room].
class ChatNotificationService {
  ChatNotificationService(this._deviceNotif) {
    _deviceNotif.onNotificationTap = _onNotificationTapped;
  }

  final DeviceNotificationService _deviceNotif;

  final AuthStorage _storage = AuthStorage();
  late final AuthService _auth = AuthService(storage: _storage);
  late final ChatService _chat = ChatService(_auth);

  static const String _prefsKey = 'chat_notif_last_msg_at_v1';
  Timer? _timer;
  bool _started = false;

  Future<void> start() async {
    if (!_started) {
      _started = true;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 45), (_) => _poll());
    }
    await _handleColdStartTap();
    await _poll();
  }

  /// Call after sign-in so polling runs with the new token without waiting for the next interval.
  Future<void> refresh() => _poll();

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _started = false;
  }

  Future<void> _handleColdStartTap() async {
    try {
      final details = await _deviceNotif.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return;
      final p = details!.notificationResponse?.payload;
      if (p == null || p.isEmpty) return;
      _navigateFromPayload(p);
    } catch (e) {
      debugPrint('[ChatNotificationService] cold start: $e');
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    final p = response.payload;
    if (p == null || p.isEmpty) return;
    _navigateFromPayload(p);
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
        final roomId = map['roomId']?.toString() ?? '';
        if (roomId.isEmpty) return;
        AppRouterHolder.pushChatRoom(Map<String, dynamic>.from(map));
      } catch (e) {
        debugPrint('[ChatNotificationService] bad payload: $e');
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => schedule());
  }

  bool _shouldAlertBackground() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null) return true;
    return state != AppLifecycleState.resumed;
  }

  Future<Map<String, String>> _loadLastMsgMap() async {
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

  Future<void> _saveLastMsgMap(Map<String, String> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(map));
  }

  Future<void> _poll() async {
    final token = await _storage.getToken();
    if (token == null || token.trim().isEmpty) return;

    await _auth.ensureAuthTokenOnDio();

    try {
      final me = await _auth.getMe();
      final user = me['user'] as Map<String, dynamic>?;
      if (user == null) return;

      final isRecipient = user['isSadaqaRecipient'] == true;
      final lastMap = await _loadLastMsgMap();

      final allowBanner = _shouldAlertBackground();

      if (isRecipient) {
        final rooms = await _chat.getRecipientDonorRooms();
        await _processRooms(
          rooms,
          isDonor: false,
          lastMap: lastMap,
          allowBanner: allowBanner,
          recipientDisplayName: user['name']?.toString() ?? 'You',
        );
      } else {
        final email = user['email']?.toString().trim().toLowerCase() ?? '';
        if (email.isEmpty) return;
        final donorName = _donorDisplayName(user);
        final rooms = await _chat.getDonorRooms(email);
        await _processRooms(
          rooms,
          isDonor: true,
          lastMap: lastMap,
          allowBanner: allowBanner,
          donorEmail: email,
          donorName: donorName,
        );
      }
    } catch (e) {
      debugPrint('[ChatNotificationService] poll: $e');
    }
  }

  String _donorDisplayName(Map<String, dynamic> user) {
    final rawName = user['name']?.toString().trim() ?? '';
    if (rawName.isNotEmpty) return rawName;
    final first = user['firstName']?.toString().trim() ?? '';
    final last = user['lastName']?.toString().trim() ?? '';
    final combined = '$first $last'.trim();
    if (combined.isNotEmpty) return combined;
    final email = user['email']?.toString() ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'Donor';
  }

  Future<void> _processRooms(
    List<ChatRoom> rooms, {
    required bool isDonor,
    required Map<String, String> lastMap,
    required bool allowBanner,
    String? donorEmail,
    String? donorName,
    String? recipientDisplayName,
  }) async {
    final next = Map<String, String>.from(lastMap);

    for (final room in rooms) {
      final atKey = room.lastMessageAt?.toIso8601String() ?? '';
      if (atKey.isNotEmpty) {
        next[room.id] = atKey;
      }

      if (room.type != 'recipient_donor') continue;

      final unread = isDonor ? room.unreadByAdmin : room.unreadByRecipient;
      if (unread <= 0) continue;

      final prev = lastMap[room.id] ?? '';
      if (atKey.isNotEmpty && atKey == prev) continue;
      if (!allowBanner) continue;

      final peerName = isDonor
          ? (room.recipientName.isNotEmpty ? room.recipientName : 'Beneficiary')
          : (room.donorName?.trim().isNotEmpty == true
                ? room.donorName!.trim()
                : (room.donorEmail ?? 'Donor'));

      final body = room.lastMessage.isNotEmpty
          ? room.lastMessage
          : 'Message from $peerName';

      final payload = _payloadForRoom(
        room: room,
        isDonor: isDonor,
        donorEmail: donorEmail,
        donorName: donorName,
        recipientPortalName: recipientDisplayName,
      );

      final nid = room.id.hashCode & 0x3FFFFFFF;
      await _deviceNotif.showChatMessage(
        notificationId: nid,
        title: 'New message',
        body: body,
        payload: jsonEncode(payload),
      );
    }

    await _saveLastMsgMap(next);
  }

  Map<String, dynamic> _payloadForRoom({
    required ChatRoom room,
    required bool isDonor,
    String? donorEmail,
    String? donorName,
    String? recipientPortalName,
  }) {
    final beneficiaryName = room.recipientName.isNotEmpty
        ? room.recipientName
        : 'Beneficiary';
    final chatTitle = isDonor
        ? 'Chat with $beneficiaryName'
        : 'Chat with ${room.donorName ?? room.donorEmail ?? 'Donor'}';

    if (isDonor) {
      return {
        'roomId': room.id,
        'chatType': 'recipient_donor',
        'senderType': 'donor',
        'recipientId': donorEmail ?? '',
        'recipientName': donorName ?? '',
        'chatTitle': chatTitle,
      };
    }

    final rid = room.recipientId.isNotEmpty ? room.recipientId : '';
    final rname = recipientPortalName ?? beneficiaryName;
    return {
      'roomId': room.id,
      'chatType': 'recipient_donor',
      'senderType': 'recipient',
      'recipientId': rid,
      'recipientName': rname,
      'chatTitle': chatTitle,
    };
  }
}
