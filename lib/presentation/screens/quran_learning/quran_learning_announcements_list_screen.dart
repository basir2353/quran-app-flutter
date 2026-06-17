import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_announcements_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Full announcement list for Quran Learning (uses Quran Learning auth Dio).
class QuranLearningAnnouncementsListScreen extends ConsumerStatefulWidget {
  const QuranLearningAnnouncementsListScreen({super.key});

  @override
  ConsumerState<QuranLearningAnnouncementsListScreen> createState() =>
      _QuranLearningAnnouncementsListScreenState();
}

class _QuranLearningAnnouncementsListScreenState
    extends ConsumerState<QuranLearningAnnouncementsListScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      final raw = await fetchAnnouncementsMobile(auth.dio);
      if (!mounted) return;
      setState(() {
        _rows = prepareQlPublishedAnnouncements(raw);
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      setState(() {
        _error = msg ?? e.message ?? 'Could not load announcements.';
        _rows = [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _rows = [];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? context.backgroundColor : AppColors.bgBase;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final onCard = context.textPrimary;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final primary = context.primaryColor;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: const Text('Announcements'),
        centerTitle: true,
        elevation: 0,
      ),
      body: RefreshIndicator(
        color: primary,
        onRefresh: _load,
        child: _loading && _rows.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _error != null && _rows.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    _error!,
                    style: TextStyle(color: AppColors.error, fontSize: 14),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                itemCount: _rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final a = _rows[i];
                  final title = a['title']?.toString().trim() ?? 'Announcement';
                  final summary = a['summary']?.toString().trim();
                  final body = a['body']?.toString().trim();
                  final text = (summary != null && summary.isNotEmpty)
                      ? summary
                      : (body ?? '');
                  final dateStr =
                      a['publishedAt']?.toString() ??
                      a['createdAt']?.toString() ??
                      '';
                  final date = DateTime.tryParse(dateStr);
                  final dateLabel = date != null
                      ? MaterialLocalizations.of(
                          context,
                        ).formatShortDate(date.toLocal())
                      : (a['date']?.toString() ?? '');
                  final pinned = a['isPinned'] == true;
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: pinned
                            ? primary.withValues(alpha: 0.45)
                            : border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (pinned)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'PINNED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: primary,
                              ),
                            ),
                          ),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: onCard,
                          ),
                        ),
                        if (dateLabel.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            dateLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: onCard.withValues(alpha: 0.45),
                            ),
                          ),
                        ],
                        if (text.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            text,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: onCard.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
