import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../data/chat_service.dart';
import '../providers/chat_providers.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.roomId,
    required this.chatType,
    required this.recipientId,
    required this.recipientName,
    this.chatTitle,
    this.senderType = 'recipient',
  });

  final String roomId;
  final ChatType chatType;
  final String recipientId;
  final String recipientName;

  /// Override the AppBar title (e.g. "Chat with Hassan").
  final String? chatTitle;

  /// Who is sending in this session: 'recipient' | 'donor' | 'admin'.
  /// Determines bubble alignment and senderType on outgoing messages.
  final String senderType;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  final Set<String> _messageIds = {};
  StreamSubscription<List<ChatMessage>>? _pollSub;
  bool _sending = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    try {
      final msgs = await ref
          .read(chatServiceProvider)
          .getMessages(widget.roomId);
      if (mounted) {
        _addMessages(msgs);
        setState(() => _loading = false);
        _scrollToBottom();
        _startPolling(since: msgs.isNotEmpty ? msgs.last.createdAt : null);
        // Mark messages as read by whoever opened this screen
        final markBy = widget.senderType == 'donor' ? 'admin' : 'recipient';
        ref.read(chatServiceProvider).markRead(widget.roomId, by: markBy);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Adds [msgs] to the list, skipping any already present (dedup by id).
  void _addMessages(List<ChatMessage> msgs) {
    final fresh = msgs.where((m) => _messageIds.add(m.id)).toList();
    if (fresh.isEmpty) return;
    setState(() => _messages.addAll(fresh));
  }

  void _startPolling({DateTime? since}) {
    _pollSub = ref
        .read(chatServiceProvider)
        .pollMessages(widget.roomId, initialSince: since)
        .listen((newMsgs) {
          if (!mounted) return;
          _addMessages(newMsgs);
          _scrollToBottom();
        });
  }

  @override
  void dispose() {
    _pollSub?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _controller.clear();
    try {
      final msg = await ref
          .read(chatServiceProvider)
          .sendMessage(
            roomId: widget.roomId,
            senderId: widget.recipientId,
            senderName: widget.recipientName,
            senderType: widget.senderType,
            text: text,
          );
      if (mounted) {
        _addMessages([msg]);
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        _controller.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Send failed. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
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
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final surface = context.surfaceColor;
    final title =
        widget.chatTitle ??
        (widget.chatType == ChatType.recipientAdmin
            ? 'Chat with Admin'
            : 'Chat with Donor');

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
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: heading,
              ),
            ),
            Text(
              'Online',
              style: TextStyle(
                fontSize: 11,
                color: accent,
                fontWeight: FontWeight.w500,
              ),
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
        child: Column(
          children: [
            Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      color: accent,
                      strokeWidth: 2.5,
                    ),
                  )
                : _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 48,
                            color: muted.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No messages yet.\nStart the conversation below.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final msg = _messages[i];
                      final isMe = msg.senderType == widget.senderType;
                      return _ChatBubble(
                        text: msg.text,
                        isMe: isMe,
                        time: _formatTime(msg.createdAt),
                        senderName: msg.senderName,
                        accent: accent,
                        heading: heading,
                        muted: muted,
                        surface: surface,
                      );
                    },
                  ),
          ),
            _InputBar(
              controller: _controller,
              sending: _sending,
              onSend: _send,
              accent: accent,
              heading: heading,
              surface: surface,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Bubble ────────────────────────────────────────────────────────────────────

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.text,
    required this.isMe,
    required this.time,
    required this.senderName,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
  });

  final String text, time, senderName;
  final bool isMe;
  final Color accent, heading, muted, surface;

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMe ? accent : surface;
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
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent,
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

// ── Input bar ─────────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.accent,
    required this.heading,
    required this.surface,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final Color accent, heading, surface;

  @override
  Widget build(BuildContext context) {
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
              controller: controller,
              style: TextStyle(color: heading, fontSize: 15),
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 5,
              onSubmitted: (_) => onSend(),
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
            color: accent,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: sending ? null : onSend,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: sending
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: const AlwaysStoppedAnimation(
                            Colors.white,
                          ),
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
