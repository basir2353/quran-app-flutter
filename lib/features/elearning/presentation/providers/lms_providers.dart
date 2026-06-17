import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import '../../data/lms_service.dart';
import '../../lms_roles.dart';

// ─── Singleton service ───────────────────────────────────────────────────────
// NOT autoDispose — service must survive async operations and rebuilds.
final lmsServiceProvider = Provider<LmsService>((ref) => LmsService());

// ─── Paginated catalog list state (used by create/detail screens to refresh) ─

class CatalogListState {
  const CatalogListState({
    this.items = const [],
    this.total,
    this.nextCursor,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.search = '',
    this.category = 'all',
    this.statusFilter = 'all',
    this.authListMode = false,
    this.authListPage = 1,
  });

  final List<Map<String, dynamic>> items;
  final int? total;
  final String? nextCursor;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final String search;
  final String category;
  final String statusFilter;

  final bool authListMode;
  final int authListPage;

  bool get hasMore {
    if (loading) return false;
    if (authListMode) {
      final t = total;
      if (t == null) return false;
      return items.length < t;
    }
    return nextCursor != null && nextCursor!.isNotEmpty;
  }

  CatalogListState copyWith({
    List<Map<String, dynamic>>? items,
    int? total,
    String? nextCursor,
    bool updateNextCursor = false,
    bool? loading,
    bool? loadingMore,
    String? error,
    bool clearError = false,
    String? search,
    String? category,
    String? statusFilter,
    bool? authListMode,
    int? authListPage,
  }) => CatalogListState(
    items: items ?? this.items,
    total: total ?? this.total,
    nextCursor: updateNextCursor ? nextCursor : this.nextCursor,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: clearError ? null : (error ?? this.error),
    search: search ?? this.search,
    category: category ?? this.category,
    statusFilter: statusFilter ?? this.statusFilter,
    authListMode: authListMode ?? this.authListMode,
    authListPage: authListPage ?? this.authListPage,
  );
}

class CatalogListNotifier extends StateNotifier<CatalogListState> {
  CatalogListNotifier(this._ref) : super(const CatalogListState());

  final Ref _ref;
  Timer? _searchDebounce;

  static const int pageSize = 12;

  LmsService get _svc => _ref.read(lmsServiceProvider);

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  void onSearchChanged(String text) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      final t = text.trim();
      if (state.search == t) return;
      state = state.copyWith(search: t, clearError: true);
      _refreshFirstPage();
    });
  }

  void applyFilters({
    required String category,
    required String status,
    required String search,
  }) {
    _searchDebounce?.cancel();
    state = state.copyWith(
      category: category,
      statusFilter: status,
      search: search.trim(),
      clearError: true,
    );
    _refreshFirstPage();
  }

  Future<bool> _staffList() async {
    final u = await _ref.read(authUserProvider.future);
    return isLmsStaffUser(u);
  }

  Future<void> _refreshFirstPage() async {
    state = state.copyWith(
      loading: true,
      loadingMore: false,
      items: [],
      nextCursor: null,
      updateNextCursor: true,
      clearError: true,
      authListMode: false,
      authListPage: 1,
    );
    try {
      final staff = await _staffList();
      if (staff) {
        final r = await _svc.fetchCoursesPage(
          page: 1,
          limit: pageSize,
          search: state.search.isEmpty ? null : state.search,
          category: state.category == 'all' ? null : state.category,
          statusFilter: state.statusFilter,
        );
        state = state.copyWith(
          items: r.courses,
          total: r.total,
          nextCursor: null,
          updateNextCursor: true,
          loading: false,
          authListMode: true,
          authListPage: 1,
        );
      } else {
        final r = await _svc.fetchCatalogCursor(
          cursor: null,
          limit: pageSize,
          search: state.search.isEmpty ? null : state.search,
          category: state.category == 'all' ? null : state.category,
          sort: 'newest',
          bypassServerCache: true,
        );
        state = state.copyWith(
          items: r.courses,
          total: r.total,
          nextCursor: r.nextCursor,
          updateNextCursor: true,
          loading: false,
          authListMode: false,
          authListPage: 1,
        );
      }
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e.toString().replaceAll('Exception:', '').trim(),
      );
    }
  }

  Future<void> refresh() => _refreshFirstPage();

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    state = state.copyWith(loadingMore: true);
    try {
      if (state.authListMode) {
        final nextPage = state.authListPage + 1;
        final r = await _svc.fetchCoursesPage(
          page: nextPage,
          limit: pageSize,
          search: state.search.isEmpty ? null : state.search,
          category: state.category == 'all' ? null : state.category,
          statusFilter: state.statusFilter,
        );
        state = state.copyWith(
          items: [...state.items, ...r.courses],
          loadingMore: false,
          authListPage: nextPage,
        );
      } else {
        final cursor = state.nextCursor;
        if (cursor == null || cursor.isEmpty) {
          state = state.copyWith(loadingMore: false);
          return;
        }
        final r = await _svc.fetchCatalogCursor(
          cursor: cursor,
          limit: pageSize,
          search: state.search.isEmpty ? null : state.search,
          category: state.category == 'all' ? null : state.category,
          sort: 'newest',
          bypassServerCache: true,
        );
        state = state.copyWith(
          items: [...state.items, ...r.courses],
          nextCursor: r.nextCursor,
          updateNextCursor: true,
          loadingMore: false,
        );
      }
    } catch (_) {
      state = state.copyWith(loadingMore: false);
    }
  }
}

