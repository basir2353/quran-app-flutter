import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/data/ql_chat_service.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

class QlChatConversationsScreen extends ConsumerStatefulWidget {
  const QlChatConversationsScreen({super.key, this.embedded = false});

  /// When `true`, renders only the inbox (no [Scaffold] app bar or FAB). Use inside Quran Learning shell tabs.
  final bool embedded;

  @override
  ConsumerState<QlChatConversationsScreen> createState() =>
      _QlChatConversationsScreenState();
}

class _QlChatConversationsScreenState
    extends ConsumerState<QlChatConversationsScreen> {
  /// For teachers only: which inbox (`STUDENT` vs `PARENT`).
  String _teacherPeer = 'STUDENT';
  bool _syncedRoutePeer = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_syncedRoutePeer || widget.embedded) return;
    _syncedRoutePeer = true;
    final q = GoRouterState.of(
      context,
    ).uri.queryParameters['peerRole']?.toUpperCase();
    if (q == 'STUDENT' || q == 'PARENT') {
      setState(() => _teacherPeer = q!);
    }
  }

  String? _qlRoleFromUser(Map<String, dynamic>? user) {
    final ql = user?['quranLearningProfile'];
    if (ql is! Map) return null;
    return ql['role']?.toString();
  }

  /// API peer filter for rooms + new-chat contacts.
  String? _peerForApi(String? qlRole) {
    final r = (qlRole ?? '').toUpperCase();
    if (r == 'TEACHER') return _teacherPeer;
    if (r == 'PARENT' || r == 'STUDENT') return 'TEACHER';
    return null;
  }

  String _emptySubtitle(String? qlRole) {
    final r = (qlRole ?? '').toUpperCase();
    if (r == 'TEACHER') {
      return _teacherPeer == 'PARENT'
          ? 'Tap compose to start a chat with a parent.'
          : 'Tap compose to start a chat with a student.';
    }
    if (r == 'PARENT') {
      return 'Tap compose to message a teacher from your child’s courses.';
    }
    if (r == 'STUDENT') {
      return 'Tap compose to message a teacher from your courses.';
    }
    return 'Tap the compose button to start a new chat.';
  }

  String _emptyTitle(String? qlRole) {
    final r = (qlRole ?? '').toUpperCase();
    if (r == 'TEACHER') {
      return _teacherPeer == 'PARENT'
          ? 'No parent conversations yet'
          : 'No student conversations yet';
    }
    return 'No conversations yet';
  }

  void _showNewChatSheet(BuildContext ctx, String? contactsPeer) {
    final user = ref.read(quranLearningUserProvider).valueOrNull;
    final qlRole = _qlRoleFromUser(user);
    final sheetTitle = switch ((qlRole ?? '').toUpperCase()) {
      'TEACHER' when contactsPeer == 'PARENT' => 'Chat with parent',
      'TEACHER' => 'Chat with student',
      'PARENT' || 'STUDENT' => 'Chat with teacher',
      _ => 'New conversation',
    };
    final emptyMsg = switch ((qlRole ?? '').toUpperCase()) {
      'TEACHER' when contactsPeer == 'PARENT' =>
        'No parents are linked to your students yet.',
      'TEACHER' => 'No students are enrolled in your courses yet.',
      'PARENT' =>
        'No teachers found yet. Teachers appear when your children are enrolled.',
      'STUDENT' =>
        'No teachers found yet. Teachers appear when you enroll in a course.',
      _ => 'No contacts available.',
    };

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NewChatSheet(
        contactsPeer: contactsPeer,
        sheetTitle: sheetTitle,
        emptyMessage: emptyMsg,
        onContactSelected: (contact) async {
          Navigator.of(ctx).pop();
          try {
            final service = ref.read(qlChatServiceProvider);
            final roomData = await service.getOrCreateRoom(contact.id);
            ref.read(qlChatRoomsTickProvider.notifier).state++;
            if (mounted) {
              context.push(
                '/quran-learning/chat/room',
                extra: {
                  'roomId': roomData['id'] as String,
                  'targetName': contact.name,
                  'targetUserId': contact.id,
                },
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to open chat: $e'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        },
      ),
    );
  }

  void _openRoom(QlChatRoom room) {
    context.push(
      '/quran-learning/chat/room',
      extra: {
        'roomId': room.id,
        'targetName': room.otherUserName,
        'targetUserId': room.otherUserId,
      },
    );
  }

  Widget _inboxColumn({
    required BuildContext context,
    required String? qlRole,
    required String? peer,
    required AsyncValue<List<QlChatRoom>> roomsAsync,
    required Color heading,
    required Color muted,
    required Color accent,
    required Color surface,
    required bool compactTopPadding,
  }) {
    final topPad = compactTopPadding ? 8.0 : 12.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((qlRole ?? '').toUpperCase() == 'TEACHER') ...[
          Padding(
            padding: EdgeInsets.fromLTRB(16, topPad, 16, 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'STUDENT',
                  label: Text('Students'),
                  icon: Icon(Icons.school_outlined, size: 18),
                ),
                ButtonSegment<String>(
                  value: 'PARENT',
                  label: Text('Parents'),
                  icon: Icon(Icons.family_restroom_outlined, size: 18),
                ),
              ],
              selected: {_teacherPeer},
              onSelectionChanged: (Set<String> s) {
                final v = s.first;
                setState(() => _teacherPeer = v);
              },
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.resolveWith((st) {
                  if (st.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return heading;
                }),
                backgroundColor: WidgetStateProperty.resolveWith((st) {
                  if (st.contains(WidgetState.selected)) {
                    return accent;
                  }
                  return surface;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              _teacherPeer == 'PARENT'
                  ? 'Chat with parent'
                  : 'Chat with student',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ),
        ],
        if ((qlRole ?? '').toUpperCase() == 'PARENT' ||
            (qlRole ?? '').toUpperCase() == 'STUDENT') ...[
          Padding(
            padding: EdgeInsets.fromLTRB(16, topPad, 16, 4),
            child: Material(
              color: surface,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                leading: Icon(Icons.support_agent_rounded, color: accent),
                title: Text(
                  'Chat with teacher',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: heading,
                    fontSize: 16,
                  ),
                ),
                subtitle: Text(
                  (qlRole ?? '').toUpperCase() == 'PARENT'
                      ? 'Message teachers from your children’s courses.'
                      : 'Message teachers from your enrolled courses.',
                  style: TextStyle(fontSize: 13, height: 1.35, color: muted),
                ),
              ),
            ),
          ),
        ],
        Expanded(
          child: roomsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
            ),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: muted.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Could not load conversations.\nPull down to retry.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
            data: (rooms) {
              if (rooms.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 56,
                          color: muted.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _emptyTitle(qlRole),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _emptySubtitle(qlRole),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: muted,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                color: accent,
                onRefresh: () async {
                  ref.read(qlChatRoomsTickProvider.notifier).state++;
                  await ref.read(qlChatRoomsProvider(peer).future);
                },
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: rooms.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    indent: 76,
                    color: heading.withValues(alpha: 0.06),
                  ),
                  itemBuilder: (context, i) => _ConversationTile(
                    room: rooms[i],
                    heading: heading,
                    muted: muted,
                    accent: accent,
                    surface: surface,
                    onTap: () => _openRoom(rooms[i]),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = context.backgroundColor;
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final surface = context.surfaceColor;

    final userAsync = ref.watch(quranLearningUserProvider);

    return userAsync.when(
      loading: () => widget.embedded
          ? Center(child: CircularProgressIndicator(color: accent))
          : Scaffold(
              backgroundColor: bg,
              appBar: AppBar(
                backgroundColor: bg,
                foregroundColor: heading,
                title: const Text('Messages'),
              ),
              body: Center(child: CircularProgressIndicator(color: accent)),
            ),
      error: (_, _) => widget.embedded
          ? const Center(child: Text('Could not load profile'))
          : Scaffold(
              backgroundColor: bg,
              appBar: AppBar(
                backgroundColor: bg,
                title: const Text('Messages'),
              ),
              body: const Center(child: Text('Could not load profile')),
            ),
      data: (user) {
        final qlRole = _qlRoleFromUser(user);
        final peer = _peerForApi(qlRole);
        final roomsAsync = ref.watch(qlChatRoomsProvider(peer));

        final inbox = _inboxColumn(
          context: context,
          qlRole: qlRole,
          peer: peer,
          roomsAsync: roomsAsync,
          heading: heading,
          muted: muted,
          accent: accent,
          surface: surface,
          compactTopPadding: widget.embedded,
        );

        if (widget.embedded) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Messages',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: heading,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showNewChatSheet(context, peer),
                      tooltip: 'New conversation',
                      icon: Icon(Icons.edit_rounded, color: accent, size: 22),
                    ),
                  ],
                ),
              ),
              Expanded(child: inbox),
            ],
          );
        }

        return Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            foregroundColor: heading,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            title: Text(
              'Messages',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: heading,
              ),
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
          floatingActionButton: FloatingActionButton(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            onPressed: () => _showNewChatSheet(context, peer),
            child: const Icon(Icons.edit_rounded, size: 22),
          ),
          body: ResponsiveMaxWidth(child: inbox),
        );
      },
    );
  }
}

