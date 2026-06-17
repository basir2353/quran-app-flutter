import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/elearning/presentation/components/lms_type_badge.dart';
import 'package:quran_app/features/elearning/presentation/screens/certificate_preview_screen.dart';
import 'package:quran_app/features/elearning/presentation/widgets/elearning_bottom_nav.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import '../providers/lms_providers.dart';

/// Width / height for each grid cell so tiles keep a consistent vertical size.
double _elearningGridChildAspectRatio(
  BuildContext context, {
  required int crossAxisCount,
  required double targetRowHeight,
  double gap = 12,
}) {
  final hp = context.responsive.horizontalPadding;
  final sw = MediaQuery.sizeOf(context).width;
  final cellW =
      (sw - hp * 2 - gap * (crossAxisCount - 1)) / crossAxisCount;
  return (cellW / targetRowHeight).clamp(0.45, 2.8);
}

String _elearningTitleCase(String raw) {
  final parts =
      raw.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (parts.isEmpty) return raw.trim();
  return parts
      .map(
        (w) =>
            '${w[0].toUpperCase()}${w.length > 1 ? w.substring(1).toLowerCase() : ''}',
      )
      .join(' ');
}

List<BoxShadow> _elearningCardShadows(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return [
    BoxShadow(
      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}

class ELearningScreen extends ConsumerStatefulWidget {
  const ELearningScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<ELearningScreen> createState() => _ELearningScreenState();
}

class _ELearningScreenState extends ConsumerState<ELearningScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabController.addListener(_onTabChanged);
    if (widget.initialTabIndex == 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.invalidate(myEnrollmentsProvider);
      });
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    setState(() {});
    if (_tabController.index == 2) {
      ref.invalidate(myEnrollmentsProvider);
    }
    if (_tabController.index == 3) {
      ref.invalidate(myCertificatesProvider);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        surfaceTintColor: AppColors.goldPrimary.withValues(alpha: 0.12),
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        scrolledUnderElevation: 1,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
          style: IconButton.styleFrom(
            foregroundColor: context.textPrimary,
            backgroundColor: context.isDark
                ? Colors.white.withValues(alpha: 0.06)
                : AppColors.bgSubtle.withValues(alpha: 0.85),
          ),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        title: Text(
          'E Learning',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.35,
            color: context.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _DashboardTab(onSelectTab: (i) => _tabController.animateTo(i)),
          _CatalogTab(
            searchQuery: _searchQuery,
            searchController: _searchController,
            onSearchChanged: (v) => setState(() => _searchQuery = v),
          ),
          const _MyCoursesTab(),
          const _CertificatesTab(),
        ],
      ),
      bottomNavigationBar: ELearningBottomNav(
        currentIndex: _tabController.index,
        onTap: (index) => _tabController.animateTo(index),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DASHBOARD TAB
// ═══════════════════════════════════════════════════════════════════════════════

class _DashboardSectionHeader extends StatelessWidget {
  const _DashboardSectionHeader({
    required this.kicker,
    required this.title,
    required this.subtitle,
  });

  final String kicker;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          kicker.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppColors.goldPrimary.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.15,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _DashboardTab extends ConsumerWidget {
  const _DashboardTab({required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authUserProvider);
    final enrollmentsAsync = ref.watch(myEnrollmentsProvider);
    final certsAsync = ref.watch(myCertificatesProvider);

    final enrolledCount = enrollmentsAsync.maybeWhen(
      data: (list) => list.length,
      orElse: () => null,
    );
    final certCount = certsAsync.maybeWhen(
      data: (list) => list.length,
      orElse: () => null,
    );

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(authUserProvider);
        ref.invalidate(myEnrollmentsProvider);
        ref.invalidate(myCertificatesProvider);
      },
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          context.responsive.horizontalPadding,
          8,
          context.responsive.horizontalPadding,
          28,
        ),
        children: [
          const SizedBox(height: 8),
          const _DashboardSectionHeader(
            kicker: 'Overview',
            title: 'Your profile',
            subtitle: 'Account details from your profile.',
          ),
          const SizedBox(height: 20),
          userAsync.when(
            loading: () => const _DashboardProfileLoadingCard(),
            error: (_, __) => _DashboardProfileErrorCard(
              onRetry: () => ref.invalidate(authUserProvider),
            ),
            data: (user) {
              if (user == null) {
                return _DashboardSignedOutCard(
                  textSecondary: context.textSecondary,
                );
              }
              return _DashboardUserDetailsCard(user: user);
            },
          ),
          const SizedBox(height: 32),
          const _DashboardSectionHeader(
            kicker: 'Progress',
            title: 'Your learning',
            subtitle:
                'Quick access to courses, enrollments, and certificates.',
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _DashboardStatCard(
                  icon: Icons.collections_bookmark_rounded,
                  label: 'Enrolled',
                  value: enrolledCount == null ? '…' : '$enrolledCount',
                  onTap: () => onSelectTab(2),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _DashboardStatCard(
                  icon: Icons.workspace_premium_rounded,
                  label: 'Certificates',
                  value: certCount == null ? '…' : '$certCount',
                  onTap: () => onSelectTab(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'Shortcuts',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          _DashboardShortcutTile(
            icon: Icons.menu_book_rounded,
            title: 'Courses',
            subtitle: 'Browse the catalog by category',
            onTap: () => onSelectTab(1),
          ),
          _DashboardShortcutTile(
            icon: Icons.collections_bookmark_outlined,
            title: 'My courses',
            subtitle: 'Continue where you left off',
            onTap: () => onSelectTab(2),
          ),
          _DashboardShortcutTile(
            icon: Icons.workspace_premium_outlined,
            title: 'Certificates',
            subtitle: 'View and download',
            onTap: () => onSelectTab(3),
          ),
        ],
      ),
    );
  }
}

class _DashboardProfileLoadingCard extends StatelessWidget {
  const _DashboardProfileLoadingCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.goldFaint,
        ),
        boxShadow: _elearningCardShadows(context),
      ),
      child: Shimmer.fromColors(
        baseColor: AppColors.primary.withValues(alpha: 0.08),
        highlightColor: AppColors.primary.withValues(alpha: 0.02),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 16,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 12,
                          width: 160,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                height: 12,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 12,
                width: 200,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardProfileErrorCard extends StatelessWidget {
  const _DashboardProfileErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
        boxShadow: _elearningCardShadows(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_off_outlined,
                color: AppColors.error.withValues(alpha: 0.9),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Could not load profile details.',
                  style: TextStyle(
                    color: context.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              foregroundColor: AppColors.goldDeep,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.bgSubtle,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _DashboardSignedOutCard extends StatelessWidget {
  const _DashboardSignedOutCard({required this.textSecondary});

  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.goldFaint,
        ),
        boxShadow: _elearningCardShadows(context),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.person_off_outlined, size: 28, color: textSecondary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              'Sign in to see your name, email, and other account details here.',
              style: TextStyle(
                fontSize: 14,
                color: textSecondary,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows all fields returned by [GET /api/user/me] when available.
class _DashboardUserDetailsCard extends StatelessWidget {
  const _DashboardUserDetailsCard({required this.user});

  final Map<String, dynamic> user;

  static String _txt(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v == null) return '';
    final s = v.toString().trim();
    return s;
  }

  static String _formatRole(String raw) {
    if (raw.isEmpty) return '—';
    if (raw == 'sadaqa_recipient') return 'Sadaqa recipient';
    return raw[0].toUpperCase() + raw.substring(1).replaceAll('_', ' ');
  }

  @override
  Widget build(BuildContext context) {
    final name = _txt(user, 'name');
    final email = _txt(user, 'email');
    final phone = _txt(user, 'phone');
    final username = _txt(user, 'username');
    final role = _formatRole(_txt(user, 'role'));
    final id = _txt(user, 'id');
    final gender = _txt(user, 'gender');
    final dob = _txt(user, 'dateOfBirth');
    final country = _txt(user, 'country');
    final city = _txt(user, 'city');
    final location = [city, country].where((s) => s.isNotEmpty).join(', ');
    final categoryName = _txt(user, 'categoryName');
    final recipientLocation = _txt(user, 'location');
    final isVerified = user['isVerified'] == true;
    final profileCompleted = user['profileCompleted'] == true;
    final isSadaqa = user['isSadaqaRecipient'] == true;
    final coins = user['coinBalance'];
    final coinStr = coins is num ? coins.toString() : _txt(user, 'coinBalance');

    final photoRaw = _txt(user, 'profilePhoto');
    final photoUrl = resolveImageUrl(photoRaw.isEmpty ? null : photoRaw);

    final displayTitle = name.isNotEmpty
        ? name
        : (email.isNotEmpty ? email : 'Member');
    final showEmailSubtitle =
        email.isNotEmpty && displayTitle.toLowerCase() != email.toLowerCase();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.goldFaint,
        ),
        boxShadow: _elearningCardShadows(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 4,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.goldPrimary, AppColors.goldDeep],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.surfaceColor,
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.goldPrimary.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: photoUrl != null
                        ? CachedNetworkImage(
                            imageUrl: photoUrl,
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 72,
                              height: 72,
                              color: AppColors.primary.withValues(
                                alpha: 0.08,
                              ),
                              child: const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                            errorWidget: (_, __, ___) =>
                                _AvatarFallback(name: name, email: email),
                          )
                        : _AvatarFallback(name: name, email: email),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: context.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (showEmailSubtitle) ...[
                        const SizedBox(height: 4),
                        Text(
                          email,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (isVerified)
                            _ChipLabel(
                              icon: Icons.verified_rounded,
                              label: 'Verified',
                              foreground: AppColors.goldDeep,
                              background: AppColors.bgSubtle,
                            ),
                          if (profileCompleted)
                            _ChipLabel(
                              icon: Icons.check_circle_rounded,
                              label: 'Profile complete',
                              foreground: context.textSecondary,
                              background: context.isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : AppColors.bgBase,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.goldPrimary.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'ACCOUNT DETAILS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _ProfileDetailGroup(
                  children: [
                    if (id.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.fingerprint_rounded,
                        label: 'User ID',
                        value: id,
                        monospace: true,
                        copyable: true,
                      ),
                    if (email.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.alternate_email_rounded,
                        label: 'Email',
                        value: email,
                      ),
                    if (phone.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.call_outlined,
                        label: 'Phone',
                        value: phone,
                      ),
                    if (username.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Username',
                        value: username,
                      ),
                    _ProfileDetailRow(
                      icon: Icons.shield_outlined,
                      label: 'Role',
                      value: role,
                      pillForeground: AppColors.goldDeep,
                      pillBackground: AppColors.bgSubtle,
                    ),
                    if (gender.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.wc_rounded,
                        label: 'Gender',
                        value: gender,
                      ),
                    if (dob.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.cake_outlined,
                        label: 'Date of birth',
                        value: dob,
                      ),
                    if (location.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.place_outlined,
                        label: 'Location',
                        value: location,
                      ),
                    if (isSadaqa && categoryName.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.volunteer_activism_outlined,
                        label: 'Programme',
                        value: categoryName,
                      ),
                    if (isSadaqa && recipientLocation.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.location_city_outlined,
                        label: 'Recipient location',
                        value: recipientLocation,
                      ),
                    if (coinStr.isNotEmpty)
                      _ProfileDetailRow(
                        icon: Icons.monetization_on_outlined,
                        label: 'Coin balance',
                        value: coinStr,
                        valueColor: AppColors.goldDeep,
                        valueWeight: FontWeight.w800,
                      ),
                    _ProfileDetailRow(
                      icon: profileCompleted
                          ? Icons.task_alt_rounded
                          : Icons.pending_outlined,
                      label: 'Profile completed',
                      value: profileCompleted ? 'Yes' : 'No',
                      pillForeground: profileCompleted
                          ? AppColors.goldDeep
                          : AppColors.warning,
                      pillBackground: profileCompleted
                          ? AppColors.bgSubtle
                          : const Color(0xFFFFF4E5),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback({required this.name, this.email});

  final String name;
  final String? email;

  static String _initials(String name, String? email) {
    final n = name.trim();
    if (n.isNotEmpty) {
      final parts =
          n.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      if (parts.length >= 2) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }
      if (parts.isNotEmpty && parts[0].length >= 2) {
        return parts[0].substring(0, 2).toUpperCase();
      }
      if (parts.isNotEmpty) return parts[0][0].toUpperCase();
    }
    final e = email?.trim() ?? '';
    final letter = RegExp('[a-zA-Z]');
    final buf = StringBuffer();
    for (final c in e.split('')) {
      if (letter.hasMatch(c) && buf.length < 2) buf.write(c);
    }
    if (buf.isNotEmpty) return buf.toString().toUpperCase();
    if (e.isNotEmpty) return e[0].toUpperCase();
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    final initials = _initials(name, email);
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.bgSubtle,
            AppColors.goldPrimary.withValues(alpha: 0.2),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: initials.length >= 2 ? 24 : 28,
          fontWeight: FontWeight.w800,
          color: AppColors.goldDeep,
          letterSpacing: initials.length == 2 ? 0.5 : 0,
        ),
      ),
    );
  }
}

class _ChipLabel extends StatelessWidget {
  const _ChipLabel({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: foreground.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: foreground,
              letterSpacing: 0.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetailGroup extends StatelessWidget {
  const _ProfileDetailGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final visible = children.where((c) => c is! SizedBox).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : AppColors.bgBase,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppColors.goldFaint,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            visible[i],
            if (i < visible.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: 50,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : AppColors.goldFaint,
              ),
          ],
        ],
      ),
    );
  }
}

class _ProfileDetailRow extends StatelessWidget {
  const _ProfileDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.monospace = false,
    this.copyable = false,
    this.valueColor,
    this.valueWeight,
    this.pillForeground,
    this.pillBackground,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool monospace;
  final bool copyable;
  final Color? valueColor;
  final FontWeight? valueWeight;
  final Color? pillForeground;
  final Color? pillBackground;

  String _truncate(String v) {
    if (v.length <= 18) return v;
    return '${v.substring(0, 6)}…${v.substring(v.length - 6)}';
  }

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    final asPill = pillForeground != null && pillBackground != null;

    Widget valueWidget;
    if (asPill) {
      valueWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: pillBackground,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: pillForeground!.withValues(alpha: 0.15),
          ),
        ),
        child: Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: pillForeground,
            letterSpacing: 0.1,
          ),
        ),
      );
    } else {
      valueWidget = Text(
        monospace ? _truncate(value) : value,
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: valueWeight ?? FontWeight.w700,
          color: valueColor ?? context.textPrimary,
          letterSpacing: monospace ? 0.2 : -0.1,
          fontFamily: monospace ? 'monospace' : null,
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: copyable
            ? () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$label copied'),
                      duration: const Duration(seconds: 1),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: AppColors.goldPrimary.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondary,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: valueWidget,
                ),
              ),
              if (copyable) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: context.textSecondary.withValues(alpha: 0.6),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardStatCard extends StatelessWidget {
  const _DashboardStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                context.surfaceColor,
                isDark
                    ? AppColors.backgroundDark2
                    : AppColors.bgSubtle.withValues(alpha: 0.4),
              ],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.goldFaint,
            ),
            boxShadow: _elearningCardShadows(context),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.goldPrimary, AppColors.goldDeep],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.goldPrimary.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondary,
                    letterSpacing: 0.15,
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