final catalogListNotifierProvider =
    StateNotifierProvider<CatalogListNotifier, CatalogListState>((ref) {
      return CatalogListNotifier(ref);
    });

// ─── Courses list for Courses tab ────────────────────────────────────────────
// Learners / guests: GET /api/lms/catalog (published only).
// Staff / admin (role ≠ Member): GET /api/lms/courses (portal parity, drafts optional).
final courseCatalogProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  ref.watch(authUserProvider);
  final user = await ref.read(authUserProvider.future);
  final svc = ref.read(lmsServiceProvider);
  if (isLmsStaffUser(user)) {
    try {
      return await svc.getStaffCoursesAll(statusFilter: 'all');
    } catch (e) {
      // Gateways often omit staff list routes; published catalog still works.
      final msg = e.toString();
      if (msg.contains('404')) {
        return svc.getCatalog();
      }
      rethrow;
    }
  }
  return svc.getCatalog();
});

/// Published LMS categories for the Courses tab (browse by category first).
final lmsCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return ref.watch(lmsServiceProvider).getLmsCategories();
});

/// Courses in the catalog for one category slug (matches backend LmsCategory.slug / name).
final catalogCoursesByCategoryProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, categorySlug) async {
      ref.watch(authUserProvider);
      final user = await ref.read(authUserProvider.future);
      final svc = ref.read(lmsServiceProvider);
      if (isLmsStaffUser(user)) {
        try {
          return await svc.getStaffCoursesAll(
            category: categorySlug,
            statusFilter: 'all',
          );
        } catch (e) {
          final msg = e.toString();
          if (msg.contains('404')) {
            return svc.getCatalog(category: categorySlug);
          }
          rethrow;
        }
      }
      return svc.getCatalog(category: categorySlug);
    });

// ─── Course detail ───────────────────────────────────────────────────────────
final courseDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      return ref.watch(lmsServiceProvider).getCourseDetail(id);
    });

/// Learner-facing instructor page (GET /api/lms/instructors/:id/profile).
final instructorLearnerProfileProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      return ref.watch(lmsServiceProvider).getInstructorLearnerProfile(id);
    });

// ─── My enrollments ──────────────────────────────────────────────────────────
// NOT autoDispose — must persist during enrollment/course navigation.
final myEnrollmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(lmsServiceProvider).getMyEnrollments();
});

// ─── Enrollment detail ───────────────────────────────────────────────────────
final enrollmentDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      return ref.watch(lmsServiceProvider).getEnrollmentDetail(id);
    });

// ─── My certificates ─────────────────────────────────────────────────────────
// NOT autoDispose — must persist after course completion so cert tab refreshes.
final myCertificatesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) {
  return ref.watch(lmsServiceProvider).getMyCertificates();
});

// ─── Complete lesson ─────────────────────────────────────────────────────────
// NOT autoDispose — must survive the async API call and provider rebuilds.

