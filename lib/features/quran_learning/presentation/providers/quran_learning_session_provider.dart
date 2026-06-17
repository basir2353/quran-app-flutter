import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/quran_learning_auth_service.dart';
import '../../data/quran_learning_live_session_completion_storage.dart';

/// Quran Learning uses its own JWT storage and API client — independent of the main app session.
final quranLearningAuthServiceProvider = Provider<QuranLearningAuthService>((
  ref,
) {
  final storage = ref.watch(authStorageProvider);
  return QuranLearningAuthService(storage: storage);
});

final quranLearningTokenProvider = FutureProvider<String?>((ref) async {
  final service = ref.watch(quranLearningAuthServiceProvider);
  return service.getStoredToken();
});

final quranLearningUserProvider = FutureProvider<Map<String, dynamic>?>((
  ref,
) async {
  final service = ref.watch(quranLearningAuthServiceProvider);
  final token = await service.getStoredToken();
  if (token == null || token.isEmpty) return null;
  service.setAuthToken(token);
  try {
    final res = await service.getMe();
    return res['user'] as Map<String, dynamic>?;
  } catch (_) {
    return null;
  }
});

/// Increment after booking or other mutations so the student dashboard refetches
/// `GET /api/quran-learning/student/sessions`.
final quranLearningStudentSessionsTickProvider = StateProvider<int>((ref) => 0);

/// Session IDs where the student’s Zego call has ended (see [markQuranLearningLiveSessionAttended]).
/// Loaded from disk in the student dashboard; updated when a call ends.
final quranLearningCompletedLiveSessionIdsProvider = StateProvider<Set<String>>(
  (ref) => {},
);

Future<void> markQuranLearningLiveSessionAttended(
  WidgetRef ref,
  String sessionId,
) async {
  final id = sessionId.trim();
  if (id.isEmpty) return;
  await QuranLearningLiveSessionCompletionStorage.markCompleted(id);
  final cur = ref.read(quranLearningCompletedLiveSessionIdsProvider);
  ref.read(quranLearningCompletedLiveSessionIdsProvider.notifier).state = {
    ...cur,
    id,
  };
}
