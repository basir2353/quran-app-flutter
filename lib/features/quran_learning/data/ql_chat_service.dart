import 'dart:async';
import 'package:dio/dio.dart';

import 'quran_learning_auth_service.dart';

// ── Models ───────────────────────────────────────────────────────────────────

class QlContact {
  final String id;
  final String name;
  final String email;
  final String? profilePhoto;
  final String? role;

  const QlContact({
    required this.id,
    required this.name,
    required this.email,
    this.profilePhoto,
    this.role,
  });

  factory QlContact.fromJson(Map<String, dynamic> j) => QlContact(
    id: j['id'] as String,
    name: j['name']?.toString() ?? 'User',
    email: j['email']?.toString() ?? '',
    profilePhoto: j['profilePhoto']?.toString(),
    role: j['role']?.toString(),
  );
}

class QlChatRoom {
  final String id;
  final String type;
  final String otherUserId;
  final String otherUserName;
  final String? otherUserPhoto;
  final String? otherUserRole;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unread;
  final DateTime createdAt;

  const QlChatRoom({
    required this.id,
    required this.type,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserPhoto,
    this.otherUserRole,
    required this.lastMessage,
    this.lastMessageAt,
    required this.unread,
    required this.createdAt,
  });

  factory QlChatRoom.fromJson(Map<String, dynamic> j) => QlChatRoom(
    id: j['id'] as String,
    type: j['type']?.toString() ?? '',
    otherUserId: j['otherUserId']?.toString() ?? '',
    otherUserName: j['otherUserName']?.toString() ?? 'User',
    otherUserPhoto: j['otherUserPhoto']?.toString(),
    otherUserRole: j['otherUserRole']?.toString(),
    lastMessage: j['lastMessage']?.toString() ?? '',
    lastMessageAt: j['lastMessageAt'] != null
        ? DateTime.tryParse(j['lastMessageAt'].toString())
        : null,
    unread: (j['unread'] as num?)?.toInt() ?? 0,
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

class QlChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String text;
  final bool read;
  final DateTime createdAt;

  const QlChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.read,
    required this.createdAt,
  });

  factory QlChatMessage.fromJson(Map<String, dynamic> j) => QlChatMessage(
    id: j['id'] as String,
    roomId: j['roomId']?.toString() ?? '',
    senderId: j['senderId']?.toString() ?? '',
    senderName: j['senderName']?.toString() ?? '',
    text: j['text']?.toString() ?? '',
    read: j['read'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

// ── Service ──────────────────────────────────────────────────────────────────

class QlChatService {
  QlChatService(this._auth);

  final QuranLearningAuthService _auth;
  Dio get _dio => _auth.dio;

  Future<void> _ensureAuth() async {
    await _auth.ensureAuthTokenOnDio();
  }

  /// [peerRole] optional: `STUDENT` | `PARENT` | `TEACHER` — teachers filter contacts; rooms list filters by other user’s QL role.
  Future<List<QlContact>> getContacts({String? peerRole}) async {
    await _ensureAuth();
    final qp = <String, dynamic>{};
    if (peerRole != null && peerRole.isNotEmpty) {
      qp['peerRole'] = peerRole.toUpperCase();
    }
    final resp = await _dio.get<Map<String, dynamic>>(
      '/api/quran-learning/chat/contacts',
      queryParameters: qp.isEmpty ? null : qp,
    );
    final list = resp.data?['contacts'] as List<dynamic>? ?? [];
    return list
        .map((e) => QlContact.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<QlChatRoom>> getRooms({String? peerRole}) async {
    await _ensureAuth();
    final qp = <String, dynamic>{};
    if (peerRole != null && peerRole.isNotEmpty) {
      qp['peerRole'] = peerRole.toUpperCase();
    }
    final resp = await _dio.get<Map<String, dynamic>>(
      '/api/quran-learning/chat/rooms',
      queryParameters: qp.isEmpty ? null : qp,
    );
    final list = resp.data?['rooms'] as List<dynamic>? ?? [];
    return list
        .map((e) => QlChatRoom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> getOrCreateRoom(String targetUserId) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/quran-learning/chat/rooms',
      data: {'targetUserId': targetUserId},
    );
    return resp.data!;
  }

  Future<List<QlChatMessage>> getMessages(
    String roomId, {
    DateTime? since,
  }) async {
    await _ensureAuth();
    final resp = await _dio.get<List<dynamic>>(
      '/api/quran-learning/chat/rooms/$roomId/messages',
      queryParameters: since != null
          ? {'since': since.toIso8601String()}
          : null,
    );
    return (resp.data ?? [])
        .map((e) => QlChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<QlChatMessage> sendMessage({
    required String roomId,
    required String text,
  }) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/quran-learning/chat/rooms/$roomId/messages',
      data: {'text': text},
    );
    return QlChatMessage.fromJson(resp.data!);
  }

  Future<void> markRead(String roomId) async {
    await _ensureAuth();
    await _dio.patch('/api/quran-learning/chat/rooms/$roomId/read');
  }

  Stream<List<QlChatMessage>> pollMessages(
    String roomId, {
    Duration interval = const Duration(seconds: 3),
    DateTime? initialSince,
  }) {
    late StreamController<List<QlChatMessage>> controller;
    Timer? timer;
    DateTime? since = initialSince;
    bool active = false;

    Future<void> poll() async {
      if (active) return;
      active = true;
      try {
        final msgs = await getMessages(roomId, since: since);
        if (msgs.isNotEmpty) {
          since = msgs.last.createdAt;
          controller.add(msgs);
        }
      } catch (_) {
        // silent retry on next tick
      } finally {
        active = false;
      }
    }

    controller = StreamController<List<QlChatMessage>>(
      onListen: () {
        poll();
        timer = Timer.periodic(interval, (_) => poll());
      },
      onCancel: () {
        timer?.cancel();
        timer = null;
      },
    );
    return controller.stream;
  }
}
