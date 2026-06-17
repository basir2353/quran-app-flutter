import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/network/auth_api_config.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';

// ── Data models ───────────────────────────────────────────────────────────────

class _SupportRoom {
  final String id;
  final String subject;
  final String status;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadByUser;

  const _SupportRoom({
    required this.id,
    required this.subject,
    required this.status,
    required this.lastMessage,
    this.lastMessageAt,
    required this.unreadByUser,
  });

  factory _SupportRoom.fromJson(Map<String, dynamic> j) => _SupportRoom(
    id: j['id'] as String,
    subject: j['subject'] as String? ?? 'Support',
    status: j['status'] as String? ?? 'waiting',
    lastMessage: j['lastMessage'] as String? ?? '',
    lastMessageAt: j['lastMessageAt'] != null
        ? DateTime.tryParse(j['lastMessageAt'].toString())
        : null,
    unreadByUser: (j['unreadByUser'] as num?)?.toInt() ?? 0,
  );
}

class _SupportMessage {
  final String id;
  final String text;
  final String senderId;
  final String senderName;
  final String senderType; // "user" | "admin"
  final DateTime createdAt;

  const _SupportMessage({
    required this.id,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.senderType,
    required this.createdAt,
  });

  factory _SupportMessage.fromJson(Map<String, dynamic> j) => _SupportMessage(
    id: j['id'] as String,
    text: j['text'] as String? ?? '',
    senderId: j['senderId'] as String? ?? '',
    senderName: j['senderName'] as String? ?? '',
    senderType: j['senderType'] as String? ?? 'admin',
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

// ── Service ───────────────────────────────────────────────────────────────────

class _UserSupportService {
  _UserSupportService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: '${AuthApiConfig.baseUrl}/api/user-support',
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
  }

  late final Dio _dio;

  Future<_SupportRoom> getOrCreateRoom(
    String userId, {
    String subject = 'Support',
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/rooms',
      data: {'userId': userId, 'subject': subject},
    );
    return _SupportRoom.fromJson(resp.data!);
  }

  Future<List<_SupportMessage>> getMessages(
    String roomId, {
    DateTime? since,
  }) async {
    final resp = await _dio.get<List<dynamic>>(
      '/rooms/$roomId/messages',
      queryParameters: since != null
          ? {'since': since.toIso8601String()}
          : null,
    );
    return (resp.data ?? [])
        .map((e) => _SupportMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<_SupportMessage> sendMessage({
    required String roomId,
    required String senderId,
    required String senderName,
    required String text,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/rooms/$roomId/messages',
      data: {
        'text': text,
        'senderId': senderId,
        'senderName': senderName,
        'senderType': 'user',
      },
    );
    return _SupportMessage.fromJson(resp.data!);
  }

  Future<void> markRead(String roomId) async {
    await _dio.patch('/rooms/$roomId/read', data: {'by': 'user'});
  }

  Stream<List<_SupportMessage>> pollMessages(
    String roomId, {
    Duration interval = const Duration(seconds: 3),
    DateTime? initialSince,
  }) {
    late StreamController<List<_SupportMessage>> controller;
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
      } finally {
        active = false;
      }
    }

    controller = StreamController<List<_SupportMessage>>(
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

// ── Screen ────────────────────────────────────────────────────────────────────

/// Chat screen for regular app users to talk with the admin/support team.
class UserSupportChatScreen extends ConsumerStatefulWidget {
  const UserSupportChatScreen({super.key});

  @override
  ConsumerState<UserSupportChatScreen> createState() =>
      _UserSupportChatScreenState();
}

class _UserSupportChatScreenState extends ConsumerState<UserSupportChatScreen> {
  final _service = _UserSupportService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  final List<_SupportMessage> _messages = [];
  final Set<String> _messageIds = {};

  StreamSubscription<List<_SupportMessage>>? _pollSub;

  String? _roomId;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  String _userId = '';
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _pollSub?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final user = await ref.read(authUserProvider.future);
      _userId = user?['id']?.toString() ?? '';
      final first = user?['firstName']?.toString().trim() ?? '';
      final last = user?['lastName']?.toString().trim() ?? '';
      final display = user?['name']?.toString().trim() ?? '';
      _userName = display.isNotEmpty
          ? display
          : '$first $last'.trim().isNotEmpty
          ? '$first $last'.trim()
          : user?['email']?.toString() ?? 'User';

      if (_userId.isEmpty) {
        if (mounted)
          setState(() {
            _error = 'Please log in to access support.';
            _loading = false;
          });
        return;
      }

      final room = await _service.getOrCreateRoom(_userId);
      _roomId = room.id;

      final msgs = await _service.getMessages(room.id);
      if (mounted) {
        _addMessages(msgs);
        setState(() => _loading = false);
        _scrollToBottom();
        _service.markRead(room.id);
        _startPolling(since: msgs.isNotEmpty ? msgs.last.createdAt : null);
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _error = 'Could not connect. Please try again.';
          _loading = false;
        });
    }
  }

  void _addMessages(List<_SupportMessage> msgs) {
    final fresh = msgs.where((m) => _messageIds.add(m.id)).toList();
    if (fresh.isEmpty) return;
    setState(() => _messages.addAll(fresh));
  }

  void _startPolling({DateTime? since}) {
    if (_roomId == null) return;
    _pollSub = _service.pollMessages(_roomId!, initialSince: since).listen((
      newMsgs,
    ) {
      if (!mounted) return;
      _addMessages(newMsgs);
      _scrollToBottom();
      _service.markRead(_roomId!);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending || _roomId == null) return;
    setState(() => _sending = true);
    _controller.clear();
    try {
      final msg = await _service.sendMessage(
        roomId: _roomId!,
        senderId: _userId,
        senderName: _userName,
        text: text,
      );
      if (mounted) {
        _addMessages([msg]);
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) {
        _controller.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to send. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 200,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return DateFormat('HH:mm').format(local);
    }
    return DateFormat('d MMM HH:mm').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.backgroundColor;
    final surface = context.surfaceColor;
    final heading = context.textPrimary;
    final muted = context.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: heading,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Column(
          children: [
            Text(
              'Support',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: heading,
              ),
            ),
            Text(
              'We\'re here to help',
              style: TextStyle(fontSize: 11, color: AppColors.primary),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: heading.withValues(alpha: 0.08),
          ),
        ),
      ),
      body: ResponsiveMaxWidth(
        child: _loading
            ? Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2.5,
                ),
              )
            : _error != null
            ? _buildError()
            : Column(
                children: [
                  Expanded(child: _buildMessages(heading, muted, surface)),
                  _buildInputBar(surface, heading),
                ],
              ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 52,
              color: AppColors.primary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textPrimary, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _init();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(Color heading, Color muted, Color surface) {
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: AppColors.primary,
                  size: 36,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'How can we help?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: heading,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Send us a message and our team will get back to you as soon as possible.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, height: 1.45, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final msg = _messages[i];
        final isMe = msg.senderType == 'user';
        return _Bubble(
          text: msg.text,
          isMe: isMe,
          time: _formatTime(msg.createdAt),
          senderName: msg.senderName,
          surface: surface,
          heading: heading,
          muted: muted,
        );
      },
    );
  }

  Widget _buildInputBar(Color surface, Color heading) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + bottom),
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: heading.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              style: TextStyle(color: heading, fontSize: 15),
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 5,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'Type a message…',
                hintStyle: TextStyle(
                  color: heading.withValues(alpha: 0.4),
                  fontSize: 15,
                ),
                filled: true,
                fillColor: heading.withValues(alpha: 0.06),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _sending ? null : _send,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Bubble ─────────────────────────────────────────────────────────────────────

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.isMe,
    required this.time,
    required this.senderName,
    required this.surface,
    required this.heading,
    required this.muted,
  });

  final String text, time, senderName;
  final bool isMe;
  final Color surface, heading, muted;

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMe ? AppColors.primary : surface;
    final textColor = isMe ? Colors.white : heading;

    return Padding(
      padding: EdgeInsets.only(
        bottom: 10,
        left: isMe ? 48 : 0,
        right: isMe ? 0 : 48,
      ),
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (!isMe)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                senderName.isNotEmpty ? senderName : 'Support',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: isMe
                    ? const Radius.circular(16)
                    : const Radius.circular(4),
                bottomRight: isMe
                    ? const Radius.circular(4)
                    : const Radius.circular(16),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              text,
              style: TextStyle(color: textColor, fontSize: 15, height: 1.4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
            child: Text(
              time,
              style: TextStyle(
                fontSize: 10,
                color: muted.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
