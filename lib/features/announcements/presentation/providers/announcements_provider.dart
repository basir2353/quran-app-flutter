/// Riverpod providers for the Announcements feature.
/// Follows the same FutureProvider patterns used in the Events feature.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/announcements_service.dart';

// ─── Singleton service provider ───────────────────────────────────────────────
final announcementsServiceProvider = Provider<AnnouncementsService>(
  (ref) => AnnouncementsService(),
);

// ─── Announcements list ────────────────────────────────────────────────────────
// Fetches published, non-expired announcements (pinned first).
final announcementsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(announcementsServiceProvider).getAnnouncements();
    });

// ─── Filtered announcements (with search / category) ─────────────────────────
final announcementsFilterProvider =
    StateProvider.autoDispose<_AnnouncementFilter>(
      (ref) => const _AnnouncementFilter(),
    );

/// Resets search/category filters (e.g. when opening the list) so stale queries are not sent to the API.
void resetAnnouncementListFilters(WidgetRef ref) {
  ref.read(announcementsFilterProvider.notifier).state =
      const _AnnouncementFilter();
}

final filteredAnnouncementsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      final filter = ref.watch(announcementsFilterProvider);
      return ref
          .watch(announcementsServiceProvider)
          .getAnnouncements(search: filter.search, category: filter.category);
    });

// ─── Single announcement detail ────────────────────────────────────────────────
final announcementDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, announcementId) {
      return ref
          .watch(announcementsServiceProvider)
          .getAnnouncementDetail(announcementId);
    });

// ─── Filter state ─────────────────────────────────────────────────────────────
class _AnnouncementFilter {
  const _AnnouncementFilter({this.search, this.category});
  final String? search;
  final String? category;

  /// [clearSearch] / [clearCategory] must be true when intentionally clearing filters.
  /// Passing `null` alone cannot clear because of `null ?? previous` ambiguity.
  _AnnouncementFilter copyWith({
    String? search,
    String? category,
    bool clearSearch = false,
    bool clearCategory = false,
  }) {
    return _AnnouncementFilter(
      search: clearSearch ? null : (search ?? this.search),
      category: clearCategory ? null : (category ?? this.category),
    );
  }
}
