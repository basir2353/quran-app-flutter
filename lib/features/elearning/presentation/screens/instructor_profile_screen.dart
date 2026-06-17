import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/elearning/presentation/providers/lms_providers.dart';
import 'package:quran_app/features/elearning/presentation/screens/lms_product_content_screen.dart';

/// Instructor page for learners: **Info**, **Courses**, **Products** (study materials / coins).
class InstructorProfileScreen extends ConsumerWidget {
  const InstructorProfileScreen({super.key, required this.instructorId});

  final String instructorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(instructorLearnerProfileProvider(instructorId));

    return async.when(
      loading: () => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: context.surfaceColor,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.pop(),
          ),
          title: const Text('Instructor'),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: context.surfaceColor,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.pop(),
          ),
          title: const Text('Instructor'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppColors.primary.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 12),
                Text(
                  e.toString().replaceAll('Exception:', '').trim(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(
                    instructorLearnerProfileProvider(instructorId),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (data) {
        final inst = data['instructor'];
        final instMap = inst is Map
            ? Map<String, dynamic>.from(inst)
            : <String, dynamic>{};
        final name = instMap['name']?.toString().trim().isNotEmpty == true
            ? instMap['name'].toString().trim()
            : 'Instructor';

        final productsRaw = data['products'];
        final products = <Map<String, dynamic>>[];
        if (productsRaw is List) {
          for (final e in productsRaw) {
            if (e is Map) products.add(Map<String, dynamic>.from(e));
          }
        }

        final coursesRaw = data['courses'];
        final courses = <Map<String, dynamic>>[];
        if (coursesRaw is List) {
          for (final e in coursesRaw) {
            if (e is Map) courses.add(Map<String, dynamic>.from(e));
          }
        }

        final coinBalance = (data['viewerCoinBalance'] as num?)?.toInt();

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: context.backgroundColor,
            appBar: AppBar(
              backgroundColor: context.surfaceColor,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.pop(),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (coinBalance != null)
                    Text(
                      'Your coins: $coinBalance',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary.withValues(alpha: 0.9),
                      ),
                    ),
                ],
              ),
              bottom: TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: context.textSecondary,
                indicatorColor: AppColors.primary,
                tabs: const [
                  Tab(text: 'Info'),
                  Tab(text: 'Courses'),
                  Tab(text: 'Products'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _InfoTab(instMap: instMap),
                _CoursesTab(courses: courses),
                _ProductsTab(products: products, instructorId: instructorId),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InfoTab extends StatelessWidget {
  const _InfoTab({required this.instMap});
  final Map<String, dynamic> instMap;

  @override
  Widget build(BuildContext context) {
    final avatar = resolveImageUrl(instMap['avatarUrl']?.toString());
    final email = instMap['email']?.toString().trim() ?? '';
    final bio = instMap['bio']?.toString().trim() ?? '';
    final address = instMap['address']?.toString().trim() ?? '';
    final expertiseRaw = instMap['expertise'];
    final expertise = <String>[];
    if (expertiseRaw is List) {
      for (final x in expertiseRaw) {
        final s = x?.toString().trim() ?? '';
        if (s.isNotEmpty) expertise.add(s);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 48,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            backgroundImage: avatar != null && avatar.isNotEmpty
                ? CachedNetworkImageProvider(avatar)
                : null,
            child: avatar == null || avatar.isEmpty
                ? Icon(
                    Icons.person_rounded,
                    size: 52,
                    color: AppColors.primary.withValues(alpha: 0.6),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        if (email.isNotEmpty) ...[
          Text(
            'Email',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email,
            style: TextStyle(fontSize: 14, color: context.textPrimary),
          ),
          const SizedBox(height: 16),
        ],
        if (bio.isNotEmpty) ...[
          Text(
            'About',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            bio,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (expertise.isNotEmpty) ...[
          Text(
            'Expertise',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: expertise
                .map(
                  (t) => Chip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.2),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
        ],
        if (address.isNotEmpty) ...[
          Text(
            'Location',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            address,
            style: TextStyle(fontSize: 14, color: context.textPrimary),
          ),
        ],
        if (email.isEmpty &&
            bio.isEmpty &&
            expertise.isEmpty &&
            address.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              'This instructor has not added a detailed profile yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.textSecondary),
            ),
          ),
      ],
    );
  }
}

class _CoursesTab extends StatelessWidget {
  const _CoursesTab({required this.courses});
  final List<Map<String, dynamic>> courses;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) {
      return Center(
        child: Text(
          'No published courses yet.',
          style: TextStyle(color: context.textSecondary),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: courses.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final c = courses[i];
        final id = c['id']?.toString() ?? '';
        final title = c['title']?.toString() ?? 'Course';
        final thumb = resolveImageUrl(c['thumbnail']?.toString());
        final type = c['courseType']?.toString() ?? '';
        final n = (c['lessonsCount'] as num?)?.toInt() ?? 0;
        return Material(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: id.isEmpty
                ? null
                : () => context.push('/e-learning/course/$id'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 72,
                      height: 52,
                      child: thumb != null && thumb.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: thumb,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) =>
                                  _coursePlaceholder(type),
                            )
                          : _coursePlaceholder(type),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n > 0
                              ? '$n lesson${n == 1 ? '' : 's'}'
                              : (type.isNotEmpty ? type : 'Course'),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _coursePlaceholder(String type) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.1),
      child: Icon(
        type == 'pdf'
            ? Icons.picture_as_pdf_outlined
            : Icons.play_circle_outline_rounded,
        color: AppColors.primary.withValues(alpha: 0.5),
      ),
    );
  }
}

class _ProductsTab extends ConsumerStatefulWidget {
  const _ProductsTab({required this.products, required this.instructorId});

  final List<Map<String, dynamic>> products;
  final String instructorId;

  @override
  ConsumerState<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends ConsumerState<_ProductsTab> {
  String? _busyProductId;

  void _openInApp(
    BuildContext context, {
    required String title,
    required String fileUrl,
    String? mimeType,
    String? fileName,
  }) {
    context.push(
      '/e-learning/lms-product-content',
      extra: <String, dynamic>{
        'title': title,
        'url': fileUrl,
        'mimeType': mimeType,
        'fileName': fileName,
      },
    );
  }

  Future<void> _confirmPurchase(
    BuildContext context, {
    required String productId,
    required String productTitle,
    required int priceCoins,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlock material'),
        content: Text(
          priceCoins <= 0
              ? 'Get “$productTitle” for free?'
              : 'Spend $priceCoins coins to unlock “$productTitle”?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(priceCoins <= 0 ? 'Get' : 'Pay $priceCoins coins'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busyProductId = productId);
    try {
      final r = await ref
          .read(lmsServiceProvider)
          .purchaseInstructorProduct(productId);
      ref.invalidate(instructorLearnerProfileProvider(widget.instructorId));
      if (!context.mounted) return;
      final msg = r.alreadyOwned
          ? 'You already own this material.'
          : priceCoins <= 0
          ? 'Unlocked. Balance: ${r.coinBalance} coins.'
          : 'Unlocked for $priceCoins coins. Balance: ${r.coinBalance}.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } catch (e) {
      if (!context.mounted) return;
      final err = e.toString().replaceAll('Exception:', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _busyProductId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    if (products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No study materials listed yet. Instructors can add PDFs and other files from the admin portal.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textSecondary, height: 1.4),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final p = products[i];
        final id = p['id']?.toString() ?? '';
        final title = p['title']?.toString() ?? 'Product';
        final desc = p['description']?.toString().trim() ?? '';
        final coins = (p['priceCoins'] as num?)?.toInt() ?? 0;
        final unlocked = p['unlocked'] == true;
        final fileUrl = p['fileUrl']?.toString();
        final fileName = p['fileName']?.toString() ?? '';
        final mimeType = p['mimeType']?.toString();
        final busy = _busyProductId == id && id.isNotEmpty;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.monetization_on_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    coins <= 0 ? 'Free' : '$coins coins',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  desc,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: context.textSecondary,
                  ),
                ),
              ],
              if (fileName.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  fileName,
                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              if (unlocked && fileUrl != null && fileUrl.trim().isNotEmpty) ...[
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => _openInApp(
                          context,
                          title: title,
                          fileUrl: fileUrl,
                          mimeType: mimeType,
                          fileName: fileName,
                        ),
                  icon: Icon(switch (LmsProductContentScreen.materialKind(
                    mimeType,
                    fileName,
                  )) {
                    'video' => Icons.play_circle_outline_rounded,
                    'image' => Icons.image_outlined,
                    _ => Icons.picture_as_pdf_outlined,
                  }, size: 20),
                  label: const Text('View in app'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ] else ...[
                Text(
                  'Purchase to view inside the app (PDF, image, or video).',
                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: busy || id.isEmpty
                      ? null
                      : () => _confirmPurchase(
                          context,
                          productId: id,
                          productTitle: title,
                          priceCoins: coins,
                        ),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.lock_open_rounded, size: 20),
                  label: Text(
                    coins <= 0 ? 'Unlock free' : 'Unlock for $coins coins',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
