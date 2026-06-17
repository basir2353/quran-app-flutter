import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/data/ql_chat_service.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/ql_chat_providers.dart';
import 'package:quran_app/presentation/screens/quran_learning/widgets/quran_learning_header_profile_avatar.dart';

/// Teacher **Messages** tab — shows live conversation list, "new chat" button,
/// tapping a conversation opens the full chat room screen.
class TeacherMessagesTab extends ConsumerStatefulWidget {
  const TeacherMessagesTab({
    super.key,
    required this.primary,
    required this.onCard,
    required this.cardBg,
    required this.border,
    required this.isDark,
    required this.userInitial,
    required this.profilePhotoUrl,
    required this.onOpenProfileMenu,
    required this.notificationBadge,
    required this.myStudents,
  });

  final Color primary;
  final Color onCard;
  final Color cardBg;
  final Color border;
  final bool isDark;
  final String userInitial;
  final String? profilePhotoUrl;
  final VoidCallback onOpenProfileMenu;
  final int notificationBadge;
  final List<Map<String, dynamic>> myStudents;

  @override
  ConsumerState<TeacherMessagesTab> createState() => _TeacherMessagesTabState();
}

class _TeacherMessagesTabState extends ConsumerState<TeacherMessagesTab> {
  /// `STUDENT` = chat with students · `PARENT` = chat with parents.
  String _teacherPeer = 'STUDENT';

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

  void _openNewChat() {
    context.push('/quran-learning/chat?peerRole=$_teacherPeer');
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.primary;
    final onCard = widget.onCard;
    final cardBg = widget.cardBg;
    final isDark = widget.isDark;
    final primarySoft = primary.withValues(alpha: isDark ? 0.28 : 0.14);
    final roomsAsync = ref.watch(qlChatRoomsProvider(_teacherPeer));

    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Messages',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: onCard,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _openNewChat,
                  tooltip: 'New conversation',
                  icon: Icon(Icons.edit_rounded, color: primary, size: 22),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: Icon(
                        Icons.notifications_outlined,
                        color: onCard.withValues(alpha: 0.85),
                        size: 26,
                      ),
                    ),
                    if (widget.notificationBadge > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB85C5C),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            '${widget.notificationBadge > 99 ? '99+' : widget.notificationBadge}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                QuranLearningHeaderProfileAvatar(
                  initial: widget.userInitial,
                  profilePhotoUrl: widget.profilePhotoUrl,
                  primary: primary,
                  primarySoft: primarySoft,
                  tooltip: 'Profile & settings',
                  onTap: widget.onOpenProfileMenu,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'STUDENT',
                  label: Text('Students'),
                  icon: Icon(Icons.school_outlined, size: 16),
                ),
                ButtonSegment<String>(
                  value: 'PARENT',
                  label: Text('Parents'),
                  icon: Icon(Icons.family_restroom_outlined, size: 16),
                ),
              ],
              selected: {_teacherPeer},
              onSelectionChanged: (Set<String> s) {
                setState(() => _teacherPeer = s.first);
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                foregroundColor: WidgetStateProperty.resolveWith((st) {
                  if (st.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return onCard;
                }),
                backgroundColor: WidgetStateProperty.resolveWith((st) {
                  if (st.contains(WidgetState.selected)) {
                    return primary;
                  }
                  return cardBg;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              _teacherPeer == 'PARENT'
                  ? 'Chat with parent'
                  : 'Chat with student',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: onCard.withValues(alpha: 0.65),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: roomsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  color: primary,
                  strokeWidth: 2.5,
                ),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 40,
                        color: onCard.withValues(alpha: 0.3),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Could not load messages.\nPull down to retry.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: onCard.withValues(alpha: 0.55),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              data: (rooms) {
                if (rooms.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: onCard.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 40,
                              color: onCard.withValues(alpha: 0.28),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _teacherPeer == 'PARENT'
                                ? 'No parent chats yet'
                                : 'No student chats yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: onCard,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _teacherPeer == 'PARENT'
                                ? 'Tap compose to message a parent\nof your enrolled students.'
                                : 'Tap compose to message a student\nenrolled in your courses.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: onCard.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: primary,
                  onRefresh: () async {
                    ref.read(qlChatRoomsTickProvider.notifier).state++;
                    await ref.read(qlChatRoomsProvider(_teacherPeer).future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: rooms.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 76,
                      color: onCard.withValues(alpha: 0.06),
                    ),
                    itemBuilder: (context, i) {
                      final room = rooms[i];
                      final photoUrl = resolveImageUrl(room.otherUserPhoto);
                      final hasUnread = room.unread > 0;
                      final roleLabel = _roleLabel(room.otherUserRole);

                      return InkWell(
                        onTap: () => _openRoom(room),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: primary.withValues(
                                  alpha: 0.12,
                                ),
                                backgroundImage: photoUrl != null
                                    ? NetworkImage(photoUrl)
                                    : null,
                                child: photoUrl == null
                                    ? Text(
                                        room.otherUserName.isNotEmpty
                                            ? room.otherUserName[0]
                                                  .toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          color: primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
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
                                              color: onCard,
                                            ),
                                          ),
                                        ),
                                        if (room.lastMessageAt != null)
                                          Text(
                                            _formatTime(room.lastMessageAt),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: hasUnread
                                                  ? primary
                                                  : onCard.withValues(
                                                      alpha: 0.45,
                                                    ),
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
                                        if (roleLabel.isNotEmpty) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: primary.withValues(
                                                alpha: 0.1,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              roleLabel,
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                color: primary,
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
                                                  ? onCard
                                                  : onCard.withValues(
                                                      alpha: 0.55,
                                                    ),
                                              fontWeight: hasUnread
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                            ),
                                          ),
                                        ),
                                        if (hasUnread)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: primary,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              room.unread > 99
                                                  ? '99+'
                                                  : '${room.unread}',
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
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _roleLabel(String? role) {
    if (role == null) return '';
    switch (role.toUpperCase()) {
      case 'STUDENT':
        return 'Student';
      case 'PARENT':
        return 'Parent';
      case 'TEACHER':
        return 'Teacher';
      default:
        return '';
    }
  }
}
