/// Riverpod providers for the Issues feature.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/issue_service.dart';

// ─── Singleton service provider ────────────────────────────────────────────
final issueServiceProvider = Provider<IssueService>((ref) => IssueService());

// ─── Issue categories (for form dropdown) ──────────────────────────────────
final issueCategoriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(issueServiceProvider).getCategories();
    });

// ─── My issues list ─────────────────────────────────────────────────────────
final myIssuesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) {
    return ref.watch(issueServiceProvider).getMyIssues();
  },
);

// ─── Single issue detail ────────────────────────────────────────────────────
final issueDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      return ref.watch(issueServiceProvider).getIssueDetail(id);
    });

// ─── Submit issue state notifier ───────────────────────────────────────────

class SubmitIssueState {
  const SubmitIssueState({
    this.isLoading = false,
    this.isSuccess = false,
    this.submittedIssue,
    this.error,
  });
  final bool isLoading;
  final bool isSuccess;
  final Map<String, dynamic>? submittedIssue;
  final String? error;

  SubmitIssueState copyWith({
    bool? isLoading,
    bool? isSuccess,
    Map<String, dynamic>? submittedIssue,
    String? error,
  }) {
    return SubmitIssueState(
      isLoading: isLoading ?? this.isLoading,
      isSuccess: isSuccess ?? this.isSuccess,
      submittedIssue: submittedIssue ?? this.submittedIssue,
      error: error,
    );
  }
}

class SubmitIssueNotifier extends StateNotifier<SubmitIssueState> {
  SubmitIssueNotifier(this._service) : super(const SubmitIssueState());
  final IssueService _service;

  Future<bool> submit({
    required String title,
    required String categoryId,
    String? description,
    List<String>? imagePaths,
    String? location,
  }) async {
    state = const SubmitIssueState(isLoading: true);
    try {
      // Upload images first if any
      final imageUrls = <String>[];
      if (imagePaths != null && imagePaths.isNotEmpty) {
        for (final path in imagePaths) {
          final url = await _service.uploadImage(path);
          imageUrls.add(url);
        }
      }

      final issue = await _service.submitIssue(
        title: title,
        categoryId: categoryId,
        description: description,
        images: imageUrls.isNotEmpty ? imageUrls : null,
        location: location,
      );
      state = SubmitIssueState(isSuccess: true, submittedIssue: issue);
      return true;
    } catch (e) {
      state = SubmitIssueState(error: _extractError(e));
      return false;
    }
  }

  void reset() => state = const SubmitIssueState();

  String _extractError(Object e) {
    // Dio HTTP error — extract backend JSON message
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final msg = data['error'] ?? data['message'];
        if (msg != null && msg.toString().isNotEmpty) return msg.toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return 'Connection timed out. Please check your internet.';
      }
      if (e.type == DioExceptionType.connectionError) {
        return 'Cannot connect to server. Make sure the backend is running.';
      }
      if (e.response?.statusCode == 401) {
        // Check for the specific "account not found" message
        final data = e.response?.data;
        if (data is Map) {
          final msg = data['error']?.toString() ?? '';
          if (msg.isNotEmpty) return msg;
        }
        return 'Session expired. Please log out and log back in.';
      }
      if (e.response?.statusCode == 400) {
        return 'Invalid request. Please check your input.';
      }
      return 'Network error (${e.response?.statusCode ?? 'no response'}). Please try again.';
    }
    // Fallback
    return e.toString().replaceAll('Exception:', '').trim();
  }
}

final submitIssueNotifierProvider =
    StateNotifierProvider.autoDispose<SubmitIssueNotifier, SubmitIssueState>((
      ref,
    ) {
      return SubmitIssueNotifier(ref.watch(issueServiceProvider));
    });
