import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists in-progress timed quiz state so the clock keeps running while the app is closed
/// (aligned with server [expiresAt] from [POST /api/lms/quiz/:id/start]).
class QuizProgressStorage {
  QuizProgressStorage._();

  static const _key = 'lms_quiz_in_progress_v1';

  static Future<void> save({
    required String lessonId,
    required String enrollmentId,
    required String quizId,
    required String sessionId,
    required String expiresAtIso,
    required Map<String, String> answers,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'lessonId': lessonId,
      'enrollmentId': enrollmentId,
      'quizId': quizId,
      'sessionId': sessionId,
      'expiresAt': expiresAtIso,
      'answers': answers,
    });
    await prefs.setString(_key, payload);
  }

  /// Returns stored row only if it matches this lesson/enrollment/quiz.
  static Future<QuizProgressSnapshot?> loadIfMatch({
    required String lessonId,
    required String enrollmentId,
    required String quizId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['lessonId']?.toString() != lessonId) return null;
      if (map['enrollmentId']?.toString() != enrollmentId) return null;
      if (map['quizId']?.toString() != quizId) return null;
      final answersRaw = map['answers'];
      final answers = <String, String>{};
      if (answersRaw is Map) {
        answersRaw.forEach((k, v) {
          answers[k.toString()] = v?.toString() ?? '';
        });
      }
      return QuizProgressSnapshot(
        sessionId: map['sessionId']?.toString() ?? '',
        expiresAtIso: map['expiresAt']?.toString() ?? '',
        answers: answers,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class QuizProgressSnapshot {
  QuizProgressSnapshot({
    required this.sessionId,
    required this.expiresAtIso,
    required this.answers,
  });

  final String sessionId;
  final String expiresAtIso;
  final Map<String, String> answers;
}
