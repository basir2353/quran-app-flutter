import 'dart:async';
import 'package:dio/dio.dart';

import '../../auth/data/auth_service.dart';

enum ChatType { recipientAdmin, recipientDonor }

extension ChatTypeX on ChatType {
  String get apiValue =>
      this == ChatType.recipientAdmin ? 'recipient_admin' : 'recipient_donor';
  String get label => this == ChatType.recipientAdmin ? 'Admin' : 'Donor';
}

/// One email the server confirmed belongs to an active, verified [User].
class RegisteredAppUserInfo {
  const RegisteredAppUserInfo({
    required this.email,
    required this.appDisplayName,
  });
  final String email;
  final String appDisplayName;

  factory RegisteredAppUserInfo.fromJson(Map<String, dynamic> j) =>
      RegisteredAppUserInfo(
        email: (j['email']?.toString() ?? '').trim().toLowerCase(),
        appDisplayName:
            j['appDisplayName']?.toString().trim().isNotEmpty == true
            ? j['appDisplayName'].toString().trim()
            : (j['email']?.toString().split('@').first ?? 'App user'),
      );
}

/// Phone digits the server matched to an active, verified [User]; [email] is used to open chat rooms.
class RegisteredAppUserByPhone {
  const RegisteredAppUserByPhone({
    required this.phoneDigits,
    required this.email,
    required this.appDisplayName,
  });
  final String phoneDigits;
  final String email;
  final String appDisplayName;

  factory RegisteredAppUserByPhone.fromJson(Map<String, dynamic> j) {
    final digits = (j['phone']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
    return RegisteredAppUserByPhone(
      phoneDigits: digits,
      email: (j['email']?.toString() ?? '').trim().toLowerCase(),
      appDisplayName: j['appDisplayName']?.toString().trim().isNotEmpty == true
          ? j['appDisplayName'].toString().trim()
          : 'App user',
    );
  }
}

class DonorInfo {
  final String donorName;
  final String donorEmail;

  /// True when [donorEmail] matches an active, verified [User] (registered app account).
  final bool registeredInApp;
  const DonorInfo({
    required this.donorName,
    required this.donorEmail,
    this.registeredInApp = false,
  });
  factory DonorInfo.fromJson(Map<String, dynamic> j) => DonorInfo(
    donorName: j['donorName']?.toString() ?? 'Donor',
    donorEmail: j['donorEmail']?.toString() ?? '',
    registeredInApp: j['registeredInApp'] == true,
  );
}

class ChatRoom {
  final String id;
  final String type;
  final String recipientId;
  final String recipientName;
  final String? donorEmail;
  final String? donorName;
  final String status;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadByAdmin;
  final int unreadByRecipient;
  final DateTime createdAt;

  const ChatRoom({
    required this.id,
    required this.type,
    required this.recipientId,
    required this.recipientName,
    this.donorEmail,
    this.donorName,
    required this.status,
    required this.lastMessage,
    this.lastMessageAt,
    required this.unreadByAdmin,
    required this.unreadByRecipient,
    required this.createdAt,
  });

  String? get recipient => recipientName.isNotEmpty ? recipientName : null;

