import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Teacher-assigned Quran Learning tasks for a linked child, plus LMS-derived totals.
class QuranLearningParentChildSummary {
  const QuranLearningParentChildSummary({
    required this.tasks,
    required this.studentCoinBalance,
    required this.certificateCount,
  });

  final List<Map<String, dynamic>> tasks;
  final int studentCoinBalance;
  final int certificateCount;

  static const QuranLearningParentChildSummary empty =
      QuranLearningParentChildSummary(
        tasks: [],
        studentCoinBalance: 0,
        certificateCount: 0,
      );
}

QuranLearningParentChildSummary _parseSummary(Map<String, dynamic> data) {
  final raw = data['tasks'];
  final tasks = <Map<String, dynamic>>[];
  if (raw is List) {
    for (final e in raw) {
      if (e is Map) {
        tasks.add(Map<String, dynamic>.from(e));
      }
    }
  }
  final coin = (data['studentCoinBalance'] as num?)?.toInt() ?? 0;
  final certs = (data['certificateCount'] as num?)?.toInt() ?? 0;
  return QuranLearningParentChildSummary(
    tasks: tasks,
    studentCoinBalance: coin,
    certificateCount: certs,
  );
}

/// Loads `/api/quran-learning/parent/students/:childUserId/tasks` (parent JWT).
final quranLearningParentChildSummaryProvider = FutureProvider.autoDispose
    .family<QuranLearningParentChildSummary, String>((ref, childUserId) async {
      if (childUserId.isEmpty) return QuranLearningParentChildSummary.empty;
      final auth = ref.watch(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final map = await auth.fetchParentStudentQlSummary(
        studentUserId: childUserId,
      );
      return _parseSummary(map);
    });
