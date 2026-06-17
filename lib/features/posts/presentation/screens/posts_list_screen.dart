import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../providers/post_providers.dart';
import '../../../../features/events/utils/image_url_resolver.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class PostsListScreen extends ConsumerStatefulWidget {
  const PostsListScreen({super.key});

  @override
  ConsumerState<PostsListScreen> createState() => _PostsListScreenState();
}

class _PostsListScreenState extends ConsumerState<PostsListScreen> {
  String _selectedCategoryId = '';
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Stable key for posts list provider so it doesn't restart every build.
  ({String categoryId, String search}) get _postsKey =>
      (categoryId: _selectedCategoryId, search: _searchQuery);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final categoriesAsync = ref.watch(postCategoriesProvider);
    final postsAsync = ref.watch(postsListProvider(_postsKey));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Community Posts'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search posts…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: AppColors.bgSubtle.withOpacity(0.5),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(postsListProvider(_postsKey));
          ref.invalidate(postCategoriesProvider);
        },
        child: CustomScrollView(
          slivers: [
            // Category filter chips
            SliverToBoxAdapter(
              child: categoriesAsync.when(
                data: (cats) {
                  if (cats.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: cats.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        if (idx == 0) {
                          return FilterChip(
                            label: const Text('All'),
                            selected: _selectedCategoryId.isEmpty,
                            onSelected: (_) =>
                                setState(() => _selectedCategoryId = ''),
                          );
                        }
                        final cat = cats[idx - 1];
                        return FilterChip(
                          label: Text(cat['name'] as String),
                          selected: _selectedCategoryId == cat['id'],
                          onSelected: (_) => setState(
                            () => _selectedCategoryId = cat['id'] as String,
                          ),
                        );
                      },
                    ),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),

            // Posts
            postsAsync.when(
              loading: () => SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        'Loading posts…',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pull down to refresh if this takes too long',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              error: (e, _) => SliverFillRemaining(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 48,
                          color: colorScheme.error,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Could not load posts',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          e.toString().replaceFirst('Exception: ', '').trim(),
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () =>
                              ref.invalidate(postsListProvider(_postsKey)),
                          icon: const Icon(Icons.refresh, size: 20),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              data: (data) {
                final posts = (data['posts'] as List?) ?? [];
                if (posts.isEmpty) {
                  return SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.article_outlined,
                            size: 56,
                            color: colorScheme.onSurface.withOpacity(0.3),
                          ),
                          const SizedBox(height: 12),
                          Text('No posts yet', style: textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            'Check back later.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, idx) {
                      final post = posts[idx] as Map<String, dynamic>;
                      return _PostCard(post: post);
                    }, childCount: posts.length),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});
  final Map<String, dynamic> post;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bannerUrl = resolveImageUrl(post['bannerImage'] as String?);
    final category = (post['category'] as Map?)?['name'] as String? ?? '';
    final publishDate = post['publishDate'] as String?;
    final formattedDate = publishDate != null
        ? DateFormat('d MMM yyyy').format(DateTime.parse(publishDate))
        : '';
    final description = post['description'] as String? ?? '';
    final preview = description.length > 100
        ? '${description.substring(0, 100)}…'
        : description;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.goldFaint.withOpacity(0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/posts/${post['id']}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner
            if (bannerUrl != null)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: CachedNetworkImage(
                  imageUrl: bannerUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    color: AppColors.bgSubtle,
                    child: Icon(
                      Icons.article,
                      size: 40,
                      color: AppColors.goldPrimary.withOpacity(0.5),
                    ),
                  ),
                ),
              )
            else
              Container(
                height: 100,
                color: AppColors.bgSubtle,
                child: Center(
                  child: Icon(
                    Icons.article_outlined,
                    size: 40,
                    color: AppColors.goldPrimary.withOpacity(0.5),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category + date row
                  Row(
                    children: [
                      if (category.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bgSubtle,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            category,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.goldPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (formattedDate.isNotEmpty)
                        Text(
                          formattedDate,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Title
                  Text(
                    post['title'] as String? ?? '',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  // Description preview
                  if (preview.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      preview,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withOpacity(0.65),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Engagement row
                  _PostEngagementRow(post: post),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostEngagementRow extends ConsumerStatefulWidget {
  const _PostEngagementRow({required this.post});
  final Map<String, dynamic> post;

  @override
  ConsumerState<_PostEngagementRow> createState() => _PostEngagementRowState();
}

class _PostEngagementRowState extends ConsumerState<_PostEngagementRow> {
  late bool _liked;
  late int _likes;
  bool _likeLoading = false;

  @override
  void initState() {
    super.initState();
    _liked = widget.post['userHasLiked'] == true;
    _likes = (widget.post['totalLikes'] as int?) ?? 0;
  }

  bool _isAuthError(Object e) {
    final msg = e.toString().toLowerCase();
    return msg.contains('authentication required') ||
        msg.contains('invalid or expired token') ||
        msg.contains('401');
  }

  Future<void> _toggleLike() async {
    if (_likeLoading) return;
    final previousLiked = _liked;
    final previousLikes = _likes;
    final nextLiked = !previousLiked;

    setState(() {
      _likeLoading = true;
      _liked = nextLiked;
      _likes = nextLiked
          ? previousLikes + 1
          : (previousLikes > 0 ? previousLikes - 1 : 0);
    });
    ref
        .read(postEngagementStoreProvider.notifier)
        .upsert(
          widget.post['id'] as String,
          isLiked: _liked,
          totalLikes: _likes,
        );

    try {
      final service = ref.read(postServiceProvider);
      final result = previousLiked
          ? await service.unlikePost(widget.post['id'] as String)
          : await service.likePost(widget.post['id'] as String);
      if (!mounted) return;
      setState(() {
        _liked = nextLiked;
        _likes = (result['totalLikes'] as int?) ?? _likes;
      });
      ref
          .read(postEngagementStoreProvider.notifier)
          .upsert(
            widget.post['id'] as String,
            isLiked: _liked,
            totalLikes: _likes,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _liked = previousLiked;
        _likes = previousLikes;
      });
      ref
          .read(postEngagementStoreProvider.notifier)
          .upsert(
            widget.post['id'] as String,
            isLiked: _liked,
            totalLikes: _likes,
          );
      if (_isAuthError(e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Please login to like posts.'),
            action: SnackBarAction(
              label: 'Login',
              onPressed: () => context.push('/login'),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final postId = widget.post['id'] as String;
    final liveState = ref.watch(
      postEngagementStoreProvider.select((s) => s[postId]),
    );
    final liked = liveState?.isLiked ?? _liked;
    final likes = liveState?.totalLikes ?? _likes;
    final comments =
        liveState?.totalComments ?? (widget.post['totalComments'] as int? ?? 0);
    final views =
        liveState?.totalViews ?? (widget.post['totalViews'] as int? ?? 0);
    final iconColor = liked
        ? Colors.red
        : colorScheme.onSurface.withOpacity(0.5);

    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _likeLoading ? null : _toggleLike,
          child: Row(
            children: [
              _likeLoading
                  ? SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    )
                  : Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 16,
                      color: iconColor,
                    ),
              const SizedBox(width: 4),
              Text(
                '$likes',
                style: textTheme.labelSmall?.copyWith(color: iconColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Icon(
          Icons.comment_outlined,
          size: 16,
          color: colorScheme.onSurface.withOpacity(0.5),
        ),
        const SizedBox(width: 4),
        Text(
          '$comments',
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
        const SizedBox(width: 12),
        Icon(
          Icons.visibility_outlined,
          size: 16,
          color: colorScheme.onSurface.withOpacity(0.5),
        ),
        const SizedBox(width: 4),
        Text(
          '$views',
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
      ],
    );
  }
}
