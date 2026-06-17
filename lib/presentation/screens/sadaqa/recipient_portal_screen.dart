import 'package:flutter/material.dart';
import 'package:quran_app/core/app_currency.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/network/auth_api_config.dart';
import 'package:quran_app/core/services/device_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../features/chat/data/chat_service.dart';
import '../../../features/chat/presentation/providers/chat_providers.dart';
import '../../../features/chat/presentation/screens/recipient_support_screen.dart';
import '../../../features/issues/presentation/providers/issue_providers.dart';
import '../../../features/sadaqa_recipient/presentation/providers/sadaqa_recipient_portal_provider.dart';

/// Horizontal padding for all recipient dashboard content (aligned sections).
const double _kRecipientPagePadding = 20;

BoxDecoration _recipientCardDecoration({
  required BuildContext context,
  required Color surface,
  Color? borderColor,
  double radius = 16,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final border =
      borderColor ??
      Theme.of(
        context,
      ).colorScheme.outline.withValues(alpha: isDark ? 0.2 : 0.12);
  return BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
        blurRadius: 16,
        offset: const Offset(0, 4),
        spreadRadius: -2,
      ),
    ],
  );
}

String _recipientPortalAssetUrl(String url) {
  final u = url.trim();
  if (u.startsWith('http')) return u;
  final base = AuthApiConfig.baseUrl.replaceAll(RegExp(r'/$'), '');
  return u.startsWith('/') ? '$base$u' : '$base/$u';
}

String _formatRecipientAppliedDate(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  try {
    return DateFormat('d MMM yyyy').format(DateTime.parse(iso).toLocal());
  } catch (_) {
    return iso;
  }
}

Widget _recipientProfileFallbackBody(
  BuildContext context,
  Map<String, dynamic> user,
  Color heading,
  Color muted,
) {
  return Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(
          user['name']?.toString() ?? '—',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: heading,
          ),
        ),
        const SizedBox(height: 8),
        Text('Pull to refresh when online.', style: TextStyle(color: muted)),
      ],
    ),
  );
}

String _currencyGlyph(String currency) {
  final c = currency.trim().toUpperCase();
  if (c == 'ETB') return 'Br';
  if (c == 'GBP') return '£';
  if (c == 'USD') return r'$';
  if (c == 'EUR') return '€';
  if (c.isEmpty) return '•';
  return c.substring(0, 1);
}

List<Map<String, dynamic>> _safePeerList(dynamic raw) {
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) {
      out.add(Map<String, dynamic>.from(e));
    }
  }
  return out;
}