// ── Conversation tile ────────────────────────────────────────────────────────

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.room,
    required this.heading,
    required this.muted,
    required this.accent,
    required this.surface,
    required this.onTap,
  });

  final QlChatRoom room;
  final Color heading, muted, accent, surface;
  final VoidCallback onTap;

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return DateFormat('HH:mm').format(local);
    }
    if (now.difference(local).inDays < 7) {
      return DateFormat('EEE').format(local);
    }
    return DateFormat('d MMM').format(local);
  }

  String _roleLabel(String? role) {
    if (role == null) return '';
    switch (role.toUpperCase()) {
      case 'TEACHER':
        return 'Teacher';
      case 'STUDENT':
        return 'Student';
      case 'PARENT':
        return 'Parent';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = resolveImageUrl(room.otherUserPhoto);
    final hasUnread = room.unread > 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: accent.withValues(alpha: 0.15),
              backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
              child: photoUrl == null
                  ? Text(
                      room.otherUserName.isNotEmpty
                          ? room.otherUserName[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          room.otherUserName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: hasUnread
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: heading,
                          ),
                        ),
                      ),
                      if (room.lastMessageAt != null)
                        Text(
                          _formatTime(room.lastMessageAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: hasUnread
                                ? accent
                                : muted.withValues(alpha: 0.6),
                            fontWeight: hasUnread
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (_roleLabel(room.otherUserRole).isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _roleLabel(room.otherUserRole),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          room.lastMessage.isNotEmpty
                              ? room.lastMessage
                              : 'No messages yet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: hasUnread
                                ? heading
                                : muted.withValues(alpha: 0.65),
                            fontWeight: hasUnread
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            room.unread > 99 ? '99+' : '${room.unread}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── New chat bottom sheet ────────────────────────────────────────────────────

class _NewChatSheet extends ConsumerWidget {
  const _NewChatSheet({
    required this.contactsPeer,
    required this.sheetTitle,
    required this.emptyMessage,
    required this.onContactSelected,
  });

  final String? contactsPeer;
  final String sheetTitle;
  final String emptyMessage;
  final void Function(QlContact contact) onContactSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg = context.backgroundColor;
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final contactsAsync = ref.watch(qlContactsProvider(contactsPeer));

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      builder: (ctx, scrollController) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: heading.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                sheetTitle,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
            ),
            Divider(height: 1, color: heading.withValues(alpha: 0.08)),
            Expanded(
              child: contactsAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                    color: accent,
                    strokeWidth: 2.5,
                  ),
                ),
                error: (e, _) => Center(
                  child: Text(
                    'Failed to load contacts',
                    style: TextStyle(color: muted),
                  ),
                ),
                data: (contacts) {
                  if (contacts.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          emptyMessage,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted, height: 1.4),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: contacts.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 68,
                      color: heading.withValues(alpha: 0.06),
                    ),
                    itemBuilder: (context, i) {
                      final c = contacts[i];
                      final photoUrl = resolveImageUrl(c.profilePhoto);
                      final roleLabel = c.role != null
                          ? c.role!.substring(0, 1).toUpperCase() +
                                c.role!.substring(1).toLowerCase()
                          : '';

                      return ListTile(
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: accent.withValues(alpha: 0.15),
                          backgroundImage: photoUrl != null
                              ? NetworkImage(photoUrl)
                              : null,
                          child: photoUrl == null
                              ? Text(
                                  c.name.isNotEmpty
                                      ? c.name[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : null,
                        ),
                        title: Text(
                          c.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: heading,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: roleLabel.isNotEmpty
                            ? Text(
                                roleLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : null,
                        onTap: () => onContactSelected(c),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
