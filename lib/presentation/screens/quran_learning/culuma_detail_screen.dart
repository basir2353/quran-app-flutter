import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/culuma_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/culuma_provider.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_auth_service.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/presentation/screens/quran_learning/culuma_lesson_content_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/culuma_lesson_payment_screen.dart';

/// Culuma detail page — shows full info, preview, and purchase / access controls.
class CulumaDetailScreen extends ConsumerStatefulWidget {
  const CulumaDetailScreen({super.key, required this.culumaId});

  final String culumaId;

  @override
  ConsumerState<CulumaDetailScreen> createState() => _CulumaDetailScreenState();
}

class _CulumaDetailScreenState extends ConsumerState<CulumaDetailScreen> {
  bool _purchasing = false;

  Future<void> _purchase(CulumaModel culuma) async {
    setState(() => _purchasing = true);
    try {
      final storage = ref.read(authStorageProvider);
      final svc = QuranLearningAuthService(storage: storage);
      final token = await svc.getStoredToken();
      if (token != null && token.isNotEmpty) svc.setAuthToken(token);

      await purchaseCuluma(svc.dio, culuma.id);

      // Bump tick to invalidate providers so isPurchased is refreshed
      ref.read(culumasPurchaseTickProvider.notifier).state++;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Purchase successful! You now have full access.'),
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Purchase failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  Future<void> _openContent(String url) async {
    final uri = Uri.parse(resolveCulumaMediaUrl(url));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Cannot open content.')));
    }
  }

  Future<void> _openLessonContent(CulumaCourseItemModel lesson) async {
    final storage = ref.read(authStorageProvider);
    final svc = QuranLearningAuthService(storage: storage);
    final token = await svc.getStoredToken();
    if (token != null && token.isNotEmpty) svc.setAuthToken(token);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CulumaLessonContentScreen(
          title: lesson.title,
          contentType: lesson.contentType,
          contentUrl: lesson.contentUrl,
          textContent: lesson.textContent,
          dio: svc.dio,
        ),
      ),
    );
  }

  Future<void> _onLessonTap(
    CulumaModel culuma,
    CulumaCourseItemModel lesson,
  ) async {
    if (!lesson.hasAccess && lesson.priceAmount > 0) {
      await _showLessonPurchaseSheet(culuma, lesson);
      return;
    }
    if (!lesson.hasAccess) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This lesson is not available yet.')),
        );
      }
      return;
    }
    await _openLessonContent(lesson);
  }

  Future<void> _showLessonPurchaseSheet(
    CulumaModel culuma,
    CulumaCourseItemModel lesson,
  ) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CulumaLessonPaymentScreen(
          culumaId: culuma.id,
          lessonId: lesson.id,
          lessonTitle: lesson.title,
          priceLabel: lesson.priceLabel,
        ),
      ),
    );
    if (paid != true || !mounted) return;
    ref.read(culumasPurchaseTickProvider.notifier).state++;
    final refreshed = await ref.read(
      culumaDetailProvider(widget.culumaId).future,
    );
    if (!mounted) return;
    CulumaCourseItemModel? updated;
    for (final it
        in refreshed?.courseItems ?? const <CulumaCourseItemModel>[]) {
      if (it.id == lesson.id) {
        updated = it;
        break;
      }
    }
    if (updated != null && updated.hasAccess) {
      await _openLessonContent(updated);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lesson unlocked. Tap the card to open it.'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final culumaAsync = ref.watch(culumaDetailProvider(widget.culumaId));

    return culumaAsync.when(
      loading: () => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: context.backgroundColor,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: context.textPrimary,
              size: 20,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(
            'Culuma',
            style: TextStyle(
              color: context.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: AppBar(
          backgroundColor: context.backgroundColor,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: context.textPrimary,
              size: 20,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(
            'Culuma',
            style: TextStyle(
              color: context.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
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
                  color: context.textSecondary,
                ),
                const SizedBox(height: 8),
                Text(e.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(culumaDetailProvider(widget.culumaId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (culuma) {
        if (culuma == null) {
          return Scaffold(
            backgroundColor: context.backgroundColor,
            appBar: AppBar(
              backgroundColor: context.backgroundColor,
              elevation: 0,
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: context.textPrimary,
                  size: 20,
                ),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Text(
                'Culuma',
                style: TextStyle(
                  color: context.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            body: const Center(child: Text('Culuma not found.')),
          );
        }
        return _CulumaDetailBody(
          culuma: culuma,
          purchasing: _purchasing,
          onPurchase: () => _purchase(culuma),
          onOpenContent: _openContent,
          onOpenPreview: _openContent,
          onLessonTap: (lesson) => _onLessonTap(culuma, lesson),
        );
      },
    );
  }
}

// ─── Section heading (student detail) ───────────────────────────────────────

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.parentContext, required this.title});
  final BuildContext parentContext;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 2),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: parentContext.textSecondary.withValues(alpha: 0.85),
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.25,
          height: 1.2,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

// ─── Body ──────────────────────────────────────────────────────────────────────

class _CulumaDetailBody extends StatelessWidget {
  const _CulumaDetailBody({
    required this.culuma,
    required this.purchasing,
    required this.onPurchase,
    required this.onOpenContent,
    required this.onOpenPreview,
    required this.onLessonTap,
  });

  final CulumaModel culuma;
  final bool purchasing;
  final VoidCallback onPurchase;
  final ValueChanged<String> onOpenContent;
  final ValueChanged<String> onOpenPreview;
  final ValueChanged<CulumaCourseItemModel> onLessonTap;

  bool get _hasAccess =>
      culuma.isPurchased || culuma.isFree || culuma.priceAmount == 0;

  bool get _anyPaidLessonLocked {
    final items = culuma.courseItems;
    if (items == null || items.isEmpty) return false;
    return items.any((l) => l.priceAmount > 0 && !l.hasAccess);
  }

  String get _priceLabel {
    if (_anyPaidLessonLocked && (culuma.priceAmount == 0 || culuma.isFree)) {
      return 'Paid lessons: tap a card to pay with your chosen method';
    }
    if (_hasAccess) return 'You have access';
    return '${culuma.priceAmount.toStringAsFixed(0)} ${culuma.currency}';
  }

  IconData get _contentIcon {
    switch (culuma.contentType) {
      case 'video':
        return Icons.play_circle_fill;
      case 'audio':
        return Icons.headphones;
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'image':
        return Icons.image_outlined;
      default:
        return Icons.article;
    }
  }

  static IconData _iconForLessonType(String type) {
    switch (type) {
      case 'video':
        return Icons.play_circle_outline_rounded;
      case 'audio':
        return Icons.headphones_rounded;
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'image':
        return Icons.image_outlined;
      default:
        return Icons.article_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final noUnderline = TextStyle(
      decoration: TextDecoration.none,
      decorationColor: Colors.transparent,
    );

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: DefaultTextStyle.merge(
        style: noUnderline,
        child: CustomScrollView(
          slivers: [
            // ── App bar with thumbnail ──
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: context.primaryColor,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              iconTheme: const IconThemeData(color: Colors.white),
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsetsDirectional.only(
                  start: 56,
                  bottom: 14,
                  end: 16,
                ),
                title: Text(
                  culuma.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    decoration: TextDecoration.none,
                    shadows: const [
                      Shadow(
                        offset: Offset(0, 1),
                        blurRadius: 6,
                        color: Color(0x99000000),
                      ),
                      Shadow(
                        offset: Offset(0, 0),
                        blurRadius: 12,
                        color: Color(0x66000000),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                background: culuma.thumbnailUrl != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            resolveCulumaMediaUrl(culuma.thumbnailUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, _) => Container(
                              color: context.primaryColor.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  context.primaryColor.withValues(alpha: 0.85),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Container(
                        color: context.primaryColor.withValues(alpha: 0.2),
                        child: Center(
                          child: Icon(
                            _contentIcon,
                            size: 72,
                            color: context.primaryColor,
                          ),
                        ),
                      ),
              ),
            ),

            // ── Content ──
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Type + category chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Pill(
                        label: culuma.contentType.toUpperCase(),
                        icon: _contentIcon,
                      ),
                      if (culuma.category != null)
                        _Pill(label: culuma.category!),
                      if (culuma.isFeatured)
                        _Pill(
                          label: 'Featured',
                          icon: Icons.star_rounded,
                          color: const Color(0xFFF59E0B),
                        ),
                    ],
                  ),

                  const SizedBox(height: 18),
                  _SectionHeading(parentContext: context, title: 'About'),
                  if (culuma.description.isNotEmpty)
                    Text(
                      culuma.description,
                      style: TextStyle(
                        color: context.textPrimary,
                        fontSize: 15,
                        height: 1.55,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    )
                  else
                    Text(
                      'No description.',
                      style: TextStyle(
                        color: context.textSecondary.withValues(alpha: 0.75),
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        decoration: TextDecoration.none,
                      ),
                    ),

                  if (culuma.courseItems != null &&
                      culuma.courseItems!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _SectionHeading(
                      parentContext: context,
                      title: 'Course lessons',
                    ),
                    const SizedBox(height: 10),
                    ...culuma.courseItems!.map((lesson) {
                      final lockedPaid =
                          !lesson.hasAccess && lesson.priceAmount > 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: context.surfaceColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: context.dividerColor.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => onLessonTap(lesson),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                12,
                                12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          lesson.title,
                                          style: TextStyle(
                                            color: context.textPrimary,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                            height: 1.25,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: context.primaryColor
                                              .withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          lesson.priceLabel,
                                          style: TextStyle(
                                            color: context.primaryColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (lesson.description.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      lesson.description,
                                      style: TextStyle(
                                        color: context.textSecondary.withValues(
                                          alpha: 0.9,
                                        ),
                                        fontSize: 13,
                                        height: 1.4,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      _Pill(
                                        label: lesson.contentType.toUpperCase(),
                                        icon: _iconForLessonType(
                                          lesson.contentType,
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        lockedPaid
                                            ? Icons.lock_outline_rounded
                                            : Icons.touch_app_outlined,
                                        size: 18,
                                        color: context.textSecondary.withValues(
                                          alpha: 0.7,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        lockedPaid
                                            ? 'Tap to purchase'
                                            : 'Tap to open',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: context.textSecondary
                                              .withValues(alpha: 0.75),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],

                  const SizedBox(height: 20),
                  _SectionHeading(parentContext: context, title: 'Details'),

                  // Stats row
                  Row(
                    children: [
                      if (culuma.durationSecs > 0) ...[
                        Icon(
                          Icons.timer_outlined,
                          size: 14,
                          color: context.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDuration(culuma.durationSecs),
                          style: TextStyle(
                            color: context.textSecondary,
                            fontSize: 13,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      if (culuma.allowDownload &&
                          culuma.contentType == 'pdf') ...[
                        Icon(
                          Icons.download_outlined,
                          size: 14,
                          color: context.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Downloadable',
                          style: TextStyle(
                            color: context.textSecondary,
                            fontSize: 13,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Progress bar (if in progress)
                  if (culuma.progress != null &&
                      culuma.durationSecs > 0 &&
                      !culuma.progress!.isComplete) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value:
                                  culuma.progress!.positionSecs /
                                  culuma.durationSecs,
                              backgroundColor: context.dividerColor.withValues(
                                alpha: 0.3,
                              ),
                              valueColor: AlwaysStoppedAnimation(
                                context.primaryColor,
                              ),
                              minHeight: 6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${(culuma.progress!.positionSecs / culuma.durationSecs * 100).toInt()}%',
                          style: TextStyle(
                            color: context.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (culuma.progress?.isComplete == true) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Color(0xFF2E7D32),
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'You have completed this Culuma',
                            style: TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),
                  _SectionHeading(
                    parentContext: context,
                    title: 'Content & access',
                  ),

                  // Preview section (free sample)
                  if (culuma.previewUrl != null && !_hasAccess) ...[
                    Text(
                      'Free preview',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => onOpenPreview(culuma.previewUrl!),
                      icon: const Icon(Icons.play_arrow_outlined),
                      label: const Text('Watch free preview'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.primaryColor,
                        side: BorderSide(color: context.primaryColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 16,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Text content (for text-type culumas, if accessible)
                  if (culuma.contentType == 'text' &&
                      culuma.textContent != null &&
                      _hasAccess) ...[
                    _SectionHeading(
                      parentContext: context,
                      title: 'Lesson text',
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(
                        culuma.textContent!,
                        style: TextStyle(
                          color: context.textPrimary,
                          height: 1.7,
                          fontSize: 14,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ── CTA: access or purchase ──
                  _CtaSection(
                    culuma: culuma,
                    hasAccess: _hasAccess,
                    paidLessonsPending: _anyPaidLessonLocked,
                    purchasing: purchasing,
                    priceLabel: _priceLabel,
                    onPurchase: onPurchase,
                    onOpenContent: culuma.contentUrl != null
                        ? () => onOpenContent(culuma.contentUrl!)
                        : null,
                  ),

                  const SizedBox(height: 32),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (m >= 60) {
      final h = m ~/ 60;
      final rem = m % 60;
      return '${h}h ${rem}m';
    }
    return '${m}m ${s}s';
  }
}

// ─── CTA section ─────────────────────────────────────────────────────────────

class _CtaSection extends StatelessWidget {
  const _CtaSection({
    required this.culuma,
    required this.hasAccess,
    required this.paidLessonsPending,
    required this.purchasing,
    required this.priceLabel,
    required this.onPurchase,
    required this.onOpenContent,
  });

  final CulumaModel culuma;
  final bool hasAccess;
  final bool paidLessonsPending;
  final bool purchasing;
  final String priceLabel;
  final VoidCallback onPurchase;
  final VoidCallback? onOpenContent;

  @override
  Widget build(BuildContext context) {
    if (hasAccess) {
      final pending = paidLessonsPending;
      final accent = pending
          ? const Color(0xFFB45309)
          : const Color(0xFF2E7D32);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(
                  pending ? Icons.payments_outlined : Icons.check_circle,
                  color: accent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    priceLabel,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onOpenContent != null && culuma.contentType != 'text') ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onOpenContent,
              icon: const Icon(Icons.open_in_new),
              label: Text(_accessButtonLabel),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ],
      );
    }

    // Not purchased
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.dividerColor.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline,
                    color: context.textSecondary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Purchase to unlock full access',
                    style: TextStyle(
                      color: context.textSecondary,
                      fontSize: 13,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: purchasing ? null : onPurchase,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: purchasing
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        priceLabel == '0.00 ${culuma.currency}' ||
                                culuma.priceAmount == 0
                            ? 'Get for Free'
                            : 'Purchase — $priceLabel',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String get _accessButtonLabel {
    switch (culuma.contentType) {
      case 'video':
        return 'Watch now';
      case 'audio':
        return 'Listen now';
      case 'pdf':
        return culuma.allowDownload ? 'Open / Download PDF' : 'Open PDF';
      default:
        return 'Open';
    }
  }
}

// ─── Helper widgets ───────────────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.icon, this.color});
  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.primaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: c),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: c,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}
