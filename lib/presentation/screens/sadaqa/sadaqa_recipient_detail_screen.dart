import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/features/chat/data/chat_service.dart';
import 'package:quran_app/features/chat/presentation/providers/chat_providers.dart';
import 'package:quran_app/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:url_launcher/url_launcher.dart';

const Color _kPriorityRed = Color(0xFFE54D4D);
const double _kMonthlyGoalDefault = 150;

/// Full-screen recipient profile (Overview / Documents / Message) from public list payload.
class SadaqaRecipientDetailScreen extends StatefulWidget {
  const SadaqaRecipientDetailScreen({super.key, required this.recipient});

  final Map<String, dynamic> recipient;

  @override
  State<SadaqaRecipientDetailScreen> createState() =>
      _SadaqaRecipientDetailScreenState();
}

class _SadaqaRecipientDetailScreenState
    extends State<SadaqaRecipientDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _priorityLabel(Map<String, dynamic> r) {
    final cat = (r['categoryName'] as String?)?.toLowerCase() ?? '';
    final cause = (r['linkedCause'] as String?)?.toLowerCase() ?? '';
    final s = '$cat $cause';
    if (s.contains('high') || s.contains('urgent') || s.contains('critical')) {
      return 'High';
    }
    if (s.contains('low')) return 'Low';
    return 'Medium';
  }

  String _appliedAgo(Map<String, dynamic> r) {
    final raw = r['appliedAt']?.toString() ?? r['addedAt']?.toString();
    if (raw == null || raw.isEmpty) return '—';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '—';
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 365) return '${(diff.inDays / 365).floor()} yr ago';
    if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()} mo ago';
    if (diff.inDays >= 7) return '${(diff.inDays / 7).floor()} wk ago';
    if (diff.inDays >= 1) return '${diff.inDays} days ago';
    if (diff.inHours >= 1) return '${diff.inHours} hours ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes} min ago';
    return 'Just now';
  }

  String _str(Map<String, dynamic> r, String key) {
    final v = r[key];
    if (v == null) return '';
    final s = v.toString().trim();
    return s.isEmpty ? '' : s;
  }

  String _formatAge(Map<String, dynamic> r) {
    final v = r['age'];
    if (v == null) return '—';
    if (v is num) return '${v.round()} years';
    final n = int.tryParse(v.toString());
    if (n != null) return '$n years';
    return '—';
  }

  String _formatFamilySize(Map<String, dynamic> r) {
    final v = r['familySize'];
    if (v == null) return '—';
    if (v is num) return '${v.round()} members';
    final n = int.tryParse(v.toString());
    if (n != null) return '$n members';
    return '—';
  }

  String _formatMonthlyIncome(Map<String, dynamic> r) {
    final v = r['monthlyIncome'];
    if (v == null) return '—';
    final n = v is num ? v.toDouble() : double.tryParse(v.toString());
    if (n == null) return '—';
    return 'Br ${n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2)}';
  }

  String _phoneLine(Map<String, dynamic> r) {
    final a = _str(r, 'phone');
    if (a.isNotEmpty) return a;
    return _str(r, 'phoneDisplay');
  }

  String _emailLine(Map<String, dynamic> r) {
    final a = _str(r, 'email');
    if (a.isNotEmpty) return a;
    return _str(r, 'emailDisplay');
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.length >= 2
          ? parts.first.substring(0, 2).toUpperCase()
          : parts.first.toUpperCase();
    }
    return ('${parts.first[0]}${parts.last[0]}').toUpperCase();
  }

  double _raised(Map<String, dynamic> r) {
    final v = r['raisedAmount'];
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipient;
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final surface = context.surfaceColor;
    final bg = context.backgroundColor;
    final name = (r['name'] as String?)?.trim() ?? 'Recipient';
    final loc = (r['location'] as String?)?.trim() ?? '';
    final priority = _priorityLabel(r);
    final isHigh = priority == 'High';
    final phone = _phoneLine(r);
    final email = _emailLine(r);
    final contactExtra = _str(r, 'contactInfo');
    final raised = _raised(r);
    final pct = (raised / _kMonthlyGoalDefault).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  Icon(Icons.person_rounded, color: accent, size: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Recipient Details',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    color: heading,
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              labelColor: accent,
              unselectedLabelColor: muted,
              indicatorColor: accent,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'Documents'),
                Tab(text: 'Message'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(
                    surface: surface,
                    heading: heading,
                    muted: muted,
                    accent: accent,
                    name: name,
                    loc: loc,
                    initials: _initials(name),
                    isHigh: isHigh,
                    priorityLabel: priority,
                    applied: _appliedAgo(r),
                    age: _formatAge(r),
                    familySize: _formatFamilySize(r),
                    monthlyIncome: _formatMonthlyIncome(r),
                    phone: phone,
                    email: email,
                    contactExtra: contactExtra,
                    raised: raised,
                    pct: pct,
                    bio: _bio(r),
                  ),
                  _DocumentsTab(
                    surface: surface,
                    heading: heading,
                    muted: muted,
                    accent: accent,
                    recipient: r,
                  ),
                  _RecipientMessageTab(
                    recipient: r,
                    beneficiaryName: name,
                    heading: heading,
                    muted: muted,
                    accent: accent,
                    surface: surface,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _bio(Map<String, dynamic> r) {
    final notes = (r['notes'] as String?)?.trim() ?? '';
    if (notes.isNotEmpty) return notes;
    final cause = (r['linkedCause'] as String?)?.trim() ?? '';
    if (cause.isNotEmpty) return cause;
    final cat = (r['categoryName'] as String?)?.trim() ?? '';
    if (cat.isNotEmpty) {
      return 'Supported through the $cat programme.';
    }
    return 'Verified beneficiary — your Sadaqa helps directly.';
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.surface,
    required this.heading,
    required this.muted,
    required this.accent,
    required this.name,
    required this.loc,
    required this.initials,
    required this.isHigh,
    required this.priorityLabel,
    required this.applied,
    required this.age,
    required this.familySize,
    required this.monthlyIncome,
    required this.phone,
    required this.email,
    required this.contactExtra,
    required this.raised,
    required this.pct,
    required this.bio,
  });

  final Color surface;
  final Color heading;
  final Color muted;
  final Color accent;
  final String name;
  final String loc;
  final String initials;
  final bool isHigh;
  final String priorityLabel;
  final String applied;
  final String age;
  final String familySize;
  final String monthlyIncome;
  final String phone;
  final String email;
  final String contactExtra;
  final double raised;
  final double pct;
  final String bio;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: heading.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: accent.withValues(alpha: 0.15),
                  child: Text(
                    initials,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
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
                        name,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: heading,
                          height: 1.2,
                        ),
                      ),
                      if (loc.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: muted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                loc,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: muted,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isHigh
                                ? _kPriorityRed
                                : priorityLabel == 'Low'
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isHigh
                                ? 'High Priority'
                                : '$priorityLabel priority',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isHigh
                                  ? Colors.white
                                  : (priorityLabel == 'Low'
                                        ? const Color(0xFF475569)
                                        : const Color(0xFFC2410C)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: heading.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Basic Information',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.calendar_today_outlined,
                        label: 'Applied',
                        value: applied,
                        heading: heading,
                        muted: muted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.person_outline_rounded,
                        label: 'Age',
                        value: age == '—' ? 'Not specified' : age,
                        heading: heading,
                        muted: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.groups_outlined,
                        label: 'Family Size',
                        value: familySize == '—' ? 'Not specified' : familySize,
                        heading: heading,
                        muted: muted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoTile(
                        icon: Icons.attach_money_rounded,
                        label: 'Monthly Income',
                        value: monthlyIncome == '—'
                            ? 'Not specified'
                            : monthlyIncome,
                        heading: heading,
                        muted: muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: heading.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contact Information',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 12),
                _ContactRow(
                  icon: Icons.phone_outlined,
                  text: phone.isEmpty ? 'Not provided' : phone,
                  heading: heading,
                  muted: muted,
                ),
                const SizedBox(height: 10),
                _ContactRow(
                  icon: Icons.email_outlined,
                  text: email.isEmpty ? 'Not provided' : email,
                  heading: heading,
                  muted: muted,
                ),
                if (contactExtra.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _ContactRow(
                    icon: Icons.contact_phone_outlined,
                    text: contactExtra,
                    heading: heading,
                    muted: muted,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.softGoldFaint,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.softGold.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly progress',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Br ${raised.round()} / Br ${_kMonthlyGoalDefault.round()}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    Text(
                      '${(pct * 100).round()}%',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 8,
                    backgroundColor: heading.withValues(alpha: 0.08),
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            bio,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: heading.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.heading,
    required this.muted,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color heading;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: heading.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: muted),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: muted, height: 1.2),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: heading,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.text,
    required this.heading,
    required this.muted,
  });

  final IconData icon;
  final String text;
  final Color heading;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: heading,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _DocumentsTab extends StatelessWidget {
  const _DocumentsTab({
    required this.surface,
    required this.heading,
    required this.muted,
    required this.accent,
    required this.recipient,
  });

  final Color surface;
  final Color heading;
  final Color muted;
  final Color accent;
  final Map<String, dynamic> recipient;

  List<Map<String, String>> _parsedDocs() {
    final raw = recipient['documents'];
    if (raw is! List) return [];
    final out = <Map<String, String>>[];
    for (final e in raw) {
      if (e is Map) {
        final m = Map<String, dynamic>.from(e);
        final name = (m['name']?.toString() ?? 'Document').trim();
        final url = (m['url']?.toString() ?? '').trim();
        if (url.isNotEmpty) {
          out.add({'name': name.isEmpty ? 'Document' : name, 'url': url});
        }
      }
    }
    return out;
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open document')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = _parsedDocs();

    if (docs.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: heading.withValues(alpha: 0.08)),
          ),
          child: Column(
            children: [
              Icon(
                Icons.folder_open_outlined,
                size: 44,
                color: muted.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 14),
              Text(
                'No documents',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Uploaded files for this recipient will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.45, color: muted),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      itemCount: docs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final d = docs[i];
        final label = d['name']!;
        final url = d['url']!;
        return Material(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => _openUrl(context, url),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: heading.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Icon(Icons.description_outlined, color: accent, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap to open',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.open_in_new_rounded, size: 20, color: muted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Donor ↔ beneficiary chat for this recipient (same API as Sadaqa Chat tab).
class _RecipientMessageTab extends ConsumerStatefulWidget {
  const _RecipientMessageTab({
    required this.recipient,
    required this.beneficiaryName,
    required this.heading,
    required this.muted,
    required this.accent,
    required this.surface,
  });

  final Map<String, dynamic> recipient;
  final String beneficiaryName;
  final Color heading;
  final Color muted;
  final Color accent;
  final Color surface;

  @override
  ConsumerState<_RecipientMessageTab> createState() =>
      _RecipientMessageTabState();
}

class _RecipientMessageTabState extends ConsumerState<_RecipientMessageTab> {
  bool _loading = true;
  String? _error;
  String? _roomId;
  String _donorEmail = '';
  String _donorName = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareChat());
  }

  Future<void> _prepareChat() async {
    try {
      final user = await ref.read(authUserProvider.future);
      if (!mounted) return;

      if (user == null) {
        setState(() {
          _loading = false;
          _error = 'sign_in';
        });
        return;
      }

      if (user['isSadaqaRecipient'] == true) {
        setState(() {
          _loading = false;
          _error = 'beneficiary';
        });
        return;
      }

      var donorEmail = (user['email'] as String? ?? '').trim().toLowerCase();
      var donorName = user['name']?.toString().trim() ?? '';
      if (donorName.isEmpty) {
        final first = user['firstName']?.toString().trim() ?? '';
        final last = user['lastName']?.toString().trim() ?? '';
        donorName = '$first $last'.trim();
      }
      if (donorName.isEmpty) {
        donorName = donorEmail.split('@').first;
      }

      final rid = widget.recipient['id']?.toString() ?? '';
      if (rid.isEmpty || donorEmail.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'invalid';
        });
        return;
      }

      final room = await ref
          .read(chatServiceProvider)
          .getOrCreateRoom(
            recipientId: rid,
            type: ChatType.recipientDonor,
            donorEmail: donorEmail,
            donorName: donorName,
          );

      if (!mounted) return;
      setState(() {
        _donorEmail = donorEmail;
        _donorName = donorName;
        _roomId = room.id;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'network';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: widget.accent,
          strokeWidth: 2.5,
        ),
      );
    }

    if (_error == 'sign_in') {
      return _MessagePlaceholder(
        surface: widget.surface,
        heading: widget.heading,
        muted: widget.muted,
        icon: Icons.lock_outline_rounded,
        title: 'Sign in to message',
        body: 'Create an account or sign in to chat with this beneficiary.',
      );
    }

    if (_error == 'beneficiary') {
      return _MessagePlaceholder(
        surface: widget.surface,
        heading: widget.heading,
        muted: widget.muted,
        icon: Icons.info_outline_rounded,
        title: 'Donor chat only',
        body:
            'Beneficiary accounts use the separate chat area in the app. This tab is for donors messaging recipients.',
      );
    }

    if (_error != null || _roomId == null || _roomId!.isEmpty) {
      return _MessagePlaceholder(
        surface: widget.surface,
        heading: widget.heading,
        muted: widget.muted,
        icon: Icons.wifi_off_rounded,
        title: 'Could not open chat',
        body:
            'Check your connection and try again (swipe back and re-open this tab).',
      );
    }

    final titleName = widget.beneficiaryName.trim().isEmpty
        ? 'Recipient'
        : widget.beneficiaryName.trim();

    return ChatRoomScreen(
      roomId: _roomId!,
      chatType: ChatType.recipientDonor,
      recipientId: _donorEmail,
      recipientName: _donorName,
      chatTitle: 'Chat with $titleName',
      senderType: 'donor',
    );
  }
}

class _MessagePlaceholder extends StatelessWidget {
  const _MessagePlaceholder({
    required this.surface,
    required this.heading,
    required this.muted,
    required this.icon,
    required this.title,
    required this.body,
  });

  final Color surface;
  final Color heading;
  final Color muted;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: heading.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 44, color: muted.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: heading,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.45, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
