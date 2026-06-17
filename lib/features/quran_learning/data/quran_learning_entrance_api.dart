import 'package:dio/dio.dart';

/// Placement MCQ exam loaded from the **same database rows** admins manage in the
/// web portal under **Quran Learning → Entrance exam** (`quran_frontend_new` calls
/// `/api/admin/quran-learning/entrance-exams`). The app prefers the exam linked on the
/// enrolled **Quran Learning** LMS course (`quranEntranceExamId`), else the globally **active** exam.
///
/// Backend serves:
/// - `GET …/entrance-exam/active` — questions include [correctChoiceIndex] for post-answer reveal in the app; grading is still on submit.
/// - `POST …/entrance-exam/submit` — graded attempt
///
/// Tries `/api/…` then `/api/v1/…` on **404** so either API prefix works.

const _activePaths = <String>[
  '/api/quran-learning/entrance-exam/active',
  '/api/v1/quran-learning/entrance-exam/active',
];

const _submitPaths = <String>[
  '/api/quran-learning/entrance-exam/submit',
  '/api/v1/quran-learning/entrance-exam/submit',
];

Future<T> _with404PathFallback<T>({
  required Dio dio,
  required List<String> paths,
  required Future<T> Function(String path) request,
}) async {
  DioException? last404;
  for (final path in paths) {
    try {
      return await request(path);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        last404 = e;
        continue;
      }
      rethrow;
    }
  }
  if (last404 != null) throw last404;
  throw StateError('quran_learning_entrance_api: empty paths');
}

/// Active entrance exam for authenticated app user (Member).
Future<Map<String, dynamic>> getQuranLearningEntranceExamActive(Dio dio) async {
  return _with404PathFallback(
    dio: dio,
    paths: _activePaths,
    request: (path) async {
      final res = await dio.get<Map<String, dynamic>>(path);
      return Map<String, dynamic>.from(res.data ?? {});
    },
  );
}

/// Submit MCQ answers: `questionId` -> selected choice index. [examId] should match `exam.id` from [getQuranLearningEntranceExamActive].
Future<Map<String, dynamic>> submitQuranLearningEntranceExam(
  Dio dio, {
  String? examId,
  required Map<String, int> answers,
}) async {
  return _with404PathFallback(
    dio: dio,
    paths: _submitPaths,
    request: (path) async {
      final body = <String, dynamic>{
        'answers': answers,
        if (examId != null && examId.trim().isNotEmpty) 'examId': examId.trim(),
      };
      final res = await dio.post<Map<String, dynamic>>(path, data: body);
      return Map<String, dynamic>.from(res.data ?? {});
    },
  );
}
