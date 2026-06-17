import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

class QuranLearningParentNotification {
  const QuranLearningParentNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;
}

class QuranLearningParentNotificationsState {
  const QuranLearningParentNotificationsState({
    required this.items,
    required this.unreadCount,
  });

  final List<QuranLearningParentNotification> items;
  final int unreadCount;
}

QuranLearningParentNotificationsState _parseParentNotifications(
  Map<String, dynamic> data,
) {
  final raw = data['notifications'];
  final list = <QuranLearningParentNotification>[];
  if (raw is List) {
    for (final e in raw) {
      if (e is! Map) continue;
      final m = Map<String, dynamic>.from(e);
      final id = m['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final created =
          DateTime.tryParse(m['createdAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      list.add(
        QuranLearningParentNotification(
          id: id,
          type: m['type']?.toString() ?? 'quran_learning_info',
          title: m['title']?.toString() ?? '',
          body: m['body']?.toString() ?? '',
          isRead: m['isRead'] == true,
          createdAt: created,
        ),
      );
    }
  }
  final unread =
      (data['unreadCount'] as num?)?.toInt() ??
      list.where((n) => !n.isRead).length;
  return QuranLearningParentNotificationsState(
    items: list,
    unreadCount: unread,
  );
}

final quranLearningParentNotificationsProvider =
    FutureProvider.autoDispose<QuranLearningParentNotificationsState>((
      ref,
    ) async {
      final auth = ref.watch(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final map = await auth.fetchParentQlNotifications();
      return _parseParentNotifications(map);
    });
