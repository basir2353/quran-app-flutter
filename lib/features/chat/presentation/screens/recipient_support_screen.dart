import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/chat_service.dart';
import '../providers/chat_providers.dart';
import 'chat_room_screen.dart';
import 'recipient_donor_list_screen.dart';

// Re-export so recipient_portal_screen can import just this file if needed.

/// Recipient Support tab — two options: Chat with Admin / Chat with Donor
class RecipientSupportScreen extends ConsumerStatefulWidget {
  const RecipientSupportScreen({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  ConsumerState<RecipientSupportScreen> createState() =>
      _RecipientSupportScreenState();
}

class _RecipientSupportScreenState
    extends ConsumerState<RecipientSupportScreen> {
  bool _loadingAdmin = false;
  bool _loadingDonor = false;

  String get _recipientId => widget.user['id']?.toString() ?? '';
  String get _recipientName => widget.user['name']?.toString() ?? 'Recipient';

  // ── Open admin chat ───────────────────────────────────────────────────────

  Future<void> _openAdminChat() async {
    setState(() => _loadingAdmin = true);
    try {
      final room = await ref
          .read(chatServiceProvider)
          .getOrCreateRoom(
            recipientId: _recipientId,
            type: ChatType.recipientAdmin,
          );
      if (!mounted) return;
      await _pushChat(room, ChatType.recipientAdmin);
    } catch (_) {
      _showError();
    } finally {
      if (mounted) setState(() => _loadingAdmin = false);
    }
  }

  // ── Open donor chat — full-screen donor list, then chat with selected donor ─

  Future<void> _openDonorChat() async {
    setState(() => _loadingDonor = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RecipientDonorListScreen(
            recipientId: _recipientId,
            recipientName: _recipientName,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingDonor = false);
    }
  }

  Future<void> _pushChat(
    ChatRoom room,
    ChatType type, {
    String? donorName,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(
          roomId: room.id,
          chatType: type,
          recipientId: _recipientId,
          recipientName: _recipientName,
          chatTitle: type == ChatType.recipientAdmin
              ? 'Chat with Admin'
              : 'Chat with ${donorName ?? 'Donor'}',
        ),
      ),
    );
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open chat. Please try again.'),
        duration: Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final surface = context.surfaceColor;

    // Unread counts from the shared StreamProviders (same instances used in portal)
    final adminUnread =
        ref
            .watch(chatAdminRoomProvider(_recipientId))
            .valueOrNull
            ?.unreadByRecipient ??
        0;
    final donorUnread =
        ref.watch(chatDonorUnreadProvider(_recipientId)).valueOrNull ?? 0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(
          'Support',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: heading,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "Choose who you'd like to message.",
          style: TextStyle(fontSize: 14, color: muted, height: 1.4),
        ),
        const SizedBox(height: 24),

        // ── Chat with Admin ──────────────────────────────────────────────
        _ChatOptionCard(
          icon: Icons.admin_panel_settings_outlined,
          title: 'Chat with Admin',
          subtitle:
              'Ask your organisation about your programme,\ndocuments or account.',
          color: accent,
          loading: _loadingAdmin,
          badgeCount: adminUnread,
          onTap: _openAdminChat,
          roomStream: ref
              .read(chatServiceProvider)
              .pollRoom(_recipientId, ChatType.recipientAdmin),
          heading: heading,
          muted: muted,
          surface: surface,
          accent: accent,
        ),

        const SizedBox(height: 16),

        // ── Chat with Donor ──────────────────────────────────────────────
        _ChatOptionCard(
          icon: Icons.volunteer_activism_outlined,
          title: 'Chat with Donor',
          subtitle:
              'Send a message of thanks or ask your donors\nabout upcoming support.',
          color: const Color(0xFF5A7A8A),
          loading: _loadingDonor,
          badgeCount: donorUnread,
          onTap: _openDonorChat,
          roomStream: const Stream.empty(),
          heading: heading,
          muted: muted,
          surface: surface,
          accent: accent,
        ),

        const SizedBox(height: 32),
        Divider(color: heading.withValues(alpha: 0.08)),
        const SizedBox(height: 16),
        Text(
          "Your messages are reviewed by your organisation's admin team. For urgent matters please contact them directly.",
          style: TextStyle(
            fontSize: 12,
            color: muted.withValues(alpha: 0.8),
            height: 1.45,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ── Chat option card ──────────────────────────────────────────────────────────

class _ChatOptionCard extends StatelessWidget {
  const _ChatOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.loading,
    required this.badgeCount,
    required this.onTap,
    required this.roomStream,
    required this.heading,
    required this.muted,
    required this.surface,
    required this.accent,
  });

  final IconData icon;
  final String title, subtitle;
  final Color color, heading, muted, surface, accent;
  final bool loading;
  final int badgeCount;
  final VoidCallback onTap;
  final Stream<ChatRoom> roomStream;

  String _formatShort(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return DateFormat('HH:mm').format(dt);
    }
    return DateFormat('d MMM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = Theme.of(
      context,
    ).colorScheme.outline.withValues(alpha: isDark ? 0.2 : 0.12);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
                spreadRadius: -2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Icon with red-dot badge overlay when there are unread messages
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(icon, color: color, size: 24),
                        ),
                        if (badgeCount > 0)
                          Positioned(
                            top: -4,
                            right: -4,
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                badgeCount > 99 ? '99+' : '$badgeCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: heading,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (loading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color,
                        ),
                      )
                    else
                      Icon(
                        Icons.chevron_right_rounded,
                        color: muted.withValues(alpha: 0.6),
                      ),
                  ],
                ),

                // Live last-message preview (admin room only; donor card has multiple rooms)
                StreamBuilder<ChatRoom>(
                  stream: roomStream,
                  builder: (context, snap) {
                    if (!snap.hasData) return const SizedBox.shrink();
                    final room = snap.data!;
                    if (room.lastMessage.isEmpty)
                      return const SizedBox.shrink();
                    final unread = room.unreadByRecipient;
                    final timeStr = room.lastMessageAt != null
                        ? _formatShort(room.lastMessageAt!.toLocal())
                        : '';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: heading.withValues(alpha: 0.07),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                room.lastMessage.length > 60
                                    ? '${room.lastMessage.substring(0, 60)}…'
                                    : room.lastMessage,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: unread > 0 ? heading : muted,
                                  fontWeight: unread > 0
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (unread > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$unread',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: muted.withValues(alpha: 0.7),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