  factory ChatRoom.fromJson(Map<String, dynamic> j) => ChatRoom(
    id: j['id'] as String,
    type: j['type'] as String? ?? '',
    recipientId: j['recipientId'] as String? ?? '',
    recipientName:
        (j['recipient'] as Map<String, dynamic>?)?['name']?.toString() ?? '',
    donorEmail: j['donorEmail']?.toString(),
    donorName: j['donorName']?.toString(),
    status: j['status'] as String? ?? 'open',
    lastMessage: j['lastMessage'] as String? ?? '',
    lastMessageAt: j['lastMessageAt'] != null
        ? DateTime.tryParse(j['lastMessageAt'].toString())
        : null,
    unreadByAdmin: (j['unreadByAdmin'] as num?)?.toInt() ?? 0,
    unreadByRecipient: (j['unreadByRecipient'] as num?)?.toInt() ?? 0,
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

class ChatMessage {
  final String id;
  final String roomId;
  final String text;
  final String senderId;
  final String senderName;
  final String senderType;
  final DateTime createdAt;
  final bool read;

  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.senderType,
    required this.createdAt,
    required this.read,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    roomId: j['roomId'] as String? ?? '',
    text: j['text'] as String? ?? '',
    senderId: j['senderId'] as String? ?? '',
    senderName: j['senderName'] as String? ?? '',
    senderType: j['senderType'] as String? ?? 'admin',
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
    read: j['read'] as bool? ?? false,
  );
}

/// Chat API — uses [AuthService.dio] so beneficiary / member JWT is sent on every request.
class ChatService {
  ChatService(this._auth);

  final AuthService _auth;

  Dio get _dio => _auth.dio;

  Future<void> _ensureAuth() async {
    final token = await _auth.getStoredToken();
    if (token != null && token.isNotEmpty) {
      _auth.setAuthToken(token);
    }
  }

  // ── Fetch donors for a recipient ─────────────────────────────────────────

  Future<List<DonorInfo>> getDonors(String recipientId) async {
    await _ensureAuth();
    final resp = await _dio.get<List<dynamic>>('/api/chat/donors/$recipientId');
    return (resp.data ?? [])
        .map((e) => DonorInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Beneficiary only — returns app users among the given emails (max 500 per call).
  Future<List<RegisteredAppUserInfo>> checkRegisteredEmails(
    List<String> emails,
  ) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat/recipient/check-registered-emails',
      data: {'emails': emails},
    );
    final list = resp.data?['registered'] as List<dynamic>? ?? [];
    return list
        .map((e) => RegisteredAppUserInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Beneficiary only — matches normalized phone digits to [User.phone] (max 500 per call).
  Future<List<RegisteredAppUserByPhone>> checkRegisteredPhones(
    List<String> phones,
  ) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat/recipient/check-registered-phones',
      data: {'phones': phones},
    );
    final list = resp.data?['registered'] as List<dynamic>? ?? [];
    return list
        .map(
          (e) => RegisteredAppUserByPhone.fromJson(e as Map<String, dynamic>),
        )
        .toList();
  }

  /// Donor only — active Sadaqa beneficiaries whose portal phone/email match contact hints.
  Future<List<Map<String, dynamic>>> matchBeneficiariesFromContacts({
    required List<String> phones,
    required List<String> emails,
  }) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat/donor/match-beneficiaries-from-contacts',
      data: {'phones': phones, 'emails': emails},
    );
    final list = resp.data?['matches'] as List<dynamic>? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ── Get or create a room ──────────────────────────────────────────────────

