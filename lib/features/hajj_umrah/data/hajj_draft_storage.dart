import 'package:shared_preferences/shared_preferences.dart';

import 'hajj_application_draft.dart';

const _kDraftKey = 'hajj_umrah_application_draft_v1';

/// Persists the in-progress Hajj/Umrah application form on device.
class HajjDraftStorage {
  HajjDraftStorage._();

  static Future<bool> hasDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDraftKey);
    return raw != null && raw.isNotEmpty;
  }

  /// Last save time, if a draft exists.
  static Future<DateTime?> draftSavedAt() async {
    final d = await loadDraft();
    if (d == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(d.savedAtMs);
  }

  static Future<HajjApplicationDraft?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDraftKey);
    if (raw == null || raw.isEmpty) return null;
    return HajjApplicationDraft.fromJsonString(raw);
  }

  static Future<void> saveDraft(HajjApplicationDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDraftKey, draft.toJsonString());
  }

  static Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kDraftKey);
  }
}
