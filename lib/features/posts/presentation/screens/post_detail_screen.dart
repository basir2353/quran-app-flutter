import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../providers/post_providers.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../features/events/utils/image_url_resolver.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});
  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  bool _userHasLiked = false;
  int _localLikes = 0;
  int _localViews = 0;
  bool _likeLoading = false;
  bool _engagementInitialized = false;
  bool _initialEngagementSynced = false;

  final _commentController = TextEditingController();
  bool _commentLoading = false;
  List<Map<String, dynamic>> _comments = [];
  bool _commentsLoaded = false;

  /// Ensures at most one view POST per screen visit (logged-in users only).
  bool _viewRecordFlowStarted = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _initLikeState(Map<String, dynamic> data) {
    if (!_engagementInitialized) {
      _userHasLiked = data['userHasLiked'] == true;
      _localLikes = (data['post']?['totalLikes'] as int?) ?? 0;
      _localViews = (data['post']?['totalViews'] as int?) ?? 0;
      _engagementInitialized = true;
    }
  }

  bool _isAuthError(Object e) {
    final msg = e.toString().toLowerCase();
    return msg.contains('authentication required') ||
        msg.contains('invalid or expired token') ||
        msg.contains('401');
  }

  void _showAuthRequiredSnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Please login to like or comment.'),
        action: SnackBarAction(
          label: 'Login',
          onPressed: () => context.push('/login'),
        ),
      ),
    );
  }

  Future<void> _loadComments() async {
    if (_commentsLoaded) return;
    try {
      final service = ref.read(postServiceProvider);
      final list = await service.getComments(widget.postId);
      if (mounted)
        setState(() {
          _comments = list;
          _commentsLoaded = true;
        });
    } catch (_) {}
  }

  Future<void> _recordViewOnceIfLoggedIn() async {
    if (!mounted || _viewRecordFlowStarted) return;
    _viewRecordFlowStarted = true;
    final loggedIn = await ref.read(isLoggedInProvider.future);
    if (!mounted || !loggedIn) return;
    try {
      final res = await ref
          .read(postServiceProvider)
          .recordPostView(widget.postId);
      final tv = (res['totalViews'] as num?)?.toInt();
      if (!mounted || tv == null) return;
      setState(() => _localViews = tv);
      ref
          .read(postEngagementStoreProvider.notifier)
          .upsert(widget.postId, totalViews: tv);
    } catch (_) {
      // Expired token or offline — keep count from GET
    }
  }

  Future<void> _toggleLike() async {
    if (_likeLoading) return;
    final previousLiked = _userHasLiked;
    final previousLikes = _localLikes;
    final nextLiked = !previousLiked;

    // Optimistic UI: instantly reflect icon/state change on tap.
    setState(() {
      _likeLoading = true;
      _userHasLiked = nextLiked;
      _localLikes = nextLiked
          ? previousLikes + 1
          : (previousLikes > 0 ? previousLikes - 1 : 0);
    });

    try {
      final service = ref.read(postServiceProvider);
      final result = previousLiked
          ? await service.unlikePost(widget.postId)
          : await service.likePost(widget.postId);
      if (mounted) {
        setState(() {
          _userHasLiked = nextLiked;
          _localLikes = (result['totalLikes'] as int?) ?? _localLikes;
        });
        ref
            .read(postEngagementStoreProvider.notifier)
            .upsert(
              widget.postId,
              isLiked: _userHasLiked,
              totalLikes: _localLikes,
            );
      }
    } catch (e) {
      if (mounted) {
        // Roll back optimistic update if request fails.
        setState(() {
          _userHasLiked = previousLiked;
          _localLikes = previousLikes;
        });
        ref
            .read(postEngagementStoreProvider.notifier)
            .upsert(
              widget.postId,
              isLiked: _userHasLiked,
              totalLikes: _localLikes,
            );
        if (_isAuthError(e)) {
          _showAuthRequiredSnackBar();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    setState(() => _commentLoading = true);
    try {
      final service = ref.read(postServiceProvider);
      final newComment = await service.addComment(widget.postId, text);
      _commentController.clear();
      if (mounted) {
        setState(() {
          _comments = [newComment, ..._comments];
          _commentsLoaded = true;
        });
        ref
            .read(postEngagementStoreProvider.notifier)
            .upsert(widget.postId, totalComments: _comments.length);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Comment added!')));
      }
    } catch (e) {
      if (mounted) {
        if (_isAuthError(e)) {
          _showAuthRequiredSnackBar();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _commentLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final postAsync = ref.watch(postDetailProvider(widget.postId));

    return postAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text(e.toString(), textAlign: TextAlign.center),
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      ),
      data: (data) {
        final post = data['post'] as Map<String, dynamic>;
        _initLikeState(data);

        // Trigger side effects after build (safe for provider/state changes).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _loadComments();
          _recordViewOnceIfLoggedIn();
          if (!_initialEngagementSynced && mounted) {
            ref
                .read(postEngagementStoreProvider.notifier)
                .upsert(
                  widget.postId,
                  isLiked: _userHasLiked,
                  totalLikes: _localLikes,
                  totalViews: _localViews,
                  totalComments: (post['totalComments'] as int?) ?? 0,
                );
            _initialEngagementSynced = true;
          }
        });

        final bannerUrl = resolveImageUrl(post['bannerImage'] as String?);
        final mediaList = (post['media'] as List?)?.cast<String>() ?? [];
        final category = (post['category'] as Map?)?['name'] as String? ?? '';
        final publishDate = post['publishDate'] as String?;
        final formattedDate = publishDate != null
            ? DateFormat(
                'd MMM yyyy, HH:mm',
              ).format(DateTime.parse(publishDate))
            : '';

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: ResponsiveMaxWidth(
            child: CustomScrollView(
            slivers: [
              // Collapsible banner
              SliverAppBar(
                expandedHeight: bannerUrl != null ? 220 : 0,
                pinned: true,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                flexibleSpace: bannerUrl != null
                    ? FlexibleSpaceBar(
                        background: CachedNetworkImage(
                          imageUrl: bannerUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              Container(color: AppColors.bgSubtle),
                        ),
                      )
                    : null,
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category + date
                      Wrap(
                        spacing: 8,
                        children: [
                          if (category.isNotEmpty)
                            Chip(
                              label: Text(category),
                              labelStyle: textTheme.labelSmall,
                              padding: EdgeInsets.zero,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          if (formattedDate.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 14,
                                  color: colorScheme.onSurface.withOpacity(0.5),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formattedDate,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurface.withOpacity(
                                      0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Title
                      Text(
                        post['title'] as String? ?? '',
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Engagement row
                      Row(
                        children: [
                          _LikeButton(
                            liked: _userHasLiked,
                            count: _localLikes,
                            loading: _likeLoading,
                            onTap: _toggleLike,
                          ),
                          const SizedBox(width: 20),
                          Icon(
                            Icons.comment_outlined,
                            size: 20,
                            color: colorScheme.onSurface.withOpacity(0.6),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_comments.length > 0 ? _comments.length : (post['totalComments'] ?? 0)} comments',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Icon(
                            Icons.visibility_outlined,
                            size: 20,
                            color: colorScheme.onSurface.withOpacity(0.6),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$_localViews',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 32),

                      // Description
                      if ((post['description'] as String?)?.isNotEmpty ==
                          true) ...[
                        Text(
                          post['description'] as String,
                          style: textTheme.bodyLarge?.copyWith(height: 1.6),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Media gallery
                      if (mediaList.isNotEmpty) ...[
                        Text(
                          'Media',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _MediaGallery(mediaUrls: mediaList),
                        const SizedBox(height: 24),
                      ],

                      const Divider(height: 8),

                      // Comments section
                      const SizedBox(height: 16),
                      Text(
                        'Comments',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Add comment field
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentController,
                              maxLines: 3,
                              minLines: 1,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                hintText: 'Write a comment…',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _commentLoading ? null : _submitComment,
                            icon: _commentLoading
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Comment list
                      if (_comments.isEmpty && _commentsLoaded)
                        Center(
                          child: Text(
                            'No comments yet. Be the first!',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _comments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            return _CommentTile(comment: _comments[idx]);
                          },
                        ),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
            ),
          ),
        );
      },
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({
    required this.liked,
    required this.count,
    required this.loading,
    required this.onTap,
  });
  final bool liked;
  final int count;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: loading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            loading
                ? SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.primary,
                    ),
                  )
                : Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 22,
                    color: liked
                        ? Colors.red
                        : colorScheme.onSurface.withOpacity(0.6),
                  ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: liked
                    ? Colors.red
                    : colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaGallery extends StatelessWidget {
  const _MediaGallery({required this.mediaUrls});
  final List<String> mediaUrls;

  bool _isVideo(String url) =>
      RegExp(r'\.(mp4|webm|mov|avi|mkv)$', caseSensitive: false).hasMatch(url);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: mediaUrls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, idx) {
          final url = resolveImageUrl(mediaUrls[idx]) ?? mediaUrls[idx];
          final isVideo = _isVideo(mediaUrls[idx]);
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: isVideo
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(color: colorScheme.secondaryContainer),
                        Icon(
                          Icons.play_circle_outline,
                          size: 48,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ],
                    )
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        color: AppColors.bgSubtle,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          size: 32,
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});
  final Map<String, dynamic> comment;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final user = comment['user'] as Map?;
    final firstName = user?['firstName'] as String? ?? '';
    final lastName = user?['lastName'] as String? ?? '';
    final username = user?['username'] as String? ?? '';
    final displayName =
        [firstName, lastName].where((s) => s.isNotEmpty).join(' ').isNotEmpty
        ? [firstName, lastName].where((s) => s.isNotEmpty).join(' ')
        : username.isNotEmpty
        ? '@$username'
        : 'User';
    final createdAt = comment['createdAt'] as String?;
    final formattedDate = createdAt != null
        ? DateFormat('d MMM, HH:mm').format(DateTime.parse(createdAt))
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.bgSubtle,
            child: Text(
              displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.goldPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      displayName,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (formattedDate.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        formattedDate,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.4),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment['comment'] as String? ?? '',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
