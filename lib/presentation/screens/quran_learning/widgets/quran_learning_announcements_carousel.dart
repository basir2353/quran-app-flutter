import 'dart:async';

import 'package:flutter/material.dart';

/// Title, date line, and body snippet for one announcement row (mobile API or teacher dash).
@immutable
class QuranLearningAnnouncementCardData {
  const QuranLearningAnnouncementCardData({
    required this.title,
    required this.dateLabel,
    required this.body,
    this.pinned = false,
  });

  final String title;
  final String dateLabel;
  final String body;
  final bool pinned;
}

String _titleFromMap(Map<String, dynamic> a) =>
    a['title']?.toString().trim() ?? 'Announcement';

String _bodyFromMap(Map<String, dynamic> a) {
  final summary = a['summary']?.toString().trim();
  final body = a['body']?.toString().trim();
  if (summary != null && summary.isNotEmpty) return summary;
  if (body != null && body.isNotEmpty) return body;
  return '';
}

String _dateLabelFromMap(BuildContext context, Map<String, dynamic> a) {
  final direct = a['date']?.toString().trim();
  if (direct != null && direct.isNotEmpty) return direct;
  final dateStr =
      a['publishedAt']?.toString() ?? a['createdAt']?.toString() ?? '';
  final date = DateTime.tryParse(dateStr);
  if (date == null) return '';
  return MaterialLocalizations.of(context).formatShortDate(date.toLocal());
}

bool _pinnedFromMap(Map<String, dynamic> a) => a['isPinned'] == true;

/// Auto-advancing announcements carousel for Quran Learning dashboards.
/// Place a "View all" action in the section header row next to the title.
class QuranLearningAnnouncementsCarousel extends StatefulWidget {
  const QuranLearningAnnouncementsCarousel({
    super.key,
    required this.items,
    required this.loading,
    required this.cardBg,
    required this.border,
    required this.onCard,
    required this.primary,
    this.emptyMessage =
        'No announcements yet. Your center publishes these from the admin portal.',
    this.autoAdvance = const Duration(seconds: 6),
  });

  final List<Map<String, dynamic>> items;
  final bool loading;
  final Color cardBg;
  final Color border;
  final Color onCard;
  final Color primary;
  final String emptyMessage;
  final Duration autoAdvance;

  @override
  State<QuranLearningAnnouncementsCarousel> createState() =>
      _QuranLearningAnnouncementsCarouselState();
}

class _QuranLearningAnnouncementsCarouselState
    extends State<QuranLearningAnnouncementsCarousel> {
  late final PageController _pageController;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant QuranLearningAnnouncementsCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _index = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (!mounted || widget.items.length < 2) return;
    _timer = Timer.periodic(widget.autoAdvance, (_) {
      if (!mounted || !(_pageController.hasClients)) return;
      final next = (_index + 1) % widget.items.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading && widget.items.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (widget.items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: widget.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: widget.border),
        ),
        child: Text(
          widget.emptyMessage,
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: widget.onCard.withValues(alpha: 0.72),
          ),
        ),
      );
    }

    final h = 168.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: h,
          child: PageView.builder(
            controller: _pageController,
            itemCount: widget.items.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              _restartTimer();
            },
            itemBuilder: (context, i) {
              final a = widget.items[i];
              final data = QuranLearningAnnouncementCardData(
                title: _titleFromMap(a),
                dateLabel: _dateLabelFromMap(context, a),
                body: _bodyFromMap(a),
                pinned: _pinnedFromMap(a),
              );
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _AnnouncementCarouselCard(
                  data: data,
                  cardBg: widget.cardBg,
                  border: widget.border,
                  onCard: widget.onCard,
                  primary: widget.primary,
                ),
              );
            },
          ),
        ),
        if (widget.items.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.items.length, (i) {
              final active = i == _index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: active
                      ? widget.primary
                      : widget.primary.withValues(alpha: 0.22),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _AnnouncementCarouselCard extends StatelessWidget {
  const _AnnouncementCarouselCard({
    required this.data,
    required this.cardBg,
    required this.border,
    required this.onCard,
    required this.primary,
  });

  final QuranLearningAnnouncementCardData data;
  final Color cardBg;
  final Color border;
  final Color onCard;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: data.pinned ? primary.withValues(alpha: 0.45) : border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (data.pinned)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'PINNED',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: primary,
                ),
              ),
            ),
          Text(
            data.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: onCard,
            ),
          ),
          if (data.dateLabel.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              data.dateLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: onCard.withValues(alpha: 0.45),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              data.body.isEmpty ? ' ' : data.body,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: onCard.withValues(alpha: 0.72),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
