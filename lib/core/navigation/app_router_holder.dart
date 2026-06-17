import 'package:go_router/go_router.dart';

/// Set from [QuranApp] so services (e.g. chat notifications) can deep-link without [BuildContext].
class AppRouterHolder {
  static GoRouter? router;

  static void pushChatRoom(Map<String, dynamic> extra) {
    final r = router;
    if (r == null) return;
    r.push('/chat/room', extra: extra);
  }

  static void pushQlChatRoom(Map<String, dynamic> extra) {
    final r = router;
    if (r == null) return;
    r.push('/quran-learning/chat/room', extra: extra);
  }
}