class CompleteLessonState {
  const CompleteLessonState({
    this.isLoading = false,
    this.enrollment,
    this.error,
    this.completedLessonId,
  });
  final bool isLoading;
  final Map<String, dynamic>? enrollment;
  final String? error;
  final String? completedLessonId;

  bool get isSuccess => enrollment != null;

  CompleteLessonState copyWith({
    bool? isLoading,
    Map<String, dynamic>? enrollment,
    String? error,
    String? completedLessonId,
  }) => CompleteLessonState(
    isLoading: isLoading ?? this.isLoading,
    enrollment: enrollment ?? this.enrollment,
    error: error,
    completedLessonId: completedLessonId ?? this.completedLessonId,
  );
}

class CompleteLessonNotifier extends StateNotifier<CompleteLessonState> {
  CompleteLessonNotifier(this._service) : super(const CompleteLessonState());
  final LmsService _service;

  Future<bool> complete({
    required String enrollmentId,
    required String lessonId,
  }) async {
    if (!mounted) return false;
    state = const CompleteLessonState(isLoading: true);
    try {
      final result = await _service.completeLesson(
        enrollmentId: enrollmentId,
        lessonId: lessonId,
      );
      if (!mounted) return true;
      state = CompleteLessonState(
        enrollment: result,
        completedLessonId: lessonId,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = CompleteLessonState(
        error: e.toString().replaceAll('Exception:', '').trim(),
      );
      return false;
    }
  }

  void reset() {
    if (mounted) state = const CompleteLessonState();
  }
}

final completeLessonNotifierProvider =
    StateNotifierProvider<CompleteLessonNotifier, CompleteLessonState>((ref) {
      return CompleteLessonNotifier(ref.watch(lmsServiceProvider));
    });

// ─── Quiz providers ──────────────────────────────────────────────────────────

/// Fetches quiz for a specific lesson (null if none exists)
final quizForLessonProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, lessonId) async {
      final service = ref.watch(lmsServiceProvider);
      return service.getQuizForLesson(lessonId);
    });

/// Quiz attempt history for a quiz + enrollment
final quizAttemptsProvider =
    FutureProvider.family<
      List<Map<String, dynamic>>,
      ({String quizId, String enrollmentId})
    >((ref, args) async {
      final service = ref.watch(lmsServiceProvider);
      return service.getQuizAttempts(
        quizId: args.quizId,
        enrollmentId: args.enrollmentId,
      );
    });

// ─── Review providers ─────────────────────────────────────────────────────────

class CourseReviewsState {
  const CourseReviewsState({
    this.reviews = const [],
    this.total = 0,
    this.avgRating = 0,
    this.loading = true,
    this.error,
  });
  final List<Map<String, dynamic>> reviews;
  final int total;
  final double avgRating;
  final bool loading;
  final String? error;

  CourseReviewsState copyWith({
    List<Map<String, dynamic>>? reviews,
    int? total,
    double? avgRating,
    bool? loading,
    String? error,
  }) => CourseReviewsState(
    reviews: reviews ?? this.reviews,
    total: total ?? this.total,
    avgRating: avgRating ?? this.avgRating,
    loading: loading ?? this.loading,
    error: error,
  );
}

class CourseReviewsNotifier extends StateNotifier<CourseReviewsState> {
  CourseReviewsNotifier(this._service, this._courseId)
    : super(const CourseReviewsState()) {
    load();
  }

  final LmsService _service;
  final String _courseId;

  Future<void> load() async {
    if (!mounted) return;
    state = state.copyWith(loading: true, error: null);
    try {
      final result = await _service.getCourseReviews(courseId: _courseId);
      if (!mounted) return;
      state = CourseReviewsState(
        reviews: result.reviews,
        total: result.total,
        avgRating: result.avgRating,
        loading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(loading: false, error: e.toString());
    }
  }
}

final courseReviewsProvider =
    StateNotifierProvider.family<
      CourseReviewsNotifier,
      CourseReviewsState,
      String
    >(
      (ref, courseId) =>
          CourseReviewsNotifier(ref.watch(lmsServiceProvider), courseId),
    );