class _DashboardShortcutTile extends StatelessWidget {
  const _DashboardShortcutTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppColors.goldFaint,
              ),
              boxShadow: _elearningCardShadows(context),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.bgSubtle,
                          AppColors.goldPrimary.withValues(alpha: 0.12),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: AppColors.goldPrimary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.25,
                            color: context.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: context.textSecondary.withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CATALOG TAB — categories first; tap a category to see its courses
// ═══════════════════════════════════════════════════════════════════════════════

class _CatalogTab extends ConsumerStatefulWidget {
  const _CatalogTab({
    required this.searchQuery,
    required this.searchController,
    required this.onSearchChanged,
  });

  final String searchQuery;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;

  @override
  ConsumerState<_CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends ConsumerState<_CatalogTab> {
  String? _selectedCategorySlug;
  String? _selectedCategoryName;

  void _openCategory(Map<String, dynamic> cat) {
    final slug = cat['slug']?.toString().trim() ?? '';
    if (slug.isEmpty) return;
    setState(() {
      _selectedCategorySlug = slug;
      _selectedCategoryName = cat['name']?.toString() ?? slug;
    });
    widget.searchController.clear();
    widget.onSearchChanged('');
  }

  void _backToCategories() {
    setState(() {
      _selectedCategorySlug = null;
      _selectedCategoryName = null;
    });
    widget.searchController.clear();
    widget.onSearchChanged('');
  }

  Widget _searchField({required String hint}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hp = context.responsive.horizontalPadding;
    return Padding(
      padding: EdgeInsets.fromLTRB(hp, 12, hp, 8),
      child: TextField(
        controller: widget.searchController,
        onChanged: widget.onSearchChanged,
        style: TextStyle(color: context.textPrimary, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: context.textMuted, fontSize: 15),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 22,
            color: context.textMuted,
          ),
          suffixIcon: widget.searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, size: 20, color: context.textMuted),
                  onPressed: () {
                    widget.searchController.clear();
                    widget.onSearchChanged('');
                  },
                )
              : null,
          filled: true,
          fillColor: isDark
              ? AppColors.surfaceDark.withValues(alpha: 0.92)
              : Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            borderSide: BorderSide(
              color: AppColors.softGold.withValues(alpha: 0.22),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.softGold.withValues(alpha: 0.18),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            borderSide: BorderSide(
              color: AppColors.softGold.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedCategorySlug != null) {
      return _buildCoursesForCategory(
        context,
        _selectedCategorySlug!,
        _selectedCategoryName ?? _selectedCategorySlug!,
      );
    }
    return _buildCategoryGrid(context);
  }

  Widget _buildCategoryGrid(BuildContext context) {
    final async = ref.watch(lmsCategoriesProvider);
    return async.when(
      loading: () => Column(
        children: [
          _searchField(hint: 'Search categories...'),
          const Expanded(child: _ShimmerList(count: 5, height: 100)),
        ],
      ),
      error: (e, _) => Column(
        children: [
          _searchField(hint: 'Search categories...'),
          Expanded(
            child: _ErrorState(
              message: e.toString(),
              icon: Icons.wifi_off_rounded,
              onRetry: () => ref.invalidate(lmsCategoriesProvider),
            ),
          ),
        ],
      ),
      data: (categories) {
        final q = widget.searchQuery.toLowerCase();
        final filtered = categories.where((c) {
          if (q.isEmpty) return true;
          final name = (c['name'] ?? '').toString().toLowerCase();
          final desc = (c['description'] ?? '').toString().toLowerCase();
          return name.contains(q) || desc.contains(q);
        }).toList();

        return Column(
          children: [
            _searchField(hint: 'Search categories...'),
            Expanded(
              child: filtered.isEmpty
                  ? _EmptyState(
                      icon: Icons.category_outlined,
                      title: 'No categories found',
                      subtitle: widget.searchQuery.isNotEmpty
                          ? 'Try a different search'
                          : 'Categories will appear here once they are added in the admin portal.',
                    )
                  : RefreshIndicator(
                      color: AppColors.softGold,
                      onRefresh: () async =>
                          ref.invalidate(lmsCategoriesProvider),
                      child: LayoutBuilder(
                        builder: (context, _) {
                          final n = context.responsive.gridCrossAxisCount;
                          const gap = 12.0;
                          const categoryTileHeight = 208.0;
                          return GridView.builder(
                            padding: EdgeInsets.fromLTRB(
                              context.responsive.horizontalPadding,
                              8,
                              context.responsive.horizontalPadding,
                              24,
                            ),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: n,
                              crossAxisSpacing: gap,
                              mainAxisSpacing: gap,
                              childAspectRatio: _elearningGridChildAspectRatio(
                                context,
                                crossAxisCount: n,
                                targetRowHeight: categoryTileHeight,
                                gap: gap,
                              ),
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) => _CategoryCard(
                              category: filtered[i],
                              onTap: () => _openCategory(filtered[i]),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCoursesForCategory(
    BuildContext context,
    String slug,
    String title,
  ) {
    final coursesAsync = ref.watch(catalogCoursesByCategoryProvider(slug));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: _backToCategories,
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: AppColors.softGold,
                ),
                tooltip: 'Categories',
              ),
              Expanded(
                child: Text(
                  _elearningTitleCase(title),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: context.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        _searchField(hint: 'Search courses...'),
        Expanded(
          child: coursesAsync.when(
            loading: () => const _ShimmerList(count: 5, height: 130),
            error: (e, _) => _ErrorState(
              message: e.toString(),
              icon: Icons.wifi_off_rounded,
              onRetry: () =>
                  ref.invalidate(catalogCoursesByCategoryProvider(slug)),
            ),
            data: (courses) {
              final filtered = courses.where((c) {
                final q = widget.searchQuery.toLowerCase();
                final inst = (c['instructorName'] ?? c['instructor'] ?? '')
                    .toString()
                    .toLowerCase();
                final matchSearch =
                    q.isEmpty ||
                    (c['title'] ?? '').toString().toLowerCase().contains(q) ||
                    (c['description'] ?? '').toString().toLowerCase().contains(
                      q,
                    ) ||
                    inst.contains(q);
                return matchSearch;
              }).toList();

              if (filtered.isEmpty) {
                return _EmptyState(
                  icon: Icons.school_outlined,
                  title: 'No courses found',
                  subtitle: widget.searchQuery.isNotEmpty
                      ? 'Try adjusting your search'
                      : 'No courses in this category yet.',
                );
              }
              return RefreshIndicator(
                color: AppColors.softGold,
                onRefresh: () async =>
                    ref.invalidate(catalogCoursesByCategoryProvider(slug)),
                child: LayoutBuilder(
                  builder: (context, _) {
                    final n = context.responsive.gridCrossAxisCount;
                    const gap = 12.0;
                    const courseTileHeight = 248.0;
                    return GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                        context.responsive.horizontalPadding,
                        8,
                        context.responsive.horizontalPadding,
                        24,
                      ),
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: n,
                        crossAxisSpacing: gap,
                        mainAxisSpacing: gap,
                        childAspectRatio: _elearningGridChildAspectRatio(
                          context,
                          crossAxisCount: n,
                          targetRowHeight: courseTileHeight,
                          gap: gap,
                        ),
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) =>
                          _CourseCard(course: filtered[i]),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onTap});

  final Map<String, dynamic> category;
  final VoidCallback onTap;

  int _courseCount() {
    final raw = category['_count'];
    if (raw is Map && raw['courses'] is num) {
      return (raw['courses'] as num).toInt();
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final rawName = category['name']?.toString().trim() ?? '';
    final name = _elearningTitleCase(rawName.isEmpty ? 'Category' : rawName);
    final description = category['description']?.toString() ?? '';
    final imageUrl = category['imageUrl']?.toString();
    final n = _courseCount();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedUrl = resolveImageUrl(imageUrl);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: Ink(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(AppRadius.medium),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.softGold.withValues(alpha: 0.16),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.42,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.medium - 1),
                  ),
                  child: resolvedUrl != null && resolvedUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: resolvedUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          placeholder: (_, __) =>
                              _categoryPlaceholder(context),
                          errorWidget: (_, __, ___) =>
                              _categoryPlaceholder(context),
                        )
                      : _categoryPlaceholder(context),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          letterSpacing: -0.2,
                          color: context.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          description,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.textSecondary,
                            height: 1.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 14,
                            color: context.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$n course${n == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.softGold,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryPlaceholder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.softGold.withValues(alpha: isDark ? 0.12 : 0.14),
            isDark
                ? AppColors.surfaceDark
                : AppColors.softGoldFaint.withValues(alpha: 0.9),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.folder_special_rounded,
          size: 30,
          color: AppColors.softGold.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// COURSE CARD (Catalog)
// ═══════════════════════════════════════════════════════════════════════════════

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});
  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    final title = course['title']?.toString() ?? 'Untitled';
    final description = course['description']?.toString() ?? '';
    final instructor = course['instructorName']?.toString() ?? '';
    final type = course['courseType']?.toString() ?? 'video';
    final lessonCount =
        ((course['lessonsCount'] ?? course['lessonCount']) as num?)?.toInt() ??
        0;
    final thumbnail = resolveImageUrl(course['thumbnail']?.toString());
    final hasCert = course['hasCertificate'] == true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const thumbH = 96.0;
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.11)
        : AppColors.softGold.withValues(alpha: 0.28);
    final cardGradient = isDark
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF2A3548),
              AppColors.surfaceDark,
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              AppColors.softGoldFaint.withValues(alpha: 0.45),
            ],
          );

    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: InkWell(
        onTap: () => context.push('/e-learning/course/${course['id']}'),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.medium),
            gradient: cardGradient,
            border: Border.all(color: borderCol, width: 1),
            boxShadow: [
              BoxShadow(
                color: AppColors.softGold.withValues(alpha: isDark ? 0.12 : 0.18),
                blurRadius: 18,
                spreadRadius: -2,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.07),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: thumbH,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AppRadius.medium - 1),
                        ),
                        child: thumbnail != null && thumbnail.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: thumbnail,
                                fit: BoxFit.cover,
                                placeholder: (_, __) =>
                                    _thumbnailPlaceholder(type),
                                errorWidget: (_, __, ___) =>
                                    _thumbnailPlaceholder(type),
                              )
                            : _thumbnailPlaceholder(type),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 44,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (hasCert)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.softGold.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.workspace_premium_rounded,
                                size: 13,
                                color: AppColors.softGold,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Certificate',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.softGold,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _elearningTitleCase(title),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.22,
                            letterSpacing: -0.25,
                            color: context.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.textMuted,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : AppColors.white.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : AppColors.softGold.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Row(
                            children: [
                              LmsTypeBadge(type: type),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.menu_book_rounded,
                                size: 14,
                                color: context.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '$lessonCount lesson${lessonCount == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (instructor.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.softGold.withValues(alpha: 0.35),
                                      AppColors.softGold.withValues(alpha: 0.12),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: AppColors.softGold.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 14,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.goldDark,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  instructor,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 11,
                                color: AppColors.softGold.withValues(alpha: 0.8),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumbnailPlaceholder(String type) {
    final icon = switch (type) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_rounded,
      'quiz' => Icons.quiz_outlined,
      _ => Icons.play_circle_outline_rounded,
    };
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.softGold.withValues(alpha: 0.22),
            AppColors.surfaceDark.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 34,
          color: AppColors.softGold.withValues(alpha: 0.65),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// MY COURSES TAB
// ═══════════════════════════════════════════════════════════════════════════════

class _MyCoursesTab extends ConsumerWidget {
  const _MyCoursesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrollmentsAsync = ref.watch(myEnrollmentsProvider);

    return enrollmentsAsync.when(
      loading: () => _ShimmerList(count: 4, height: 100),
      error: (e, _) => _ErrorState(
        message: e.toString(),
        icon: Icons.wifi_off_rounded,
        onRetry: () => ref.invalidate(myEnrollmentsProvider),
      ),
      data: (enrollments) {
        if (enrollments.isEmpty) {
          return const _EmptyState(
            icon: Icons.school_outlined,
            title: 'No enrolled courses yet',
            subtitle: 'Browse the Courses tab to get started!',
          );
        }

        final active = enrollments
            .where((e) => e['status']?.toString() != 'completed')
            .toList();
        final completed = enrollments
            .where((e) => e['status']?.toString() == 'completed')
            .toList();

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => ref.invalidate(myEnrollmentsProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              // Continue Learning Hero
              if (active.isNotEmpty) ...[
                _ContinueLearningHero(enrollment: active.first),
                const SizedBox(height: 20),
              ],
              // Active Courses
              if (active.length > 1) ...[
                _SectionHeader(title: 'In Progress', count: active.length - 1),
                const SizedBox(height: 8),
                ...active
                    .skip(1)
                    .map((e) => _EnrolledCourseCard(enrollment: e)),
                const SizedBox(height: 16),
              ],
              // Completed Courses
              if (completed.isNotEmpty) ...[
                _SectionHeader(title: 'Completed', count: completed.length),
                const SizedBox(height: 8),
                ...completed.map((e) => _EnrolledCourseCard(enrollment: e)),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── Continue Learning Hero ────────────────────────────────────────────────────

class _ContinueLearningHero extends StatelessWidget {
  const _ContinueLearningHero({required this.enrollment});
  final Map<String, dynamic> enrollment;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final course = enrollment['course'] as Map<String, dynamic>? ?? {};
    final title =
        course['title']?.toString() ??
        enrollment['courseTitle']?.toString() ??
        'Course';
    final thumbnail = course['thumbnail']?.toString();
    final type = course['courseType']?.toString() ?? 'video';
    final progress = (enrollment['progress'] as num?)?.toInt() ?? 0;
    final completed = (enrollment['completedLessons'] as num?)?.toInt() ?? 0;
    final total = (enrollment['totalLessons'] as num?)?.toInt() ?? 0;
    final courseId =
        (enrollment['courseId'] ?? course['id'])?.toString().trim() ?? '';
    final enrollmentId = enrollment['id']?.toString().trim() ?? '';

    void openCourseDetail() {
      if (courseId.isNotEmpty) {
        context.push('/e-learning/course/$courseId');
        return;
      }
      if (enrollmentId.isNotEmpty) {
        context.push('/e-learning/enrollment/$enrollmentId');
        return;
      }
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open course. Pull down to refresh My Courses.',
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: openCourseDetail,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [AppColors.goldPrimary, AppColors.goldDeep]
                : const [AppColors.primary, AppColors.primaryLight],
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.24)
                  : AppColors.primary.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail
            if (thumbnail != null && thumbnail.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: CachedNetworkImage(
                    imageUrl: thumbnail,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Continue Learning',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _SmallTypeBadge(type: type),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  // Progress bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress / 100,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$completed / $total lessons',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      Text(
                        '$progress%',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: openCourseDetail,
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text(
                        'Continue',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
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

class _SmallTypeBadge extends StatelessWidget {
  const _SmallTypeBadge({required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final icon = switch (type) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_rounded,
      'quiz' => Icons.quiz_outlined,
      _ => Icons.play_circle_outline_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            type[0].toUpperCase() + type.substring(1),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section Header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Enrolled Course Card ──────────────────────────────────────────────────────

class _EnrolledCourseCard extends ConsumerWidget {
  const _EnrolledCourseCard({required this.enrollment});
  final Map<String, dynamic> enrollment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = enrollment['course'] as Map<String, dynamic>? ?? {};
    final title =
        course['title']?.toString() ??
        enrollment['courseTitle']?.toString() ??
        'Course';
    final type = course['courseType']?.toString() ?? 'video';
    final progress = (enrollment['progress'] as num?)?.toInt() ?? 0;
    final completed = (enrollment['completedLessons'] as num?)?.toInt() ?? 0;
    final total = (enrollment['totalLessons'] as num?)?.toInt() ?? 0;
    final status = enrollment['status']?.toString() ?? 'active';
    final enrollmentId = enrollment['id']?.toString() ?? '';
    final enrolledAt = enrollment['enrolledAt']?.toString();
    final courseId =
        (enrollment['courseId'] ?? course['id'])?.toString().trim() ?? '';
    final courseDetailAsync = courseId.isNotEmpty
        ? ref.watch(courseDetailProvider(courseId))
        : null;

    void openCourseDetail() {
      if (courseId.isNotEmpty) {
        context.push('/e-learning/course/$courseId');
        return;
      }
      if (enrollmentId.isNotEmpty) {
        context.push('/e-learning/enrollment/$enrollmentId');
      }
    }

    return GestureDetector(
      onTap: openCourseDetail,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: status == 'completed'
                ? const Color(0xFF27AE60).withValues(alpha: 0.2)
                : AppColors.primary.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _IconBox(type: type),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _StatusBadge(status: status),
                          if (enrolledAt != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              _formatDate(enrolledAt),
                              style: TextStyle(
                                fontSize: 10,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  '$progress%',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress / 100,
                minHeight: 5,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation(
                  status == 'completed'
                      ? const Color(0xFF27AE60)
                      : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$completed / $total lessons completed',
              style: TextStyle(fontSize: 11, color: context.textSecondary),
            ),
            if (courseDetailAsync != null)
              courseDetailAsync.maybeWhen(
                data: (courseRow) {
                  final lessons =
                      ((courseRow['lessons'] as List?) ?? [])
                          .map((e) => Map<String, dynamic>.from(e as Map))
                          .toList()
                        ..sort(
                          (a, b) => ((a['order'] as num?)?.toInt() ?? 0)
                              .compareTo((b['order'] as num?)?.toInt() ?? 0),
                        );
                  if (lessons.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Session content',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...lessons.take(3).map((lesson) {
                          final lessonTitle =
                              lesson['title']?.toString() ?? 'Lesson';
                          final lessonType =
                              lesson['type']?.toString() ?? 'video';
                          final lessonId = lesson['id']?.toString() ?? '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _lessonIconForType(lessonType),
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    lessonTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed:
                                      lessonId.isEmpty || enrollmentId.isEmpty
                                      ? null
                                      : () => context.push(
                                          '/e-learning/enrollment/$enrollmentId/lesson/$lessonId',
                                        ),
                                  child: const Text(
                                    'Open',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (lessons.length > 3 && courseId.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () =>
                                  context.push('/e-learning/course/$courseId'),
                              child: Text(
                                'View all ${lessons.length} sessions',
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    try {
      final dt = DateTime.parse(raw).toLocal();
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
    } catch (_) {
      return '';
    }
  }
}

IconData _lessonIconForType(String type) {
  switch (type) {
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'audio':
      return Icons.headphones_rounded;
    case 'quiz':
      return Icons.quiz_outlined;
    default:
      return Icons.play_circle_outline_rounded;
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (type) {
      'pdf' => (const Color(0xFFE74C3C), Icons.picture_as_pdf_outlined),
      'audio' => (const Color(0xFF9B59B6), Icons.headphones_rounded),
      'quiz' => (const Color(0xFF27AE60), Icons.quiz_outlined),
      _ => (const Color(0xFF2980B9), Icons.play_circle_outline_rounded),
    };
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 22, color: color),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'completed' => (const Color(0xFF27AE60), 'Completed'),
      'dropped' => (const Color(0xFFE74C3C), 'Dropped'),
      _ => (AppColors.primaryLight, 'In Progress'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CERTIFICATES TAB
// ═══════════════════════════════════════════════════════════════════════════════

class _CertificatesTab extends ConsumerWidget {
  const _CertificatesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final certsAsync = ref.watch(myCertificatesProvider);

    return certsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (e, _) => _ErrorState(
        message: e.toString(),
        icon: Icons.wifi_off_rounded,
        onRetry: () => ref.invalidate(myCertificatesProvider),
      ),
      data: (certs) {
        if (certs.isEmpty) {
          return const _EmptyState(
            icon: Icons.workspace_premium_outlined,
            title: 'No certificates yet',
            subtitle: 'Complete a course to earn your certificate!',
          );
        }
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => ref.invalidate(myCertificatesProvider),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: certs.length,
            itemBuilder: (_, i) => _CertificateCard(cert: certs[i]),
          ),
        );
      },
    );
  }
}

class _CertificateCard extends ConsumerWidget {
  const _CertificateCard({required this.cert});
  final Map<String, dynamic> cert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courseTitle = cert['courseTitle']?.toString() ?? 'Course';
    final studentName = cert['studentName']?.toString() ?? '';
    final issuedAt = cert['issuedAt']?.toString() ?? '';
    final certId = cert['id']?.toString() ?? '';
    final enrollmentId = cert['enrollmentId']?.toString() ?? '';
    final date = _formatDate(issuedAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.06),
            AppColors.primaryLight.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primaryLight.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enrollmentId.isEmpty
                  ? null
                  : () => context.push(
                      '/e-learning/certificate/$enrollmentId',
                      extra: {'courseTitle': courseTitle},
                    ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AC0D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        size: 28,
                        color: Color(0xFFD4AC0D),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            courseTitle,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (studentName.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              studentName,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 11,
                                color: context.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Issued $date',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF27AE60),
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.04),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(18),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CertAction(
                    icon: Icons.share_rounded,
                    label: 'Share',
                    onTap: enrollmentId.isEmpty
                        ? null
                        : () async {
                            try {
                              final bytes = await ref
                                  .read(lmsServiceProvider)
                                  .downloadCertificatePdf(enrollmentId);
                              await shareCertificatePdfBytes(
                                bytes,
                                courseTitle,
                              );
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      e
                                          .toString()
                                          .replaceAll('Exception:', '')
                                          .trim(),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                  ),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: AppColors.primary.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _CertAction(
                    icon: Icons.info_outline_rounded,
                    label:
                        'ID: ${certId.length > 8 ? '${certId.substring(0, 8)}...' : certId}',
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Certificate ID: $certId')),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String raw) {
    try {
      final dt = DateTime.parse(raw).toLocal();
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
    } catch (_) {
      return raw;
    }
  }
}

class _CertAction extends StatelessWidget {
  const _CertAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: AppColors.primary),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SHARED WIDGETS
// ═══════════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 64,
              color: AppColors.primary.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.icon,
    required this.onRetry,
  });
  final String message;
  final IconData icon;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 56,
              color: AppColors.primary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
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

class _ShimmerList extends StatelessWidget {
  const _ShimmerList({required this.count, required this.height});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.primary.withValues(alpha: 0.1),
      highlightColor: AppColors.primary.withValues(alpha: 0.04),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: count,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
