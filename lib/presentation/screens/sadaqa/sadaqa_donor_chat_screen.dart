import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/responsive_scaffold.dart';
import '../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../features/chat/data/chat_service.dart';
import '../../../features/chat/presentation/providers/chat_providers.dart';
import '../../../features/chat/presentation/screens/chat_room_screen.dart';
import '../../../features/chat/utils/device_contact_phone_utils.dart';

/// Sadaqa Chat tab — shown to the **donor** inside the Sadaqa shell.
///
/// Layout:
///   • Header with search bar
///   • "Your conversations" (existing rooms this donor has with recipients)
///   • "Start a new chat" (full recipient list from public API)
class SadaqaDonorChatScreen extends ConsumerStatefulWidget {
  const SadaqaDonorChatScreen({super.key});

  @override
  ConsumerState<SadaqaDonorChatScreen> createState() =>
      _SadaqaDonorChatScreenState();
}

/// Mint accent — matches beneficiary “App contacts” drawer.
const Color _kContactBookIconColor = Color(0xFF3DCC9C);

/// Address-book row: contact ↔ active Sadaqa beneficiary (phone/email).
class _BeneficiaryContactRow {
  const _BeneficiaryContactRow({
    required this.contactDisplayName,
    required this.hintLabel,
    required this.recipientId,
    required this.beneficiaryName,
    required this.username,
  });
  final String contactDisplayName;
  final String hintLabel;
  final String recipientId;
  final String beneficiaryName;

  /// App @username or email local-part (from API).
  final String username;
}

