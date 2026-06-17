import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/chat_service.dart';

final chatServiceProvider = Provider<ChatService>((ref) {
  return ChatService(ref.watch(authServiceProvider));
});

/// Polls the recipient's admin chat room every 5 s (null if no room yet).
final chatAdminRoomProvider = StreamProvider.family<ChatRoom?, String>((
  ref,
  recipientId,
) {
  if (recipientId.isEmpty) return const Stream.empty();
  return ref
      .watch(chatServiceProvider)
      .pollRoom(recipientId, ChatType.recipientAdmin)
      .map<ChatRoom?>((r) => r)
      .handleError((_) => null);
});

/// Polls the total unread-by-recipient count across all donor rooms.
final chatDonorUnreadProvider = StreamProvider.family<int, String>((
  ref,
  recipientId,
) {
  if (recipientId.isEmpty) return const Stream.empty();
  return ref.watch(chatServiceProvider).pollDonorUnreadTotal(recipientId);
});
