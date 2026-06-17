import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/utils/responsive.dart';
import '../../utils/image_url_resolver.dart';
import '../../utils/price_parser.dart';
import '../providers/events_provider.dart';

class EventsListScreen extends ConsumerWidget {
  const EventsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(publishedEventsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: eventsAsync.when(
          loading: () => const _EventsLoading(),
          error: (error, stackTrace) => _EventsStateMessage(
            icon: Icons.event_busy_outlined,
            title: 'Failed to load events',
            message: 'Please check your connection and try again.',
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(publishedEventsProvider),
          ),
          data: (events) {
            if (events.isEmpty) {
              return const _EventsStateMessage(
                icon: Icons.event_note_outlined,
                title: 'No upcoming events',
                message:
                    'Only published events appear here. Please check again later.',
              );
            }

            final r = context.responsive;
            final hp = r.horizontalPadding;
            final useList = r.isCompact;

            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(publishedEventsProvider),
              color: AppColors.goldPrimary,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hp, 8, hp, 0),
                    sliver: const SliverToBoxAdapter(child: _EventsHeader()),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hp, 20, hp, 0),
                    sliver: SliverToBoxAdapter(
                      child: _EventsHero(totalEvents: events.length),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hp, 28, hp, 0),
                    sliver: const SliverToBoxAdapter(
                      child: _SectionTitle(
                        title: 'Upcoming Events',
                        subtitle: 'Book tickets and join community programs',
                      ),
                    ),
                  ),
                  if (useList)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hp, 16, hp, 128),
                      sliver: SliverList.separated(
                        itemCount: events.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final event = events[index];
                          return _EventCard(
                            event: event,
                            compact: false,
                            onTap: () =>
                                context.push('/events/${event['id']}'),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hp, 16, hp, 128),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: r.gridCrossAxisCount,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.72,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final event = events[index];
                            return _EventCard(
                              event: event,
                              compact: true,
                              onTap: () =>
                                  context.push('/events/${event['id']}'),
                            );
                          },
                          childCount: events.length,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EventsHeader extends StatelessWidget {
  const _EventsHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Events',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                  letterSpacing: -0.6,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Programs, gatherings and tickets',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Material(
          color: context.surfaceColor,
          elevation: 0,
          shadowColor: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => context.push('/events/my-tickets'),
            borderRadius: BorderRadius.circular(14),
            splashColor: AppColors.goldPrimary.withValues(alpha: 0.08),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.goldPrimary.withValues(alpha: 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 18,
                      color: context.primaryColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Tickets',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EventsHero extends StatelessWidget {
  const _EventsHero({required this.totalEvents});

  final int totalEvents;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 156,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E3A2F), Color(0xFF1E293B)],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)],
              ),
        boxShadow: [
          BoxShadow(
            color: AppColors.goldPrimary.withValues(
              alpha: isDark ? 0.12 : 0.18,
            ),
            blurRadius: 20,
            offset: const Offset(0, 8),
            spreadRadius: -6,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -12,
            bottom: -28,
            child: Icon(
              Icons.event_available_rounded,
              size: 120,
              color: AppColors.goldPrimary.withValues(alpha: 0.12),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$totalEvents ${totalEvents == 1 ? 'event' : 'events'} live',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: context.primaryColor,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'Reserve your place',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                  letterSpacing: -0.5,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Discover community programs and book tickets with ease.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
            letterSpacing: -0.35,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.onTap,
    this.compact = false,
  });

  final Map<String, dynamic> event;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final startDate = DateTime.tryParse(event['startDate'] as String? ?? '');
    final formattedDate = startDate != null
        ? DateFormat('EEE, d MMM yyyy').format(startDate)
        : 'Date TBD';
    final tickets = (event['tickets'] as List?) ?? [];
    final prices = tickets.map((t) => parsePrice(t['price'])).toList();
    final minPrice = prices.isNotEmpty
        ? prices.reduce((a, b) => a < b ? a : b)
        : 0.0;
    final priceLabel = prices.isEmpty
        ? 'No tickets'
        : minPrice == 0.0
        ? 'Free'
        : 'From Br ${minPrice.toStringAsFixed(2)}';
    final bannerUrl = resolveImageUrl(event['bannerImage'] as String?);
    final location = event['location'] as String?;
    final ticketCountLabel = tickets.isEmpty
        ? 'No ticket types'
        : '${tickets.length} ticket type${tickets.length == 1 ? '' : 's'}';

    return _PressableSurface(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _surfaceDecoration(context, radius: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: compact ? 16 / 9 : 16 / 8,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bannerUrl != null)
                    CachedNetworkImage(
                      imageUrl: bannerUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const _PlaceholderBanner(),
                      errorWidget: (context, url, error) =>
                          const _PlaceholderBanner(),
                    )
                  else
                    const _PlaceholderBanner(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.35),
                        ],
                        stops: const [0.55, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 16,
                compact ? 12 : 14,
                compact ? 12 : 16,
                compact ? 12 : 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          event['name'] as String? ?? 'Event',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 15 : 17,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                            letterSpacing: -0.25,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: compact ? 130 : 160,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MetaRow(
                              icon: Icons.calendar_today_rounded,
                              label: formattedDate,
                              color: context.primaryColor,
                              alignEnd: true,
                            ),
                            if (location != null && location.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              _MetaRow(
                                icon: Icons.location_on_outlined,
                                label: location,
                                color: context.textSecondary,
                                alignEnd: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 10 : 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: _PriceChip(label: priceLabel),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          ticketCountLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: context.textSecondary.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceChip extends StatelessWidget {
  const _PriceChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bgSubtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.goldPrimary.withValues(alpha: 0.15),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.goldPrimary,
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.color,
    this.alignEnd = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: alignEnd ? TextAlign.right : TextAlign.left,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.25,
      ),
    );

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(child: text),
      ],
    );

    if (alignEnd) {
      return Align(alignment: Alignment.centerRight, child: row);
    }

    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(child: text),
      ],
    );
  }
}

class _PlaceholderBanner extends StatelessWidget {
  const _PlaceholderBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgSubtle,
      child: Center(
        child: Icon(
          Icons.event_rounded,
          size: 40,
          color: AppColors.goldPrimary.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _EventsLoading extends StatelessWidget {
  const _EventsLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.goldPrimary),
    );
  }
}

class _EventsStateMessage extends StatelessWidget {
  const _EventsStateMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: _surfaceDecoration(context, radius: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: AppColors.goldPrimary),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecondary,
                  height: 1.4,
                ),
              ),
              if (onAction != null && actionLabel != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PressableSurface extends StatefulWidget {
  const _PressableSurface({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_PressableSurface> createState() => _PressableSurfaceState();
}

class _PressableSurfaceState extends State<_PressableSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (details) => setState(() => _pressed = true),
      onTapUp: (details) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

BoxDecoration _surfaceDecoration(
  BuildContext context, {
  double radius = 20,
  LinearGradient? gradient,
  Color? shadowColor,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return BoxDecoration(
    color: gradient == null ? context.surfaceColor : null,
    gradient: gradient,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: isDark
          ? context.dividerColor
          : Colors.black.withValues(alpha: 0.06),
    ),
    boxShadow: [
      BoxShadow(
        color: shadowColor ??
            (isDark
                ? Colors.black.withValues(alpha: 0.25)
                : Colors.black.withValues(alpha: 0.06)),
        blurRadius: 16,
        offset: const Offset(0, 4),
        spreadRadius: -4,
      ),
    ],
  );
}
