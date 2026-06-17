import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/donation/presentation/providers/donation_providers.dart';
import 'package:quran_app/presentation/widgets/premium_flow_ui.dart';

class MyDonationsScreen extends ConsumerWidget {
  const MyDonationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donationsAsync = ref.watch(myDonationsProvider);
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        title: const Text('My donations'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
      ),
      body: donationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorView(
          message: e.toString().replaceAll('Exception:', '').trim(),
          onRetry: () => ref.invalidate(myDonationsProvider),
        ),
        data: (rows) {
          if (rows.isEmpty) return const _EmptyView();
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(myDonationsProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              itemCount: rows.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: PremiumFlowHeader(
                      title: 'Giving history',
                      subtitle: 'Track completed and pending donations.',
                      icon: Icons.receipt_long_outlined,
                    ),
                  );
                }
                return _DonationTile(row: rows[i - 1]);
              },
            ),
          );
        },
      ),
    );
  }
}

class _DonationTile extends StatelessWidget {
  const _DonationTile({required this.row});

  final Map<String, dynamic> row;

  String _formatDate(dynamic raw) {
    final text = raw?.toString() ?? '';
    if (text.isEmpty) return '—';
    final dt = DateTime.tryParse(text)?.toLocal();
    if (dt == null) return text;
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'completed':
        return const Color(0xFF27AE60);
      case 'failed':
      case 'cancelled':
      case 'refunded':
        return const Color(0xFFD32F2F);
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = row['amount'];
    final amountNum = n is num
        ? n.toDouble()
        : double.tryParse(n?.toString() ?? '0') ?? 0;
    final currency = row['currency']?.toString() ?? kAppDefaultCurrency;
    final org = row['institution']?.toString().trim();
    final campaign = row['campaign']?.toString().trim();
    final status = (row['status']?.toString() ?? 'pending').toLowerCase();
    final refId = row['donationId']?.toString().trim() ?? '';

    final target = (campaign != null && campaign.isNotEmpty)
        ? campaign
        : ((org != null && org.isNotEmpty) ? org : 'Donation');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: premiumCardDecoration(
        color: context.surfaceColor,
        radius: 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatAppMoney(amountNum, currency),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _statusColor(status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status[0].toUpperCase() + status.substring(1),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _statusColor(status),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            target,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _formatDate(row['date']),
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
          if (refId.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Ref: $refId',
              style: TextStyle(
                fontSize: 11,
                color: context.textSecondary.withValues(alpha: 0.9),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.volunteer_activism_outlined,
              size: 52,
              color: AppColors.primary.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 10),
            Text(
              'No donations found yet.',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your completed and pending donations will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 52,
              color: Colors.red.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            Text(
              message.isEmpty ? 'Unable to load donations.' : message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.textSecondary),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
