import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/post_service.dart';

// ─── Service provider ─────────────────────────────────────────────────────────

final postServiceProvider = Provider<PostService>((ref) => PostService());

// ─── Post categories (for filter chips) ──────────────────────────────────────

final postCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return ref.watch(postServiceProvider).getCategories();
});

// ─── Posts list ───────────────────────────────────────────────────────────────
// Use a stable (categoryId, search) key so the provider isn't recreated every build.
final postsListProvider =
    FutureProvider.family<
      Map<String, dynamic>,
      ({String categoryId, String search})
    >((ref, params) async {
      return ref
          .read(postServiceProvider)
          .getPosts(
            categoryId: params.categoryId.isEmpty ? null : params.categoryId,
            search: params.search.isEmpty ? null : params.search,
            page: 1,
          );
    });

// ─── Post detail ──────────────────────────────────────────────────────────────

final postDetailProvider = FutureProvider.family<Map<String, dynamic>, String>((
  ref,
  postId,
) async {
  return ref.watch(postServiceProvider).getPostDetail(postId);
});

// ─── Comments ─────────────────────────────────────────────────────────────────

final postCommentsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      postId,
    ) async {
      return ref.watch(postServiceProvider).getComments(postId);
    });

// ─── Like / Unlike notifier ───────────────────────────────────────────────────

class LikeNotifier extends StateNotifier<AsyncValue<Map<String, dynamic>?>> {
  LikeNotifier(this._service) : super(const AsyncValue.data(null));

  final PostService _service;

  Future<void> toggleLike({
    required String postId,
    required bool currentlyLiked,
  }) async {
    state = const AsyncValue.loading();
    try {
      final result = currentlyLiked
          ? await _service.unlikePost(postId)
          : await _service.likePost(postId);
      state = AsyncValue.data(result);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final likeNotifierProvider =
    StateNotifierProvider.autoDispose<
      LikeNotifier,
      AsyncValue<Map<String, dynamic>?>
    >((ref) => LikeNotifier(ref.watch(postServiceProvider)));

// ─── Add comment notifier ─────────────────────────────────────────────────────

class AddCommentNotifier
    extends StateNotifier<AsyncValue<Map<String, dynamic>?>> {
  AddCommentNotifier(this._service) : super(const AsyncValue.data(null));

  final PostService _service;

  Future<Map<String, dynamic>?> addComment(
    String postId,
    String comment,
  ) async {
    state = const AsyncValue.loading();
    try {
      final result = await _service.addComment(postId, comment);
      state = AsyncValue.data(result);
      return result;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final addCommentNotifierProvider =
    StateNotifierProvider.autoDispose<
      AddCommentNotifier,
      AsyncValue<Map<String, dynamic>?>
    >((ref) => AddCommentNotifier(ref.watch(postServiceProvider)));

// ─── Shared live engagement state (list/detail sync) ──────────────────────────

class PostEngagementState {
  const PostEngagementState({
    this.isLiked,
    this.totalLikes,
    this.totalComments,
    this.totalViews,
  });

  final bool? isLiked;
  final int? totalLikes;
  final int? totalComments;
  final int? totalViews;

  PostEngagementState copyWith({
    bool? isLiked,
    int? totalLikes,
    int? totalComments,
    int? totalViews,
  }) {
    return PostEngagementState(
      isLiked: isLiked ?? this.isLiked,
      totalLikes: totalLikes ?? this.totalLikes,
      totalComments: totalComments ?? this.totalComments,
      totalViews: totalViews ?? this.totalViews,
    );
  }
}

class PostEngagementStore
    extends StateNotifier<Map<String, PostEngagementState>> {
  PostEngagementStore() : super(const {});

  void upsert(
    String postId, {
    bool? isLiked,
    int? totalLikes,
    int? totalComments,
    int? totalViews,
  }) {
    final current = state[postId] ?? const PostEngagementState();
    state = {
      ...state,
      postId: current.copyWith(
        isLiked: isLiked,
        totalLikes: totalLikes,
        totalComments: totalComments,
        totalViews: totalViews,
      ),
    };
  }
}

final postEngagementStoreProvider =
    StateNotifierProvider<
      PostEngagementStore,
      Map<String, PostEngagementState>
    >((ref) => PostEngagementStore());
