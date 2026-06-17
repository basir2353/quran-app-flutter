import 'package:shared_preferences/shared_preferences.dart';

/// Persists live-session IDs the student has finished in-app (Zego call ended),
/// so self-study unlock does not wait for the scheduled [endsAt] time.
class QuranLearningLiveSessionCompletionStorage {
  QuranLearningLiveSessionCompletionStorage._();

  static const _k = 'quran_learning_completed_live_session_ids_v1';

  static Future<Set<String>> readIds() async {
    final sp = await SharedPreferences.getInstance();
    return (sp.getStringList(_k) ?? []).toSet();
  }

  static Future<void> markCompleted(String sessionId) async {
    final id = sessionId.trim();
    if (id.isEmpty) return;
    final sp = await SharedPreferences.getInstance();
    final list = List<String>.from(sp.getStringList(_k) ?? []);
    if (!list.contains(id)) {
      list.add(id);
      await sp.setStringList(_k, list);
    }
  }
}