  Future<ChatRoom> getOrCreateRoom({
    required String recipientId,
    required ChatType type,
    String? donorEmail,
    String? donorName,
  }) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat/rooms',
      data: {
        'recipientId': recipientId,
        'type': type.apiValue,
        if (donorEmail != null) 'donorEmail': donorEmail,
        if (donorName != null) 'donorName': donorName,
      },
    );
    return ChatRoom.fromJson(resp.data!);
  }

  // ── Load all messages (optionally since a timestamp) ──────────────────────

  Future<List<ChatMessage>> getMessages(
    String roomId, {
    DateTime? since,
  }) async {
    await _ensureAuth();
    final resp = await _dio.get<List<dynamic>>(
      '/api/chat/rooms/$roomId/messages',
      queryParameters: since != null
          ? {'since': since.toIso8601String()}
          : null,
    );
    return (resp.data ?? [])
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Send a message ────────────────────────────────────────────────────────

  Future<ChatMessage> sendMessage({
    required String roomId,
    required String senderId,
    required String senderName,
    required String senderType,
    required String text,
  }) async {
    await _ensureAuth();
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat/rooms/$roomId/messages',
      data: {
        'text': text,
        'senderId': senderId,
        'senderName': senderName,
        'senderType': senderType,
      },
    );
    return ChatMessage.fromJson(resp.data!);
  }

  // ── Get rooms for a donor (by email) ─────────────────────────────────────

  Future<List<ChatRoom>> getDonorRooms(String donorEmail) async {
    await _ensureAuth();
    final resp = await _dio.get<List<dynamic>>(
      '/api/chat/rooms/by-donor',
      queryParameters: {'donorEmail': donorEmail.toLowerCase()},
    );
    return (resp.data ?? [])
        .map((e) => ChatRoom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Beneficiary JWT — donor chat rooms for this recipient (server scopes by token).
  Future<List<ChatRoom>> getRecipientDonorRooms() async {
    await _ensureAuth();
    final resp = await _dio.get<List<dynamic>>(
      '/api/chat/rooms',
      queryParameters: {'type': 'recipient_donor'},
    );
    return (resp.data ?? [])
        .map((e) => ChatRoom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── Get public recipient list ─────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getPublicRecipients() async {
    await _ensureAuth();
    final resp = await _dio.get<Map<String, dynamic>>(
      '/api/sadaqa/recipients/public',
    );
    final data = resp.data ?? {};
    final list = data['recipients'] as List<dynamic>? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ── Mark messages as read ─────────────────────────────────────────────────

  Future<void> markRead(String roomId, {required String by}) async {
    await _ensureAuth();
    await _dio.patch('/api/chat/rooms/$roomId/read', data: {'by': by});
  }

  // ── Polling stream ────────────────────────────────────────────────────────

  /// Polls for new messages every [interval]. Emits only truly new messages
  /// (those whose createdAt is after the last one seen).
  Stream<List<ChatMessage>> pollMessages(
    String roomId, {
    Duration interval = const Duration(seconds: 3),
    DateTime? initialSince,
  }) {
    late StreamController<List<ChatMessage>> controller;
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
        // silent — will retry on next tick
      } finally {
        active = false;
      }
    }

    controller = StreamController<List<ChatMessage>>(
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

  /// Polls the total unread-by-recipient count across all donor rooms
  /// for [recipientId]. Emits 0 when there are no rooms or on error.
  Stream<int> pollDonorUnreadTotal(
    String recipientId, {
    Duration interval = const Duration(seconds: 5),
  }) {
    late StreamController<int> controller;
    Timer? timer;

    Future<void> poll() async {
      try {
        await _ensureAuth();
        final resp = await _dio.get<List<dynamic>>(
          '/api/chat/rooms',
          queryParameters: {
            'recipientId': recipientId,
            'type': 'recipient_donor',
          },
        );
        final rooms = (resp.data ?? [])
            .map((e) => ChatRoom.fromJson(e as Map<String, dynamic>))
            .toList();
        final total = rooms.fold<int>(0, (sum, r) => sum + r.unreadByRecipient);
        controller.add(total);
      } catch (_) {}
    }

    controller = StreamController<int>(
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

  /// Polls for room metadata WITHOUT creating the room.
  /// Only emits when the room actually exists (has been opened at least once).
  Stream<ChatRoom> pollRoom(
    String recipientId,
    ChatType type, {
    Duration interval = const Duration(seconds: 5),
  }) {
    late StreamController<ChatRoom> controller;
    Timer? timer;

    Future<void> poll() async {
      try {
        await _ensureAuth();
        final resp = await _dio.get<dynamic>(
          '/api/chat/rooms/peek',
          queryParameters: {'recipientId': recipientId, 'type': type.apiValue},
        );
        if (resp.data != null && resp.data is Map<String, dynamic>) {
          controller.add(ChatRoom.fromJson(resp.data as Map<String, dynamic>));
        }
      } catch (_) {}
    }

    controller = StreamController<ChatRoom>(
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