void _showRecipientGroupBottomSheet({
  required BuildContext context,
  required String programmeName,
  required String programmeDescription,
  required List<Map<String, dynamic>> peers,
  required Color heading,
  required Color muted,
  required Color accent,
  required Color surface,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final bottom = MediaQuery.paddingOf(ctx).bottom;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: EdgeInsets.fromLTRB(
              _kRecipientPagePadding,
              12,
              _kRecipientPagePadding,
              bottom + 24,
            ),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Your group',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: muted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                programmeName,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: heading,
                  letterSpacing: -0.5,
                ),
              ),
              if (programmeDescription.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  programmeDescription,
                  style: TextStyle(fontSize: 14, color: muted, height: 1.45),
                ),
              ],
              const SizedBox(height: 22),
              Text(
                'Others in this group',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: muted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                peers.isEmpty
                    ? 'There are no other active beneficiaries in this programme right now. Your organisation may add more over time.'
                    : 'Names only — for your awareness of who shares this programme with you.',
                style: TextStyle(
                  fontSize: 13,
                  color: muted.withValues(alpha: 0.9),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              if (peers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    '—',
                    style: TextStyle(color: heading, fontSize: 16),
                  ),
                )
              else
                ...peers.map((p) {
                  final n = p['name']?.toString().trim() ?? '—';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: _recipientCardDecoration(
                        context: context,
                        surface: surface,
                        radius: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              n.isNotEmpty ? n[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              n,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: heading,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      );
    },
  );
}

/// Full Sadaqa beneficiary dashboard: overview, donations, profile & documents, support.
class RecipientPortalScreen extends ConsumerStatefulWidget {
  const RecipientPortalScreen({super.key});

  @override
  ConsumerState<RecipientPortalScreen> createState() =>
      _RecipientPortalScreenState();
}

class _RecipientPortalScreenState extends ConsumerState<RecipientPortalScreen> {
  int _tab = 0;

  static const _titles = ['Home', 'Donations', 'Support', 'My profile'];

  /// Manual subscriptions avoid ref.listen(build) teardown issues (debug _dependents assert).
  ProviderSubscription<AsyncValue<ChatRoom?>>? _chatAdminNotifySub;
  ProviderSubscription<AsyncValue<int>>? _chatDonorNotifySub;
  String _chatNotifyBoundId = '';
  int _chatNotifyGeneration = 0;

  Future<void> _logout() async {
    await ref.read(authServiceProvider).logout();
    if (mounted) context.go('/login');
  }

  void _refreshDashboard() {
    ref.invalidate(sadaqaRecipientPortalSummaryProvider);
    ref.invalidate(myIssuesProvider);
    ref.invalidate(authUserProvider);
  }

  /// Binds notification listeners once [recipientId] is known. Swaps subscriptions
  /// after frame to avoid closing Riverpod listeners during inherited-widget build.
  void _scheduleChatNotificationListeners(String recipientId) {
    final unchanged = recipientId == _chatNotifyBoundId;
    if (unchanged) {
      if (recipientId.isEmpty) return;
      if (_chatAdminNotifySub != null && _chatDonorNotifySub != null) return;
    }

    final gen = ++_chatNotifyGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || gen != _chatNotifyGeneration) return;

      _chatAdminNotifySub?.close();
      _chatDonorNotifySub?.close();
      _chatAdminNotifySub = null;
      _chatDonorNotifySub = null;
      _chatNotifyBoundId = recipientId;

      if (recipientId.isEmpty) return;

      _chatAdminNotifySub = ref.listenManual<AsyncValue<ChatRoom?>>(
        chatAdminRoomProvider(recipientId),
        (prev, next) {
          if (!mounted) return;
          final prevUnread = prev?.valueOrNull?.unreadByRecipient ?? 0;
          final nextUnread = next.valueOrNull?.unreadByRecipient ?? 0;
          if (nextUnread > prevUnread) {
            final room = next.valueOrNull;
            GetIt.instance<DeviceNotificationService>().showNow(
              title: 'New message from Admin',
              body: room?.lastMessage.isNotEmpty == true
                  ? room!.lastMessage
                  : 'You have a new message',
            );
          }
        },
      );

      _chatDonorNotifySub = ref.listenManual<AsyncValue<int>>(
        chatDonorUnreadProvider(recipientId),
        (prev, next) {
          if (!mounted) return;
          final prevCount = prev?.valueOrNull ?? 0;
          final nextCount = next.valueOrNull ?? 0;
          if (nextCount > prevCount) {
            final delta = nextCount - prevCount;
            GetIt.instance<DeviceNotificationService>().showNow(
              title: 'New message from your Donor',
              body: 'You have $delta new message${delta == 1 ? '' : 's'}',
            );
          }
        },
      );
    });
  }

  @override
  void dispose() {
    _chatNotifyGeneration++;
    _chatAdminNotifySub?.close();
    _chatDonorNotifySub?.close();
    super.dispose();
  }

  /// [authUserProvider] returns `null` on any [getMe] failure (not only "no token").
  /// Showing [SizedBox.shrink] looked like a blank dashboard; guide the user to retry instead.
  Widget _bodyWhenUserMissing({required Color heading, required Color accent}) {
    final tokenAsync = ref.watch(authTokenProvider);
    return tokenAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
      ),
      error: (_, __) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not verify your session.',
                style: TextStyle(color: heading),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(authTokenProvider),
                style: FilledButton.styleFrom(backgroundColor: accent),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (token) {
        if (token == null || token.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go('/login');
          });
          return Center(
            child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Could not load your profile. Pull to refresh after signing in again, or tap Retry.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: heading),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    ref.invalidate(authUserProvider);
                    ref.invalidate(authTokenProvider);
                  },
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(authUserProvider);
    final bg = context.backgroundColor;
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final surface = context.surfaceColor;

    // ── Global chat unread: listenManual + post-frame (see [_scheduleChatNotificationListeners])
    final recipientId = userAsync.valueOrNull?['id']?.toString() ?? '';
    _scheduleChatNotificationListeners(recipientId);

    // Total unread for the Support badge
    final adminUnread =
        ref
            .watch(chatAdminRoomProvider(recipientId))
            .valueOrNull
            ?.unreadByRecipient ??
        0;
    final donorUnread =
        ref.watch(chatDonorUnreadProvider(recipientId)).valueOrNull ?? 0;
    final totalChatUnread = adminUnread + donorUnread;

    return ColoredBox(
      color: bg,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: bg,
          foregroundColor: heading,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            _titles[_tab],
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: heading,
              fontSize: 17,
              letterSpacing: -0.2,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 1,
              color: heading.withValues(alpha: 0.08),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: () {
                _refreshDashboard();
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Sign out',
              onPressed: _logout,
            ),
          ],
        ),
        body: userAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
          ),
          error: (_, __) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Could not load your profile.',
                    style: TextStyle(color: heading),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref.invalidate(authUserProvider),
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (user) {
            if (user == null) {
              return _bodyWhenUserMissing(heading: heading, accent: accent);
            }
            // Expanded gives a bounded height so ListView / RefreshIndicator / embedded tabs paint.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _RecipientPortalTabView(
                    tab: _tab,
                    user: user,
                    onViewAllDonations: () => setState(() => _tab = 1),
                    onOpenSupport: () => setState(() => _tab = 2),
                    onOpenProfile: () => setState(() => _tab = 3),
                    accent: accent,
                    heading: heading,
                    muted: muted,
                    surface: surface,
                  ),
                ),
              ],
            );
          },
        ),
        bottomNavigationBar: NavigationBar(
          height: 68,
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          indicatorColor: accent.withValues(alpha: 0.18),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined, color: muted),
              selectedIcon: Icon(Icons.dashboard_rounded, color: accent),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined, color: muted),
              selectedIcon: Icon(Icons.volunteer_activism, color: accent),
              label: 'Donations',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: totalChatUnread > 0,
                label: totalChatUnread > 9
                    ? const Text('9+', style: TextStyle(fontSize: 9))
                    : Text(
                        '$totalChatUnread',
                        style: const TextStyle(fontSize: 9),
                      ),
                child: Icon(Icons.support_agent_outlined, color: muted),
              ),
              selectedIcon: Badge(
                isLabelVisible: totalChatUnread > 0,
                label: totalChatUnread > 9
                    ? const Text('9+', style: TextStyle(fontSize: 9))
                    : Text(
                        '$totalChatUnread',
                        style: const TextStyle(fontSize: 9),
                      ),
                child: Icon(Icons.support_agent, color: accent),
              ),
              label: 'Support',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded, color: muted),
              selectedIcon: Icon(Icons.person_rounded, color: accent),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

