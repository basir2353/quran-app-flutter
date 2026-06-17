import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../providers/issue_providers.dart';
import 'package:quran_app/core/theme/app_colors.dart';

class MyIssuesScreen extends ConsumerWidget {
  const MyIssuesScreen({super.key, this.embedInParent = false});

  /// When true, only the list/content is shown (for embedding in [RecipientPortalScreen]).
  final bool embedInParent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issuesAsync = ref.watch(myIssuesProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final content = issuesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.report_problem_outlined, size: 56, color: cs.error),
            const SizedBox(height: 12),
            Text('Failed to load issues', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => ref.invalidate(myIssuesProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (issues) {
        if (issues.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.assignment_outlined,
                    size: 64,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No issues reported yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Report an issue to help improve your community.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => context.push('/issues/report'),
                    icon: const Icon(Icons.add),
                    label: const Text('Report an Issue'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(myIssuesProvider),
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: issues.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final issue = issues[index];
              return _IssueListTile(issue: issue);
            },
          ),
        );
      },
    );

    if (embedInParent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.push('/issues/report'),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Report'),
              ),
            ),
          ),
          Expanded(child: content),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('My Issues'),
        centerTitle: true,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/issues/report'),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Report'),
          ),
        ],
      ),
      body: content,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/issues/report'),
        icon: const Icon(Icons.add),
        label: const Text('Report Issue'),
      ),
    );
  }
}

class _IssueListTile extends StatelessWidget {
  const _IssueListTile({required this.issue});
  final Map<String, dynamic> issue;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = issue['status'] as String? ?? 'open';
    final category =
        (issue['category'] as Map<String, dynamic>?)?['name'] as String? ?? '—';
    final createdAt = issue['createdAt'] as String?;

    final statusConfig = _statusConfig(status, cs);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/issues/${issue['id']}'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.goldFaint.withOpacity(0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    issue['title'] as String? ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusConfig.backgroundColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusConfig.label,
                    style: TextStyle(
                      color: statusConfig.textColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.label_outline, size: 14, color: cs.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(
                  category,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const Spacer(),
                if (createdAt != null) ...[
                  Icon(
                    Icons.schedule_outlined,
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(createdAt),
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      return DateFormat('d MMM yyyy').format(DateTime.parse(iso));
    } catch (_) {
      return iso;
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
