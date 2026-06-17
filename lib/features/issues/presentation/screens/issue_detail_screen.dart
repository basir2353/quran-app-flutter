import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import '../providers/issue_providers.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';

class IssueDetailScreen extends ConsumerWidget {
  const IssueDetailScreen({super.key, required this.issueId});
  final String issueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issueAsync = ref.watch(issueDetailProvider(issueId));
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Issue Details'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(issueDetailProvider(issueId)),
          ),
        ],
      ),
      body: ResponsiveMaxWidth(
        child: issueAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 56, color: cs.error),
              const SizedBox(height: 12),
              Text('Failed to load issue', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => ref.invalidate(issueDetailProvider(issueId)),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (issue) => _IssueDetailBody(issue: issue),
        ),
      ),
    );
  }
}

class _IssueDetailBody extends StatelessWidget {
  const _IssueDetailBody({required this.issue});
  final Map<String, dynamic> issue;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = issue['status'] as String? ?? 'open';
    final category =
        (issue['category'] as Map<String, dynamic>?)?['name'] as String? ?? '—';
    final images = (issue['images'] as List<dynamic>?)?.cast<String>() ?? [];
    final adminRemarks = issue['adminRemarks'] as String?;
    final location = issue['location'] as String?;
    final createdAt = issue['createdAt'] as String?;
    final statusCfg = _statusConfig(status, cs);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + status
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  issue['title'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusCfg.backgroundColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusCfg.label,
                  style: TextStyle(
                    color: statusCfg.textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Meta info card
          _InfoCard(
            children: [
              _InfoRow(
                icon: Icons.label_outline,
                label: 'Category',
                value: category,
              ),
              if (location != null && location.isNotEmpty)
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Location',
                  value: location,
                ),
              if (createdAt != null)
                _InfoRow(
                  icon: Icons.schedule_outlined,
                  label: 'Reported on',
                  value: _formatDate(createdAt),
                ),
              _InfoRow(
                icon: Icons.update_outlined,
                label: 'Status',
                value: statusCfg.label,
                valueColor: statusCfg.textColor,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Description
          if (issue['description'] != null &&
              (issue['description'] as String).isNotEmpty) ...[
            _SectionHeader(title: 'Description'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.goldFaint.withOpacity(0.5)),
              ),
              child: Text(
                issue['description'] as String,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Images
          if (images.isNotEmpty) ...[
            _SectionHeader(
              title: 'Photos',
              subtitle: '${images.length} attached',
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final raw = images[index];
                  final url = resolveImageUrl(raw) ?? raw;
                  return GestureDetector(
                    onTap: () => _showImageDialog(context, url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        url,
                        width: 120,
                        height: 120,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120,
                          height: 120,
                          color: AppColors.bgSubtle,
                          child: Icon(
                            Icons.broken_image,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Admin Remarks
          if (adminRemarks != null && adminRemarks.isNotEmpty) ...[
            _SectionHeader(title: 'Admin Remarks'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bgSubtle.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.primary.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 18,
                    color: cs.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      adminRemarks,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Status explanation
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(_statusIcon(status), size: 20, color: statusCfg.textColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _statusDescription(status),
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _showImageDialog(BuildContext context, String url) {
    final resolved = resolveImageUrl(url) ?? url;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.pop(ctx),
          child: InteractiveViewer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                resolved,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(
                    Icons.broken_image,
                    size: 64,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      return DateFormat('d MMMM yyyy, HH:mm').format(DateTime.parse(iso));
    } catch (_) {
      return iso;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'open':
        return Icons.warning_amber_outlined;
      case 'in_progress':
        return Icons.schedule_outlined;
      case 'resolved':
        return Icons.check_circle_outline;
      case 'rejected':
        return Icons.cancel_outlined;
      default:
        return Icons.info_outline;
    }
  }

  String _statusDescription(String status) {
    switch (status) {
      case 'open':
        return 'Your issue has been received and is awaiting review.';
      case 'in_progress':
        return 'Our team is actively working on resolving this issue.';
      case 'resolved':
        return 'This issue has been resolved. Thank you for reporting it!';
      case 'rejected':
        return 'This issue was marked as invalid or could not be acted upon.';
      default:
        return 'Issue status: $status';
    }
  }
}

class _StatusConfig {
  const _StatusConfig({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });
  final String label;
  final Color backgroundColor;
  final Color textColor;
}

_StatusConfig _statusConfig(String status, ColorScheme cs) {
  switch (status) {
    case 'open':
      return _StatusConfig(
        label: 'Open',
        backgroundColor: AppColors.softGoldFaint,
        textColor: AppColors.warning,
      );
    case 'in_progress':
      return _StatusConfig(
        label: 'In Progress',
        backgroundColor: AppColors.bgSubtle,
        textColor: AppColors.goldDeep,
      );
    case 'resolved':
      return _StatusConfig(
        label: 'Resolved',
        backgroundColor: AppColors.bgSubtle,
        textColor: AppColors.goldDeep,
      );
    case 'rejected':
      return _StatusConfig(
        label: 'Rejected',
        backgroundColor: Colors.red.shade100,
        textColor: Colors.red.shade800,
      );
    default:
      return _StatusConfig(
        label: status,
        backgroundColor: AppColors.bgSubtle,
        textColor: cs.onSurfaceVariant,
      );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        if (subtitle != null) ...[
          const SizedBox(width: 6),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.goldFaint.withOpacity(0.5)),
      ),
      child: Column(
        children:
            children
                .expand((w) => [w, const Divider(height: 16, thickness: 0.5)])
                .toList()
              ..removeLast(),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: cs.onSurfaceVariant),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: valueColor ?? cs.onSurface,
          ),
        ),
      ],
    );
  }
}
