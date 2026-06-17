import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_tasks_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Full transaction list for teacher commission (paid course enrollments).
class QuranLearningTeacherEarningsDetailScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherEarningsDetailScreen({super.key});

  @override
  ConsumerState<QuranLearningTeacherEarningsDetailScreen> createState() =>
      _QuranLearningTeacherEarningsDetailScreenState();
}

class _QuranLearningTeacherEarningsDetailScreenState
    extends ConsumerState<QuranLearningTeacherEarningsDetailScreen> {
  static const int _pageSize = 25;

  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  int _totalPages = 1;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _error;
  Map<String, dynamic>? _summary;
  String _currency = 'ETB';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _initialLoading = true;
        _error = null;
        _page = 1;
        _items.clear();
      });
    } else {
      if (_loadingMore || _page >= _totalPages) return;
      setState(() {
        _loadingMore = true;
        _error = null;
      });
    }

    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.ensureAuthTokenOnDio();

    final nextPage = reset ? 1 : _page + 1;
    try {
      final data = await fetchQuranTeacherEarnings(
        auth.dio,
        page: nextPage,
        limit: _pageSize,
      );
      if (!mounted) return;

      final cur = data['currency']?.toString();
      if (cur != null && cur.isNotEmpty) _currency = cur;

      final sum = data['summary'];
      if (sum is Map) {
        _summary = Map<String, dynamic>.from(sum);
      }

      final pag = data['pagination'];
      if (pag is Map) {
        _totalPages = (pag['totalPages'] as num?)?.toInt() ?? 1;
      }

      final raw = data['transactions'];
      final batch = raw is List
          ? raw
                .map(
                  (e) => e is Map
                      ? Map<String, dynamic>.from(e)
                      : <String, dynamic>{},
                )
                .where((m) => m.isNotEmpty)
                .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(batch);
          _page = 1;
        } else {
          _items.addAll(batch);
          _page = nextPage;
        }
        _initialLoading = false;
        _loadingMore = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        _error = e.response?.data is Map
            ? (e.response!.data as Map)['error']?.toString()
            : e.message ?? 'Could not load earnings.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        _error = e.toString();
      });
    }
  }

  String _money(num? v) {
    final n = v?.toDouble() ?? 0;
    return '$_currency ${n.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final pageBg = context.backgroundColor;
    final onCard = context.textPrimary;
    final border = context.dividerColor.withValues(
      alpha: context.isDark ? 0.45 : 0.75,
    );
    final cardBg = context.isDark ? AppColors.surfaceDark : Colors.white;
    final primary = context.primaryColor;

    final month = (_summary?['monthTotal'] as num?)?.toDouble() ?? 0;
    final allTime = (_summary?['allTimeTotal'] as num?)?.toDouble() ?? 0;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: const Text('Earnings details'),
        backgroundColor: pageBg,
        foregroundColor: onCard,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: RefreshIndicator(
        color: primary,
        onRefresh: () => _load(reset: true),
        child: _initialLoading && _items.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(color: AppColors.error, fontSize: 14),
                      ),
                    ),
                  Text(
                    'Each line is your share when a learner enrolled in a paid Quran Learning course.',
                    style: TextStyle(
                      fontSize: 13,
                      color: onCard.withValues(alpha: 0.72),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryChip(
                          label: 'This month',
                          value: _money(month),
                          cardBg: cardBg,
                          border: border,
                          onCard: onCard,
                          primary: primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryChip(
                          label: 'All-time',
                          value: _money(allTime),
                          cardBg: cardBg,
                          border: border,
                          onCard: onCard,
                          primary: primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Transactions (${_items.length})',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: onCard,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_items.isEmpty && !_initialLoading)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'No commission records yet.',
                          style: TextStyle(
                            color: onCard.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    )
                  else
                    ..._items.map(
                      (row) => _TransactionTile(
                        row: row,
                        cardBg: cardBg,
                        border: border,
                        onCard: onCard,
                        primary: primary,
                        money: _money,
                      ),
                    ),
                  if (_page < _totalPages) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: OutlinedButton(
                        onPressed: _loadingMore
                            ? null
                            : () => _load(reset: false),
                        child: _loadingMore
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Load more'),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.cardBg,
    required this.border,
    required this.onCard,
    required this.primary,
  });

  final String label;
  final String value;
  final Color cardBg;
  final Color border;
  final Color onCard;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: onCard.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatefulWidget {
  const _TransactionTile({
    required this.row,
    required this.cardBg,
    required this.border,
    required this.onCard,
    required this.primary,
    required this.money,
  });

  final Map<String, dynamic> row;
  final Color cardBg;
  final Color border;
  final Color onCard;
  final Color primary;
  final String Function(num? v) money;

  @override
  State<_TransactionTile> createState() => _TransactionTileState();
}

class _TransactionTileState extends State<_TransactionTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final createdRaw = row['createdAt']?.toString();
    DateTime? created;
    if (createdRaw != null && createdRaw.isNotEmpty) {
      created = DateTime.tryParse(createdRaw)?.toLocal();
    }
    final dateStr = created != null
        ? DateFormat('MMM d, yyyy · HH:mm').format(created)
        : (createdRaw ?? '—');

    final pct = (row['teacherPercentApplied'] as num?)?.toDouble();
    final pctStr = pct != null ? '${pct.toStringAsFixed(1)}%' : '—';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: widget.cardBg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _expanded
                    ? widget.primary.withValues(alpha: 0.35)
                    : widget.border,
              ),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row['courseTitle']?.toString() ?? 'Course',
                            maxLines: _expanded ? null : 2,
                            overflow: _expanded
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: widget.onCard,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dateStr,
                            style: TextStyle(
                              fontSize: 12,
                              color: widget.onCard.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          widget.money(row['teacherAmountEtb'] as num?),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: widget.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 22,
                          color: widget.onCard.withValues(alpha: 0.45),
                        ),
                      ],
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      Text(
                        row['studentName']?.toString() ?? 'Learner',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: widget.onCard.withValues(alpha: 0.9),
                        ),
                      ),
                      if ((row['studentEmail']?.toString().trim().isNotEmpty ??
                          false))
                        Text(
                          row['studentEmail']!.toString(),
                          style: TextStyle(
                            fontSize: 12,
                            color: widget.onCard.withValues(alpha: 0.62),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          _DetailPill(
                            label: 'Course fee',
                            value: widget.money(row['grossAmountEtb'] as num?),
                            onCard: widget.onCard,
                          ),
                          _DetailPill(
                            label: 'Your share',
                            value: widget.money(
                              row['teacherAmountEtb'] as num?,
                            ),
                            onCard: widget.onCard,
                          ),
                          _DetailPill(
                            label: 'Platform',
                            value: widget.money(row['adminAmountEtb'] as num?),
                            onCard: widget.onCard,
                          ),
                          _DetailPill(
                            label: 'Your %',
                            value: pctStr,
                            onCard: widget.onCard,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enrollment ${row['enrollmentId']?.toString() ?? '—'} · '
                        'Course id ${row['lmsCourseId']?.toString() ?? '—'}',
                        style: TextStyle(
                          fontSize: 11,
                          color: widget.onCard.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                  crossFadeState: _expanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 220),
                  sizeCurve: Curves.easeInOut,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({
    required this.label,
    required this.value,
    required this.onCard,
  });

  final String label;
  final String value;
  final Color onCard;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: onCard.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: onCard.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}