class _SadaqaDonorChatScreenState extends ConsumerState<SadaqaDonorChatScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _searchCtrl = TextEditingController();
  String _search = '';

  List<ChatRoom> _existingRooms = [];
  List<Map<String, dynamic>> _allRecipients = [];
  bool _loading = true;
  String? _error;

  bool _contactsLoading = false;
  bool _contactsPermissionDenied = false;
  List<_BeneficiaryContactRow> _beneficiaryContactRows = [];

  // Donor identity from the logged-in user
  String _donorEmail = '';
  String _donorName = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      // Resolve donor identity
      final user = await ref.read(authUserProvider.future);
      _donorEmail = (user?['email'] as String? ?? '').trim().toLowerCase();
      final rawName = user?['name']?.toString().trim() ?? '';
      if (rawName.isNotEmpty) {
        _donorName = rawName;
      } else {
        final first = user?['firstName']?.toString().trim() ?? '';
        final last = user?['lastName']?.toString().trim() ?? '';
        _donorName = '$first $last'.trim();
      }
      if (_donorName.isEmpty) _donorName = _donorEmail.split('@').first;

      final service = ref.read(chatServiceProvider);

      // Run both fetches in parallel with correct types
      final List<ChatRoom> rooms = _donorEmail.isNotEmpty
          ? await service.getDonorRooms(_donorEmail)
          : <ChatRoom>[];
      final List<Map<String, dynamic>> recipients = await service
          .getPublicRecipients();

      if (mounted) {
        setState(() {
          _existingRooms = rooms;
          _allRecipients = recipients;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load chats. Please check your connection.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _init();
  }

  Future<void> _openOrCreateRoom(Map<String, dynamic> recipient) async {
    final rid = recipient['id']?.toString() ?? '';
    final rName = recipient['name']?.toString() ?? 'Recipient';
    if (rid.isEmpty || _donorEmail.isEmpty) return;

    final service = ref.read(chatServiceProvider);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final room = await service.getOrCreateRoom(
        recipientId: rid,
        type: ChatType.recipientDonor,
        donorEmail: _donorEmail,
        donorName: _donorName,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // dismiss spinner
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(
            roomId: room.id,
            chatType: ChatType.recipientDonor,
            recipientId: _donorEmail,
            recipientName: _donorName,
            chatTitle: 'Chat with $rName',
            senderType: 'donor',
          ),
        ),
      );
      // Refresh room list after returning
      final rooms = await service.getDonorRooms(_donorEmail);
      if (mounted) setState(() => _existingRooms = rooms);
    } catch (_) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open chat. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _openExistingRoom(ChatRoom room) async {
    final rName = room.recipient?.isNotEmpty == true
        ? room.recipient!
        : 'Recipient';
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(
          roomId: room.id,
          chatType: ChatType.recipientDonor,
          recipientId: _donorEmail,
          recipientName: _donorName,
          chatTitle: 'Chat with $rName',
          senderType: 'donor',
        ),
      ),
    );
    // Refresh after returning
    if (mounted && _donorEmail.isNotEmpty) {
      final rooms = await ref
          .read(chatServiceProvider)
          .getDonorRooms(_donorEmail);
      if (mounted) setState(() => _existingRooms = rooms);
    }
  }

  void _openContactsDrawer() {
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _onEndDrawerChanged(bool isOpened) {
    if (isOpened && mounted) _loadBeneficiaryContactMatches();
  }

  Future<void> _loadBeneficiaryContactMatches() async {
    if (_contactsLoading || !mounted) return;

    if (!deviceContactsSupported()) {
      setState(() {
        _contactsPermissionDenied = false;
        _beneficiaryContactRows = [];
      });
      return;
    }

    setState(() {
      _contactsLoading = true;
      _contactsPermissionDenied = false;
    });

    try {
      var granted = await FlutterContacts.permissions.has(PermissionType.read);
      if (!granted) {
        final status = await FlutterContacts.permissions.request(
          PermissionType.read,
        );
        granted =
            status == PermissionStatus.granted ||
            status == PermissionStatus.limited;
      }

      if (!granted) {
        if (!mounted) return;
        setState(() {
          _contactsLoading = false;
          _contactsPermissionDenied = true;
          _beneficiaryContactRows = [];
        });
        return;
      }

      final contacts = await FlutterContacts.getAll(
        properties: {ContactProperty.phone, ContactProperty.email},
      );

      final uniqueDigits = <String>{};
      for (final c in contacts) {
        for (final p in c.phones) {
          final d = contactPhoneDigits(p.number);
          if (d.length >= kMinContactPhoneDigits) {
            uniqueDigits.addAll(phoneDigitVariantsForApi(d));
          }
        }
      }
      final digitList = uniqueDigits.toList()..sort();
      if (digitList.length > 500) {
        digitList.removeRange(500, digitList.length);
      }

      final uniqueEmails = <String>{};
      for (final c in contacts) {
        for (final e in c.emails) {
          final addr = e.address.trim().toLowerCase();
          if (addr.isNotEmpty && addr.contains('@')) uniqueEmails.add(addr);
        }
      }
      final emailList = uniqueEmails.toList()..sort();
      if (emailList.length > 500) {
        emailList.removeRange(500, emailList.length);
      }

      final service = ref.read(chatServiceProvider);
      final apiMatches = await service.matchBeneficiariesFromContacts(
        phones: digitList,
        emails: emailList,
      );

      final byId = <String, Map<String, dynamic>>{};
      for (final r in _allRecipients) {
        final id = r['id']?.toString() ?? '';
        if (id.isNotEmpty) byId[id] = r;
      }

      final matchedIds = <String>{};
      final metaById = <String, Map<String, String>>{};
      for (final m in apiMatches) {
        final id = m['recipientId']?.toString() ?? '';
        if (id.isEmpty) continue;
        matchedIds.add(id);
        final fromApi = (m['username']?.toString() ?? '').trim();
        final fromPublic = (byId[id]?['username']?.toString() ?? '').trim();
        metaById[id] = {
          'name': m['name']?.toString() ?? 'Recipient',
          'username': fromApi.isNotEmpty ? fromApi : fromPublic,
        };
      }

      String contactKey(Contact c, String contactName) =>
          (c.id != null && c.id!.isNotEmpty) ? c.id! : contactName;

      final rows = <_BeneficiaryContactRow>[];
      final seenContactKeys = <String>{};

      for (final c in contacts) {
        var contactName = (c.displayName ?? '').trim();
        if (contactName.isEmpty) contactName = 'Contact';
        final ck = contactKey(c, contactName);

        String? matchedRid;
        String? hintLabel;

        for (final p in c.phones) {
          final d = contactPhoneDigits(p.number);
          if (d.length < kMinContactPhoneDigits) continue;
          for (final rid in matchedIds) {
            final r = byId[rid];
            if (r == null) continue;
            final rPhone = contactPhoneDigits(r['phone']?.toString() ?? '');
            if (rPhone.isEmpty) continue;
            if (!phonesMatchDigits(d, rPhone)) continue;
            matchedRid = rid;
            final raw = p.number.trim();
            hintLabel = raw.isNotEmpty ? raw : d;
            break;
          }
          if (matchedRid != null) break;
        }

        if (matchedRid != null && hintLabel != null) {
          if (seenContactKeys.add(ck)) {
            final meta = metaById[matchedRid]!;
            rows.add(
              _BeneficiaryContactRow(
                contactDisplayName: contactName,
                hintLabel: hintLabel,
                recipientId: matchedRid,
                beneficiaryName: meta['name']!,
                username: meta['username'] ?? '',
              ),
            );
          }
          continue;
        }

        for (final e in c.emails) {
          final addr = e.address.trim().toLowerCase();
          if (addr.isEmpty || !addr.contains('@')) continue;
          for (final rid in matchedIds) {
            final r = byId[rid];
            if (r == null) continue;
            final rEmail = (r['email']?.toString() ?? '').trim().toLowerCase();
            if (rEmail.isEmpty || rEmail != addr) continue;
            if (seenContactKeys.add(ck)) {
              final meta = metaById[rid]!;
              rows.add(
                _BeneficiaryContactRow(
                  contactDisplayName: contactName,
                  hintLabel: addr,
                  recipientId: rid,
                  beneficiaryName: meta['name']!,
                  username: meta['username'] ?? '',
                ),
              );
            }
            break;
          }
          if (seenContactKeys.contains(ck)) break;
        }
      }

      // Server matched phones/emails to beneficiaries, but linking a specific contact row can
      // fail (e.g. formatting). Still surface those beneficiaries so the user can chat.
      final linkedIds = rows.map((r) => r.recipientId).toSet();
      for (final rid in matchedIds) {
        if (linkedIds.contains(rid)) continue;
        final meta = metaById[rid];
        if (meta == null) continue;
        rows.add(
          _BeneficiaryContactRow(
            contactDisplayName: meta['name']!,
            hintLabel: 'Matches a number or email in your contacts',
            recipientId: rid,
            beneficiaryName: meta['name']!,
            username: meta['username'] ?? '',
          ),
        );
        linkedIds.add(rid);
      }
      rows.sort(
        (a, b) => a.contactDisplayName.toLowerCase().compareTo(
          b.contactDisplayName.toLowerCase(),
        ),
      );

      if (!mounted) return;
      setState(() {
        _contactsLoading = false;
        _contactsPermissionDenied = false;
        _beneficiaryContactRows = rows;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _contactsLoading = false;
        _beneficiaryContactRows = [];
      });
    }
  }

  void _openChatFromContactRow(_BeneficiaryContactRow row) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openOrCreateRoom({
        'id': row.recipientId,
        'name': row.beneficiaryName,
        'username': row.username,
      });
    });
  }

  String _contactsDrawerSubtitle() {
    if (_contactsLoading)
      return 'Matching contacts… You can still pick anyone below.';
    if (!deviceContactsSupported()) {
      return 'Browse all beneficiaries below';
    }
    if (_contactsPermissionDenied) {
      return 'Allow contacts for automatic matching, or choose below';
    }
    final n = _beneficiaryContactRows.length;
    if (n == 0 && _allRecipients.isNotEmpty) {
      return 'No address-book matches yet — choose a beneficiary below';
    }
    if (n == 0) return 'No beneficiaries listed yet';
    return '$n from contacts · or choose anyone below';
  }

  Widget _beneficiaryContactTile(
    _BeneficiaryContactRow row,
    Color heading,
    Color muted,
  ) {
    final initials = row.contactDisplayName.trim().isNotEmpty
        ? row.contactDisplayName.trim()[0].toUpperCase()
        : '?';
    final showPortalName =
        row.beneficiaryName.toLowerCase() !=
        row.contactDisplayName.toLowerCase();
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openChatFromContactRow(row),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _kContactBookIconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _kContactBookIconColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.contactDisplayName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      row.hintLabel,
                      style: TextStyle(fontSize: 12, color: muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (showPortalName) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Beneficiary: ${row.beneficiaryName}',
                        style: TextStyle(
                          fontSize: 11,
                          color: muted.withValues(alpha: 0.85),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (row.username.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        row.username.startsWith('@')
                            ? row.username
                            : '@${row.username}',
                        style: TextStyle(
                          fontSize: 11,
                          color: muted.withValues(alpha: 0.75),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: muted.withValues(alpha: 0.45),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRecipientMapFromDrawer(Map<String, dynamic> r) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openOrCreateRoom(r);
    });
  }

  Widget _buildContactsDrawer(
    Color heading,
    Color muted,
    Color accent,
    Color surface,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final drawerBg = isDark ? const Color(0xFF1E1E1E) : AppColors.surfaceLight;

    final contactSectionChildren = <Widget>[
      if (_contactsLoading)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: heading.withValues(alpha: 0.08),
                  color: accent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Reading contacts and matching numbers…',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
        ),
      if (!deviceContactsSupported())
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 22,
                color: muted.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Contact matching runs on Android, iPhone, or Mac. You can still start a chat from the list below.',
                  style: TextStyle(fontSize: 13, color: muted, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      if (_contactsPermissionDenied) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.perm_contact_calendar_rounded,
                size: 40,
                color: muted.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                'Contacts access is off',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Turn it on to match people in your address book automatically.',
                style: TextStyle(fontSize: 13, color: muted, height: 1.35),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  await FlutterContacts.permissions.openSettings();
                },
                icon: const Icon(Icons.settings_rounded, size: 20),
                label: const Text('Open settings'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loadBeneficiaryContactMatches,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ],
      if (!_contactsPermissionDenied &&
          deviceContactsSupported() &&
          !_contactsLoading &&
          _beneficiaryContactRows.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Text(
            'Tip: save a beneficiary’s phone or app email in your contacts to see them here automatically.',
            style: TextStyle(
              fontSize: 12,
              color: muted.withValues(alpha: 0.9),
              height: 1.35,
            ),
          ),
        ),
      if (_beneficiaryContactRows.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            'From your contacts',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: muted,
              letterSpacing: 0.4,
            ),
          ),
        ),
        ..._beneficiaryContactRows.map(
          (row) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _beneficiaryContactTile(row, heading, muted),
          ),
        ),
        const SizedBox(height: 8),
      ],
    ];

    final directoryChildren = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(
          'All beneficiaries',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: muted,
            letterSpacing: 0.4,
          ),
        ),
      ),
      if (_allRecipients.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'No beneficiaries are listed yet.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted),
          ),
        )
      else
        ..._allRecipients.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _RecipientTile(
              initials: _initials(r['name']?.toString() ?? 'Recipient'),
              name: r['name']?.toString() ?? 'Recipient',
              subtitle: r['username']?.toString() ?? '',
              accent: accent,
              heading: heading,
              muted: muted,
              surface: surface,
              onTap: () => _openRecipientMapFromDrawer(r),
            ),
          ),
        ),
    ];

    return Drawer(
      backgroundColor: drawerBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _kContactBookIconColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.contact_page_rounded,
                      color: _kContactBookIconColor,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Address book',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: heading,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          _contactsDrawerSubtitle(),
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: muted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: heading.withValues(alpha: 0.1)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                children: [...contactSectionChildren, ...directoryChildren],
              ),
            ),
          ],
        ),
      ),
    );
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
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return DateFormat('HH:mm').format(local);
    }
    if (now.difference(local).inDays < 7) {
      return DateFormat('EEE').format(local);
    }
    return DateFormat('d MMM').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = context.primaryColor;
    final bg = context.backgroundColor;
    final surface = context.surfaceColor;

    // Filter all recipients by search (for "Start new chat" section)
    final filteredRecipients = _allRecipients.where((r) {
      if (_search.isEmpty) return true;
      final name = (r['name'] as String? ?? '').toLowerCase();
      final username = (r['username'] as String? ?? '').toLowerCase();
      return name.contains(_search) || username.contains(_search);
    }).toList();

    // Exclude recipients already in existing rooms from "Start new chat"
    final existingRecipientIds = _existingRooms
        .map((r) => r.recipientId)
        .toSet();
    final newRecipients = filteredRecipients
        .where((r) => !existingRecipientIds.contains(r['id']?.toString() ?? ''))
        .toList();

    final contentReady = !_loading && _error == null;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: bg,
      endDrawer: contentReady
          ? _buildContactsDrawer(heading, muted, accent, surface)
          : null,
      onEndDrawerChanged: contentReady ? _onEndDrawerChanged : null,
      body: SafeArea(
        child: ResponsiveMaxWidth(
          child: _loading
              ? Center(
                  child: CircularProgressIndicator(
                    color: accent,
                    strokeWidth: 2.5,
                  ),
                )
              : _error != null
              ? _ErrorView(
                  message: _error!,
                  onRetry: _refresh,
                  accent: accent,
                  heading: heading,
                )
              : RefreshIndicator(
                  color: accent,
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // ── App bar ─────────────────────────────────────
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            context.responsive.horizontalPadding,
                            20,
                            context.responsive.horizontalPadding,
                            0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chat',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: heading,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              Text(
                                'Message a beneficiary directly.',
                                style: TextStyle(fontSize: 14, color: muted),
                              ),
                              const SizedBox(height: 16),

                              // Search bar (contact / address book opens from right)
                              TextField(
                                controller: _searchCtrl,
                                style: TextStyle(color: heading),
                                onChanged: (v) =>
                                    setState(() => _search = v.toLowerCase()),
                                decoration: InputDecoration(
                                  hintText: 'Search recipients…',
                                  hintStyle: TextStyle(
                                    color: heading.withValues(alpha: 0.4),
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: muted,
                                    size: 20,
                                  ),
                                  suffixIcon: contentReady
                                      ? IconButton(
                                          tooltip:
                                              'Match contacts to beneficiaries',
                                          icon: const Icon(
                                            Icons.contact_page_rounded,
                                            color: _kContactBookIconColor,
                                            size: 22,
                                          ),
                                          onPressed: _openContactsDrawer,
                                        )
                                      : null,
                                  filled: true,
                                  fillColor: surface,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 0,
                                    horizontal: 16,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: heading.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: heading.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: accent,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(child: SizedBox(height: 24)),

                      // ── Existing conversations ───────────────────────
                      if (_existingRooms.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                            child: Text(
                              'Your conversations',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: muted,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate((context, i) {
                            final room = _existingRooms[i];
                            final rName = room.recipientName.isNotEmpty
                                ? room.recipientName
                                : 'Recipient';
                            // In recipient_donor rooms the API uses unreadByRecipient for the
                            // beneficiary's unread (donor's outgoing) and unreadByAdmin for the
                            // donor's unread (beneficiary's outgoing). Donor UI must use the latter.
                            final donorUnread = room.unreadByAdmin;
                            final hasUnread = donorUnread > 0;
                            return _ConversationTile(
                              initials: _initials(rName),
                              name: rName,
                              lastMessage: room.lastMessage,
                              time: _formatTime(room.lastMessageAt),
                              unread: donorUnread,
                              accent: accent,
                              heading: heading,
                              muted: muted,
                              surface: surface,
                              hasUnread: hasUnread,
                              onTap: () => _openExistingRoom(room),
                            );
                          }, childCount: _existingRooms.length),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],

                      // ── Start new chat ───────────────────────────────
                      if (newRecipients.isNotEmpty || _search.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                            child: Text(
                              _existingRooms.isEmpty
                                  ? 'Choose a beneficiary'
                                  : 'Start a new conversation',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: muted,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                        if (newRecipients.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                              child: Text(
                                'No recipients match your search.',
                                style: TextStyle(color: muted, fontSize: 14),
                              ),
                            ),
                          )
                        else
                          SliverList(
                            delegate: SliverChildBuilderDelegate((context, i) {
                              final r = newRecipients[i];
                              final name = r['name']?.toString() ?? 'Recipient';
                              final subtitle = r['username']?.toString() ?? '';
                              return _RecipientTile(
                                initials: _initials(name),
                                name: name,
                                subtitle: subtitle,
                                accent: accent,
                                heading: heading,
                                muted: muted,
                                surface: surface,
                                onTap: () => _openOrCreateRoom(r),
                              );
                            }, childCount: newRecipients.length),
                          ),
                      ],

                      // Empty state
                      if (_existingRooms.isEmpty &&
                          newRecipients.isEmpty &&
                          _search.isEmpty)
                        SliverFillRemaining(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(40),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 56,
                                    color: muted.withValues(alpha: 0.3),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'No recipients yet.',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: heading,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Once beneficiaries are added to the portal\nyou can message them here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: muted, height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

// ── Existing conversation tile ────────────────────────────────────────────────

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.initials,
    required this.name,
    required this.lastMessage,
    required this.time,
    required this.unread,
    required this.hasUnread,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
    required this.onTap,
  });

  final String initials, name, lastMessage, time;
  final int unread;
  final bool hasUnread;
  final Color accent, heading, muted, surface;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Avatar
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 18,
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: hasUnread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: heading,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          time,
                          style: TextStyle(
                            fontSize: 11,
                            color: hasUnread
                                ? accent
                                : muted.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lastMessage.isEmpty
                                ? 'No messages yet'
                                : lastMessage,
                            style: TextStyle(
                              fontSize: 13,
                              color: hasUnread ? heading : muted,
                              fontWeight: hasUnread
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$unread',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── New recipient tile ────────────────────────────────────────────────────────

class _RecipientTile extends StatelessWidget {
  const _RecipientTile({
    required this.initials,
    required this.name,
    required this.subtitle,
    required this.accent,
    required this.heading,
    required this.muted,
    required this.surface,
    required this.onTap,
  });

  final String initials, name, subtitle;
  final Color accent, heading, muted, surface;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: muted,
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
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: heading,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle.startsWith('@') ? subtitle : '@$subtitle',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 14,
                      color: accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Chat',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Error view ────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.accent,
    required this.heading,
  });

  final String message;
  final VoidCallback onRetry;
  final Color accent, heading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 52,
              color: accent.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: heading, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
