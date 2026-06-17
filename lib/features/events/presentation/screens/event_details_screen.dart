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

class EventDetailsScreen extends ConsumerWidget {
  const EventDetailsScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventDetailProvider(eventId));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: eventAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.goldPrimary),
        ),
        error: (e, _) => _ErrorState(onBack: () => context.pop()),
        data: (event) => _EventDetailsBody(event: event, eventId: eventId),
      ),
    );
  }
}

class _EventDetailsBody extends StatelessWidget {
  const _EventDetailsBody({required this.event, required this.eventId});

  final Map<String, dynamic> event;
  final String eventId;

  String _formatDateRange(DateTime? start, DateTime? end) {
    if (start == null) return 'Date TBD';
    final datePart = DateFormat('EEE, d MMM yyyy').format(start);
    if (end == null) {
      return '$datePart · ${DateFormat('HH:mm').format(start)}';
    }
    final sameDay = start.year == end.year &&
        start.month == end.month &&
        start.day == end.day;
    final sameTime = start.hour == end.hour && start.minute == end.minute;
    if (sameDay && sameTime) {
      return '$datePart · ${DateFormat('HH:mm').format(start)}';
    }
    if (sameDay) {
      return '$datePart · ${DateFormat('HH:mm').format(start)} – ${DateFormat('HH:mm').format(end)}';
    }
    return '${DateFormat('EEE, d MMM · HH:mm').format(start)} – ${DateFormat('EEE, d MMM · HH:mm').format(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final tickets = (event['tickets'] as List?) ?? [];
    final startDate = DateTime.tryParse(event['startDate'] as String? ?? '');
    final endDate = DateTime.tryParse(event['endDate'] as String? ?? '');
    final bannerUrl = resolveImageUrl(event['bannerImage'] as String?);
    final location = event['location'] as String?;
    final address = event['address'] as String?;
    final description = event['description'] as String?;
    final hp = context.responsive.horizontalPadding;
    final dateLabel = _formatDateRange(startDate, endDate);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar(
          expandedHeight: 260,
          pinned: true,
          stretch: true,
          backgroundColor: context.surfaceColor,
          surfaceTintColor: Colors.transparent,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: _CircleIconButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => context.pop(),
            ),
          ),
          flexibleSpace: FlexibleSpaceBar(
            stretchModes: const [StretchMode.zoomBackground],
            background: Stack(
              fit: StackFit.expand,
              children: [
                if (bannerUrl != null)
                  CachedNetworkImage(
                    imageUrl: bannerUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const _BannerPlaceholder(),
                  )
                else
                  const _BannerPlaceholder(),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.15),
                        Colors.black.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hp, 20, hp, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              event['name'] as String? ?? 'Event',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                                letterSpacing: -0.4,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 168),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _MetaChip(
                                  icon: Icons.calendar_today_rounded,
                                  label: dateLabel,
                                  color: context.primaryColor,
                                ),
                                if (location != null && location.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  _MetaChip(
                                    icon: Icons.location_on_outlined,
                                    label: location,
                                    color: context.textSecondary,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (address != null &&
                          address.isNotEmpty &&
                          address != location) ...[
                        const SizedBox(height: 14),
                        _DetailTile(
                          icon: Icons.map_outlined,
                          label: 'Address',
                          value: address,
                        ),
                      ],
                    ],
                  ),
                ),
                if (description != null && description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'About',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          description,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            fontWeight: FontWeight.w500,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'Tickets',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const Spacer(),
                    if (tickets.isNotEmpty)
                      TextButton.icon(
                        onPressed: () =>
                            context.push('/events/$eventId/my-tickets'),
                        icon: Icon(
                          Icons.confirmation_number_outlined,
                          size: 18,
                          color: context.primaryColor,
                        ),
                        label: Text(
                          'My Tickets',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.primaryColor,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          backgroundColor:
                              AppColors.goldPrimary.withValues(alpha: 0.08),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (tickets.isEmpty)
                  _SurfaceCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: context.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No ticket types available yet.',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...tickets.map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _TicketCard(
                        ticket: t as Map<String, dynamic>,
                        onBook: () => context.push(
                          '/events/$eventId/book',
                          extra: {'ticket': t, 'event': event},
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgSubtle.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondary,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onBook});

  final Map<String, dynamic> ticket;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final price = parsePrice(ticket['price']);
    final available = (ticket['totalTickets'] as int? ?? 0) -
        (ticket['soldTickets'] as int? ?? 0);
    final isSoldOut = available <= 0;
    final priceLabel =
        price == 0.0 ? 'Free' : 'Br ${price.toStringAsFixed(2)}';

    return _SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isSoldOut
                  ? context.textSecondary.withValues(alpha: 0.08)
                  : AppColors.bgSubtle,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.confirmation_number_rounded,
              size: 24,
              color: isSoldOut
                  ? context.textSecondary
                  : context.primaryColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ticket['ticketName'] as String? ?? 'Ticket',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isSoldOut
                        ? context.textSecondary
                        : context.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isSoldOut ? 'Sold out' : '$available available',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSoldOut
                        ? AppColors.error
                        : context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                priceLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isSoldOut
                      ? context.textSecondary
                      : context.primaryColor,
                ),
              ),
              const SizedBox(height: 8),
              if (!isSoldOut)
                FilledButton(
                  onPressed: onBook,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.goldPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Book',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? context.dividerColor
              : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: -4,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _BannerPlaceholder extends StatelessWidget {
  const _BannerPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgSubtle,
      child: Center(
        child: Icon(
          Icons.event_rounded,
          size: 56,
          color: AppColors.goldPrimary.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            const Spacer(),
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppColors.error,
            ),
            const SizedBox(height: 14),
            Text(
              'Failed to load event',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textSecondary),
            ),
            const Spacer(),
            FilledButton(
              onPressed: onBack,
              child: const Text('Go back'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
