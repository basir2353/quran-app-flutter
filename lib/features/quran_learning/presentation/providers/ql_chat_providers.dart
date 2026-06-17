import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ql_chat_service.dart';
import 'quran_learning_session_provider.dart';

final qlChatServiceProvider = Provider<QlChatService>((ref) {
  final auth = ref.watch(quranLearningAuthServiceProvider);
  return QlChatService(auth);
});

/// Bump to force rooms list refetch (e.g. after sending a message or opening a new room).
final qlChatRoomsTickProvider = StateProvider<int>((ref) => 0);

/// [peerRole] `null` = no filter. Teachers use `STUDENT` or `PARENT`. Parents/students use `TEACHER`.
final qlChatRoomsProvider = FutureProvider.family<List<QlChatRoom>, String?>((
  ref,
  peerRole,
) async {
  ref.watch(qlChatRoomsTickProvider);
  return ref.watch(qlChatServiceProvider).getRooms(peerRole: peerRole);
});

/// Same [peerRole] semantics as [qlChatRoomsProvider].
final qlContactsProvider = FutureProvider.family<List<QlContact>, String?>((
  ref,
  peerRole,
) async {
  return ref.watch(qlChatServiceProvider).getContacts(peerRole: peerRole);
});