/// Single visible tab with a bounded height (parent must use [Expanded]).
class _RecipientPortalTabView extends StatelessWidget {
  const _RecipientPortalTabView({
    required this.tab,
    required this.user,
    required this.onViewAllDonations,
    required this.onOpenSupport,
    required this.onOpenProfile,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
  });

  final int tab;
  final Map<String, dynamic> user;
  final VoidCallback onViewAllDonations;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenProfile;
  final Color accent;
  final Color heading;
  final Color muted;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    switch (tab) {
      case 0:
        return _DashboardHomeTab(
          user: user,
          onViewAllDonations: onViewAllDonations,
          onOpenSupport: onOpenSupport,
          onOpenProfile: onOpenProfile,
          accent: accent,
          heading: heading,
          muted: muted,
          surface: surface,
        );
      case 1:
        return _DonationsTab(
          heading: heading,
          muted: muted,
          accent: accent,
          surface: surface,
        );
      case 2:
        return RecipientSupportScreen(user: user);
      case 3:
        return _RecipientProfileTab(
          user: user,
          heading: heading,
          muted: muted,
          accent: accent,
          surface: surface,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

// ─── Shared UI ────────────────────────────────────────────────────

class _RecipientSectionHeader extends StatelessWidget {
  const _RecipientSectionHeader({
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final muted = context.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: muted.withValues(alpha: 0.95),
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: muted.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

// ─── Home ─────────────────────────────────────────────────────────

class _DashboardHomeTab extends ConsumerWidget {
  const _DashboardHomeTab({
    required this.user,
    required this.onViewAllDonations,
    required this.onOpenSupport,
    required this.onOpenProfile,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
  });

  final Map<String, dynamic> user;
  final VoidCallback onViewAllDonations;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenProfile;
  final Color accent;
  final Color heading;
  final Color muted;
  final Color surface;

  static double _monthTotal(List<Map<String, dynamic>> txs, String currency) {
    final now = DateTime.now();
    var s = 0.0;
    for (final t in txs) {
      final cur = t['currency']?.toString() ?? currency;
      if (cur != currency) continue;
      final when = t['dateTime']?.toString();
      if (when == null) continue;
      final dt = DateTime.tryParse(when);
      if (dt == null) continue;
      final local = dt.toLocal();
      if (local.year == now.year && local.month == now.month) {
        s += _readDouble(t['allocatedToRecipient']);
      }
    }
    return s;
  }

  static double _readDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static int _readInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  static List<Map<String, dynamic>> _safeTransactionList(dynamic raw) {
    if (raw is! List) return [];
    final out = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map) {
        out.add(Map<String, dynamic>.from(e));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(sadaqaRecipientPortalSummaryProvider);
    final issuesAsync = ref.watch(myIssuesProvider);

    Future<void> onRefresh() async {
      ref.invalidate(sadaqaRecipientPortalSummaryProvider);
      ref.invalidate(myIssuesProvider);
      await ref.read(sadaqaRecipientPortalSummaryProvider.future);
    }

    // Do not wrap [summaryAsync.when] in [RefreshIndicator]: its child must be the scrollable.
    // A [LayoutBuilder] or mixed widget types here produced an empty body on some devices.
    return summaryAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
      ),
      error: (e, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: _kRecipientPagePadding),
        children: [
          const SizedBox(height: 80),
          Text(
            e.toString().replaceAll('Exception:', '').trim(),
            textAlign: TextAlign.center,
            style: TextStyle(color: heading),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(
              onPressed: () =>
                  ref.invalidate(sadaqaRecipientPortalSummaryProvider),
              child: const Text('Retry'),
            ),
          ),
        ],
      ),
      data: (data) {
        Map<String, dynamic> summary = {};
        final rawSummary = data['summary'];
        if (rawSummary is Map) {
          summary = Map<String, dynamic>.from(rawSummary);
        }
        final total = _readDouble(summary['totalReceived']);
        final count = _readInt(summary['transactionCount']);
        final txs = _safeTransactionList(data['transactions']);
        final currency = txs.isNotEmpty
            ? (txs.first['currency']?.toString() ?? 'ETB')
            : 'ETB';
        final monthTotal = _monthTotal(txs, currency);
        final recent = txs.take(4).toList();
        String? fromApi;
        final rawRec = data['recipient'];
        if (rawRec is Map) {
          fromApi = rawRec['name']?.toString().trim();
        }
        final fromUser = user['name']?.toString().trim();
        final name = (fromUser != null && fromUser.isNotEmpty)
            ? fromUser
            : ((fromApi != null && fromApi.isNotEmpty) ? fromApi : 'there');
        final first = name.split(RegExp(r'\s+')).first;

        var programmeName = '—';
        var programmeDesc = '';
        if (rawRec is Map) {
          final cn = rawRec['categoryName']?.toString().trim();
          programmeName = (cn != null && cn.isNotEmpty) ? cn : '—';
          programmeDesc =
              rawRec['categoryDescription']?.toString().trim() ?? '';
        }
        final categoryPeers = _safePeerList(data['categoryPeers']);

        final openIssuesCount = issuesAsync.maybeWhen(
          data: (list) => list.where((i) {
            final s = (i['status'] as String? ?? '').toLowerCase();
            return s == 'open' || s == 'in_progress';
          }).length,
          orElse: () => 0,
        );

        return RefreshIndicator(
          color: accent,
          onRefresh: onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              _kRecipientPagePadding,
              12,
              _kRecipientPagePadding,
              32,
            ),
            children: [
              Text(
                'As-salamu alaykum, $first',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: heading,
                  letterSpacing: -0.6,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your Sadaqa overview — pull down to refresh.',
                style: TextStyle(
                  fontSize: 14,
                  color: muted,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 22),
              _RecipientSectionHeader(
                title: 'OVERVIEW',
                subtitle: 'Totals from completed donations to you',
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _HomeStatCard(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Total received',
                      value: formatAppMoney(total, currency),
                      sub: '$count allocation${count == 1 ? '' : 's'}',
                      accent: accent,
                      heading: heading,
                      muted: muted,
                      surface: surface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _HomeStatCard(
                      icon: Icons.calendar_month_outlined,
                      label: 'This month',
                      value: formatAppMoney(monthTotal, currency),
                      sub: DateFormat('MMMM yyyy').format(DateTime.now()),
                      accent: accent,
                      heading: heading,
                      muted: muted,
                      surface: surface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _RecipientSectionHeader(
                title: 'YOUR GROUP',
                subtitle: 'Programme your organisation placed you in',
              ),
              const SizedBox(height: 4),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showRecipientGroupBottomSheet(
                    context: context,
                    programmeName: programmeName,
                    programmeDescription: programmeDesc,
                    peers: categoryPeers,
                    heading: heading,
                    muted: muted,
                    accent: accent,
                    surface: surface,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    decoration: _recipientCardDecoration(
                      context: context,
                      surface: surface,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.groups_outlined,
                              color: accent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Programme & group',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: muted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  programmeName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: heading,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  categoryPeers.isEmpty
                                      ? 'Tap to see details — you may be the only one in this group for now'
                                      : 'Tap to see ${categoryPeers.length} other${categoryPeers.length == 1 ? '' : 's'} in this group',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted.withValues(alpha: 0.85),
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: muted.withValues(alpha: 0.8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (openIssuesCount > 0) ...[
                const SizedBox(height: 14),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onOpenSupport,
                    borderRadius: BorderRadius.circular(16),
                    child: Ink(
                      decoration: _recipientCardDecoration(
                        context: context,
                        surface: surface,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.mark_chat_unread_rounded,
                                color: accent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Support',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$openIssuesCount open message${openIssuesCount == 1 ? '' : 's'}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: heading,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: muted.withValues(alpha: 0.8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              _RecipientSectionHeader(
                title: 'QUICK ACTIONS',
                subtitle: 'Jump to a section',
              ),
              const SizedBox(height: 4),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.volunteer_activism_outlined,
                        label: 'Donations',
                        onTap: onViewAllDonations,
                        muted: muted,
                        heading: heading,
                        accent: accent,
                        surface: surface,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.person_outline_rounded,
                        label: 'Profile',
                        onTap: onOpenProfile,
                        muted: muted,
                        heading: heading,
                        accent: accent,
                        surface: surface,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.support_agent_rounded,
                        label: 'Support',
                        onTap: onOpenSupport,
                        muted: muted,
                        heading: heading,
                        accent: accent,
                        surface: surface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _RecipientSectionHeader(
                title: 'RECENT DONATIONS',
                subtitle: 'Latest activity',
                action: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(left: 8, top: 0),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onViewAllDonations,
                  child: Text(
                    'See all',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (recent.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  decoration: _recipientCardDecoration(
                    context: context,
                    surface: surface,
                  ),
                  child: Text(
                    'No donations yet. When supporters give Sadaqa for you, they will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, height: 1.45, fontSize: 14),
                  ),
                )
              else
                ...recent.map((t) {
                  final allocated = _readDouble(t['allocatedToRecipient']);
                  final when = t['dateTime']?.toString();
                  String dateLabel = '—';
                  if (when != null) {
                    try {
                      dateLabel = DateFormat(
                        'd MMM yyyy',
                      ).format(DateTime.parse(when).toLocal());
                    } catch (_) {}
                  }
                  final donor = (t['isAnonymous'] == true)
                      ? 'Anonymous donor'
                      : (t['donorName']?.toString() ?? 'Donor');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: _recipientCardDecoration(
                        context: context,
                        surface: surface,
                        radius: 14,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _currencyGlyph(currency),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatAppMoney(
                                    allocated,
                                    t['currency']?.toString() ?? currency,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                    color: heading,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  donor,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: muted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dateLabel,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted.withValues(alpha: 0.75),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _HomeStatCard extends StatelessWidget {
  const _HomeStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color accent;
  final Color heading;
  final Color muted;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: _recipientCardDecoration(context: context, surface: surface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: muted.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: heading,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: muted.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.muted,
    required this.heading,
    required this.accent,
    required this.surface,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color muted;
  final Color heading;
  final Color accent;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          height: 104,
          decoration: _recipientCardDecoration(
            context: context,
            surface: surface,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: heading,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Donations ─────────────────────────────────────────────────────

class _DonationsTab extends ConsumerWidget {
  const _DonationsTab({
    required this.heading,
    required this.muted,
    required this.accent,
    required this.surface,
  });

  final Color heading;
  final Color muted;
  final Color accent;
  final Color surface;

  static void _showTxDetail(
    BuildContext context,
    Map<String, dynamic> t,
    String defaultCurrency, {
    required Color heading,
    required Color muted,
  }) {
    final currency = t['currency']?.toString() ?? defaultCurrency;
    final allocated = (t['allocatedToRecipient'] as num?)?.toDouble() ?? 0;
    final gross = (t['amount'] as num?)?.toDouble() ?? 0;
    final donor = (t['isAnonymous'] == true)
        ? 'Anonymous'
        : (t['donorName']?.toString().isNotEmpty == true
              ? t['donorName']
              : '—');
    final ref = t['donationId']?.toString() ?? t['id']?.toString() ?? '—';
    final method = t['paymentMethod']?.toString() ?? '—';
    final type = t['type']?.toString() ?? '—';
    final when = t['dateTime']?.toString();
    String dateStr = '—';
    if (when != null) {
      try {
        dateStr = DateFormat(
          'd MMM yyyy, HH:mm',
        ).format(DateTime.parse(when).toLocal());
      } catch (_) {
        dateStr = when;
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 16,
            bottom: MediaQuery.paddingOf(ctx).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Donation detail',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 16),
                _detailRow(
                  'Your share',
                  formatAppMoney(allocated, currency),
                  heading: heading,
                  muted: muted,
                ),
                _detailRow(
                  'Payment total',
                  formatAppMoney(gross, currency),
                  heading: heading,
                  muted: muted,
                ),
                _detailRow('Date', dateStr, heading: heading, muted: muted),
                _detailRow('Reference', ref, heading: heading, muted: muted),
                _detailRow(
                  'Donor',
                  donor.toString(),
                  heading: heading,
                  muted: muted,
                ),
                _detailRow('Type', type, heading: heading, muted: muted),
                _detailRow('Method', method, heading: heading, muted: muted),
                const SizedBox(height: 16),
                Text(
                  'Your share is what was allocated to you from this payment (e.g. split Sadaqa).',
                  style: TextStyle(fontSize: 12, color: muted, height: 1.35),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _detailRow(
    String k,
    String v, {
    required Color heading,
    required Color muted,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 13,
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: heading,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sadaqaRecipientPortalSummaryProvider);

    return async.when(
      loading: () => LayoutBuilder(
        builder: (context, constraints) {
          final maxH = constraints.maxHeight;
          final topPad = maxH.isFinite && maxH > 0 ? maxH * 0.35 : 120.0;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(height: topPad),
              Center(
                child: CircularProgressIndicator(
                  color: accent,
                  strokeWidth: 2.5,
                ),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                e.toString().replaceAll('Exception:', '').trim(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () =>
                    ref.invalidate(sadaqaRecipientPortalSummaryProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (data) {
        final summary = data['summary'] as Map<String, dynamic>? ?? {};
        final total = (summary['totalReceived'] as num?)?.toDouble() ?? 0;
        final count = (summary['transactionCount'] as num?)?.toInt() ?? 0;
        final txs = (data['transactions'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final currency = txs.isNotEmpty
            ? (txs.first['currency']?.toString() ?? 'ETB')
            : 'ETB';

        return RefreshIndicator(
          color: accent,
          onRefresh: () async {
            ref.invalidate(sadaqaRecipientPortalSummaryProvider);
            await ref.read(sadaqaRecipientPortalSummaryProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              _kRecipientPagePadding,
              12,
              _kRecipientPagePadding,
              28,
            ),
            children: [
              _RecipientSectionHeader(
                title: 'SUMMARY',
                subtitle: 'Completed Sadaqa allocated to you',
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _recipientCardDecoration(
                  context: context,
                  surface: surface,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL RECEIVED',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: muted.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatAppMoney(total, currency),
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: heading,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$count completed allocation${count == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _RecipientSectionHeader(
                title: 'ALL DONATIONS',
                subtitle: 'Tap a row for reference and full details',
              ),
              const SizedBox(height: 4),
              if (txs.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  decoration: _recipientCardDecoration(
                    context: context,
                    surface: surface,
                  ),
                  child: Text(
                    'No completed donations yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 14),
                  ),
                )
              else
                ...txs.map((t) {
                  final allocated =
                      (t['allocatedToRecipient'] as num?)?.toDouble() ?? 0;
                  final cur = t['currency']?.toString() ?? currency;
                  final when = t['dateTime']?.toString();
                  String dateLabel = '—';
                  if (when != null) {
                    try {
                      dateLabel = DateFormat(
                        'd MMM yyyy',
                      ).format(DateTime.parse(when).toLocal());
                    } catch (_) {}
                  }
                  final donor = (t['isAnonymous'] == true)
                      ? 'Anonymous donor'
                      : (t['donorName']?.toString() ?? 'Donor');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showTxDetail(
                          context,
                          t,
                          currency,
                          heading: heading,
                          muted: muted,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        child: Ink(
                          decoration: _recipientCardDecoration(
                            context: context,
                            surface: surface,
                            radius: 14,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _currencyGlyph(cur),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatAppMoney(allocated, cur),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 17,
                                          color: heading,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        donor,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: muted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        dateLabel,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted.withValues(alpha: 0.75),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: muted.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

// ─── Profile ───────────────────────────────────────────────────────

class _RecipientProfileTab extends ConsumerStatefulWidget {
  const _RecipientProfileTab({
    required this.user,
    required this.heading,
    required this.muted,
    required this.accent,
    required this.surface,
  });

  final Map<String, dynamic> user;
  final Color heading;
  final Color muted;
  final Color accent;
  final Color surface;

  @override
  ConsumerState<_RecipientProfileTab> createState() =>
      _RecipientProfileTabState();
}

class _RecipientProfileTabState extends ConsumerState<_RecipientProfileTab> {
  bool _editing = false;
  bool _saving = false;
  bool _uploadingAvatar = false;
  TextEditingController? _name;
  TextEditingController? _email;
  TextEditingController? _phone;
  TextEditingController? _location;
  TextEditingController? _contact;
  TextEditingController? _age;
  TextEditingController? _family;

  @override
  void dispose() {
    _disposeCtrls();
    super.dispose();
  }

  void _disposeCtrls() {
    _name?.dispose();
    _email?.dispose();
    _phone?.dispose();
    _location?.dispose();
    _contact?.dispose();
    _age?.dispose();
    _family?.dispose();
    _name = null;
    _email = null;
    _phone = null;
    _location = null;
    _contact = null;
    _age = null;
    _family = null;
  }

  String _txt(Map<String, dynamic> m, String k) {
    final x = m[k];
    if (x == null) return '';
    return x.toString().trim();
  }

  void _startEdit(Map<String, dynamic> r) {
    _disposeCtrls();
    _name = TextEditingController(text: _txt(r, 'name'));
    _email = TextEditingController(text: _txt(r, 'email'));
    _phone = TextEditingController(text: _txt(r, 'phone'));
    _location = TextEditingController(text: _txt(r, 'location'));
    _contact = TextEditingController(text: _txt(r, 'contactInfo'));
    final age = r['age'];
    _age = TextEditingController(text: age == null ? '' : age.toString());
    final fs = r['familySize'];
    _family = TextEditingController(text: fs == null ? '' : fs.toString());
    setState(() => _editing = true);
  }

  void _cancelEdit() {
    _disposeCtrls();
    setState(() => _editing = false);
  }

  Future<void> _save() async {
    if (_name == null || _email == null) return;
    setState(() => _saving = true);
    try {
      final auth = ref.read(authServiceProvider);
      int? parseOpt(String? s) {
        if (s == null) return null;
        final t = s.trim();
        if (t.isEmpty) return null;
        return int.tryParse(t);
      }

      await auth.patchSadaqaRecipientProfile({
        'name': _name!.text.trim(),
        'email': _email!.text.trim(),
        'phone': _phone?.text.trim() ?? '',
        'location': _location?.text.trim() ?? '',
        'contactInfo': _contact?.text.trim() ?? '',
        'age': parseOpt(_age?.text),
        'familySize': parseOpt(_family?.text),
      });
      if (!mounted) return;
      ref.invalidate(sadaqaRecipientPortalSummaryProvider);
      ref.invalidate(authUserProvider);
      _disposeCtrls();
      setState(() {
        _editing = false;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save. ${e.toString()}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
    );
    if (x == null || !mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      final auth = ref.read(authServiceProvider);
      await auth.uploadSadaqaRecipientAvatar(x.path);
      if (!mounted) return;
      ref.invalidate(sadaqaRecipientPortalSummaryProvider);
      ref.invalidate(authUserProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo updated'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed. ${e.toString()}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Widget _fieldRow(
    String label,
    TextEditingController c, {
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: widget.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c,
            keyboardType: keyboard,
            style: TextStyle(fontSize: 15, color: widget.heading),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: widget.heading.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final heading = widget.heading;
    final muted = widget.muted;
    final surface = widget.surface;
    final summaryAsync = ref.watch(sadaqaRecipientPortalSummaryProvider);

    Future<void> onRefresh() async {
      ref.invalidate(sadaqaRecipientPortalSummaryProvider);
      await ref.read(sadaqaRecipientPortalSummaryProvider.future);
    }

    return summaryAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
      ),
      error: (_, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 48),
          Center(
            child: _recipientProfileFallbackBody(
              context,
              widget.user,
              heading,
              muted,
            ),
          ),
        ],
      ),
      data: (data) {
        Map<String, dynamic> r = {};
        final rawRec = data['recipient'];
        if (rawRec is Map) {
          r = Map<String, dynamic>.from(rawRec);
        }
        final name =
            (r['name'] ?? widget.user['name'])?.toString().trim() ?? '—';
        final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

        String? g(Map<String, dynamic> m, String k) {
          final x = m[k];
          if (x == null) return null;
          final s = x.toString().trim();
          return s.isEmpty ? null : s;
        }

        final rawDocs = r['documents'];
        final docs = <Map<String, dynamic>>[];
        if (rawDocs is List) {
          for (final e in rawDocs) {
            if (e is Map) docs.add(Map<String, dynamic>.from(e));
          }
        }

        Widget row(String label, String? value) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 124,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value ?? '—',
                    style: TextStyle(fontSize: 15, color: heading, height: 1.3),
                  ),
                ),
              ],
            ),
          );
        }

        final photoUrl = g(r, 'avatarUrl');
        final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

        return RefreshIndicator(
          color: accent,
          onRefresh: onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              _kRecipientPagePadding,
              12,
              _kRecipientPagePadding,
              28,
            ),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: _editing
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: _saving ? null : _cancelEdit,
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Save'),
                          ),
                        ],
                      )
                    : TextButton.icon(
                        onPressed: () => _startEdit(r),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit profile'),
                      ),
              ),
              const SizedBox(height: 4),
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: accent.withValues(alpha: 0.2),
                      backgroundImage: hasPhoto
                          ? CachedNetworkImageProvider(
                              _recipientPortalAssetUrl(photoUrl),
                            )
                          : null,
                      child: !hasPhoto
                          ? Text(
                              initial,
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: heading,
                              ),
                            )
                          : null,
                    ),
                    if (_editing)
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Material(
                          color: accent,
                          elevation: 2,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _uploadingAvatar ? null : _pickAvatar,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: _uploadingAvatar
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    (g(r, 'status') ?? 'active').toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _RecipientSectionHeader(
                title: 'CONTACT & PROGRAMME',
                subtitle: 'Details on file with your organisation',
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _recipientCardDecoration(
                  context: context,
                  surface: surface,
                ),
                child:
                    _editing &&
                        _name != null &&
                        _email != null &&
                        _phone != null &&
                        _location != null &&
                        _contact != null &&
                        _age != null &&
                        _family != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldRow('Name', _name!),
                          _fieldRow(
                            'Email',
                            _email!,
                            keyboard: TextInputType.emailAddress,
                          ),
                          _fieldRow(
                            'Phone',
                            _phone!,
                            keyboard: TextInputType.phone,
                          ),
                          _fieldRow('Location', _location!),
                          _fieldRow('Extra contact', _contact!),
                          row('Programme', g(r, 'categoryName')),
                          if ((g(r, 'categoryDescription') ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text(
                                g(r, 'categoryDescription')!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          row('Linked cause', g(r, 'linkedCause')),
                          row(
                            'Applied',
                            _formatRecipientAppliedDate(g(r, 'appliedAt')),
                          ),
                          _fieldRow(
                            'Age',
                            _age!,
                            keyboard: TextInputType.number,
                          ),
                          _fieldRow(
                            'Family size',
                            _family!,
                            keyboard: TextInputType.number,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          row('Email', g(r, 'email')),
                          row('Phone', g(r, 'phone')),
                          row('Location', g(r, 'location')),
                          row('Extra contact', g(r, 'contactInfo')),
                          row('Programme', g(r, 'categoryName')),
                          if ((g(r, 'categoryDescription') ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text(
                                g(r, 'categoryDescription')!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          row('Linked cause', g(r, 'linkedCause')),
                          row(
                            'Applied',
                            _formatRecipientAppliedDate(g(r, 'appliedAt')),
                          ),
                          row(
                            'Age',
                            r['age'] != null ? r['age'].toString() : '—',
                          ),
                          row(
                            'Family size',
                            r['familySize'] != null
                                ? r['familySize'].toString()
                                : '—',
                          ),
                        ],
                      ),
              ),
              if ((g(r, 'notes') ?? '').isNotEmpty) ...[
                const SizedBox(height: 22),
                _RecipientSectionHeader(
                  title: 'NOTES',
                  subtitle: 'From your organisation',
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: _recipientCardDecoration(
                    context: context,
                    surface: surface,
                  ),
                  child: Text(
                    g(r, 'notes')!,
                    style: TextStyle(
                      fontSize: 14,
                      color: heading,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
              if (docs.isNotEmpty) ...[
                const SizedBox(height: 22),
                _RecipientSectionHeader(
                  title: 'DOCUMENTS',
                  subtitle: 'Files shared with your profile',
                ),
                const SizedBox(height: 8),
                ...docs.map((d) {
                  final url = d['url']?.toString() ?? '';
                  final docName = d['name']?.toString() ?? 'Document';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: Ink(
                        decoration: _recipientCardDecoration(
                          context: context,
                          surface: surface,
                          radius: 14,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.description_outlined,
                              color: accent,
                              size: 22,
                            ),
                          ),
                          title: Text(
                            docName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: heading,
                            ),
                          ),
                          trailing: Icon(
                            Icons.open_in_new_rounded,
                            size: 20,
                            color: muted,
                          ),
                          onTap: url.isEmpty
                              ? null
                              : () async {
                                  final uri = Uri.tryParse(
                                    _recipientPortalAssetUrl(url),
                                  );
                                  if (uri != null && await canLaunchUrl(uri)) {
                                    await launchUrl(
                                      uri,
                                      mode: LaunchMode.externalApplication,
                                    );
                                  }
                                },
                        ),
                      ),
                    ),
                  );
                }),
              ],
              const SizedBox(height: 20),
              Text(
                _editing
                    ? 'Programme, linked cause, applied date, and notes are managed by your organisation.'
                    : 'Tap Edit profile to update your contact details or photo.',
                style: TextStyle(fontSize: 12, color: muted, height: 1.35),
              ),
            ],
          ),
        );
      },
    );
  }
}
