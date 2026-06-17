import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../data/chat_service.dart';
import '../../utils/device_contact_phone_utils.dart';
import '../providers/chat_providers.dart';
import 'chat_room_screen.dart';

/// Full-screen list of donors for this beneficiary — pick one to open [ChatRoomScreen].
class RecipientDonorListScreen extends ConsumerStatefulWidget {
  const RecipientDonorListScreen({
    super.key,
    required this.recipientId,
    required this.recipientName,
  });

  final String recipientId;
  final String recipientName;

  @override
  ConsumerState<RecipientDonorListScreen> createState() =>
      _RecipientDonorListScreenState();
}

/// Mint green — matches contact-book style accent from design.
const Color _kContactBookIconColor = Color(0xFF3DCC9C);

/// Device contact matched to a registered app user by phone and/or contact email.
class _RegisteredContactRow {
  const _RegisteredContactRow({
    required this.contactDisplayName,
    required this.contactPhoneLabel,
    required this.donorEmail,
    required this.appDisplayName,
  });
  final String contactDisplayName;
  final String contactPhoneLabel;
  final String donorEmail;
  final String appDisplayName;
}

class _RecipientDonorListScreenState
    extends ConsumerState<RecipientDonorListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _loading = true;
  String? _error;
  List<DonorInfo> _donors = [];
  bool _opening = false;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  bool _contactsLoading = false;
  bool _contactsPermissionDenied = false;
  List<_RegisteredContactRow> _registeredContactRows = [];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<DonorInfo> get _filteredDonors {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _donors;
    return _donors.where((d) {
      final name = d.donorName.toLowerCase();
      final email = d.donorEmail.toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(chatServiceProvider)
          .getDonors(widget.recipientId);
      if (!mounted) return;
      setState(() {
        _donors = list;
        _loading = false;
        _registeredContactRows = [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _onSelect(DonorInfo donor, {String? chatTitleName}) async {
    if (_opening) return;
    setState(() => _opening = true);
    final customTitle = chatTitleName?.trim();
    final titleName = (customTitle != null && customTitle.isNotEmpty)
        ? customTitle
        : donor.donorName;
    try {
      final room = await ref
          .read(chatServiceProvider)
          .getOrCreateRoom(
            recipientId: widget.recipientId,
            type: ChatType.recipientDonor,
            donorEmail: donor.donorEmail.isNotEmpty ? donor.donorEmail : null,
            donorName: donor.donorName,
          );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(
            roomId: room.id,
            chatType: ChatType.recipientDonor,
            recipientId: widget.recipientId,
            recipientName: widget.recipientName,
            chatTitle: 'Chat with $titleName',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open chat. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _openChatFromRegisteredContact(_RegisteredContactRow row) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final room = await ref
          .read(chatServiceProvider)
          .getOrCreateRoom(
            recipientId: widget.recipientId,
            type: ChatType.recipientDonor,
            donorEmail: row.donorEmail,
            donorName: row.appDisplayName,
          );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(
            roomId: room.id,
            chatType: ChatType.recipientDonor,
            recipientId: widget.recipientId,
            recipientName: widget.recipientName,
            chatTitle: 'Chat with ${row.contactDisplayName}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open chat. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _openAppContactsDrawer() {
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _onEndDrawerChanged(bool isOpened) {
    if (isOpened && mounted) {
      _loadContactMatches();
    }
  }

  Future<void> _loadContactMatches() async {
    if (_contactsLoading || !mounted) return;

    if (!deviceContactsSupported()) {
      setState(() {
        _contactsPermissionDenied = false;
        _registeredContactRows = [];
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
          _registeredContactRows = [];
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

      final allRegistered = <RegisteredAppUserByPhone>[];
      const batch = 100;
      for (var i = 0; i < digitList.length; i += batch) {
        final end = i + batch > digitList.length ? digitList.length : i + batch;
        final chunk = digitList.sublist(i, end);
        final regs = await ref
            .read(chatServiceProvider)
            .checkRegisteredPhones(chunk);
        allRegistered.addAll(regs);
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
      final emailToAppName = <String, String>{};
      for (var i = 0; i < emailList.length; i += batch) {
        final end = i + batch > emailList.length ? emailList.length : i + batch;
        final chunk = emailList.sublist(i, end);
        final regs = await ref
            .read(chatServiceProvider)
            .checkRegisteredEmails(chunk);
        for (final r in regs) {
          emailToAppName[r.email] = r.appDisplayName;
        }
      }

      String contactKey(Contact c, String contactName) =>
          (c.id != null && c.id!.isNotEmpty) ? c.id! : contactName;

      final rows = <_RegisteredContactRow>[];
      final seenContactKeys = <String>{};

      for (final c in contacts) {
        var contactName = (c.displayName ?? '').trim();
        if (contactName.isEmpty) contactName = 'Contact';
        final ck = contactKey(c, contactName);

        RegisteredAppUserByPhone? matchedPhone;
        String? phoneLabel;
        for (final p in c.phones) {
          final d = contactPhoneDigits(p.number);
          if (d.length < kMinContactPhoneDigits) continue;
          final m = matchRegisteredAppUserByPhone(d, allRegistered);
          if (m != null) {
            matchedPhone = m;
            final raw = p.number.trim();
            phoneLabel = raw.isNotEmpty ? raw : d;
            break;
          }
        }

        if (matchedPhone != null && phoneLabel != null) {
          if (seenContactKeys.add(ck)) {
            rows.add(
              _RegisteredContactRow(
                contactDisplayName: contactName,
                contactPhoneLabel: phoneLabel,
                donorEmail: matchedPhone.email,
                appDisplayName: matchedPhone.appDisplayName,
              ),
            );
          }
          continue;
        }

        String? matchedEmailAddr;
        for (final e in c.emails) {
          final addr = e.address.trim().toLowerCase();
          if (addr.isEmpty || !addr.contains('@')) continue;
          if (emailToAppName.containsKey(addr)) {
            matchedEmailAddr = addr;
            break;
          }
        }
        if (matchedEmailAddr != null && seenContactKeys.add(ck)) {
          rows.add(
            _RegisteredContactRow(
              contactDisplayName: contactName,
              contactPhoneLabel: matchedEmailAddr,
              donorEmail: matchedEmailAddr,
              appDisplayName: emailToAppName[matchedEmailAddr]!,
            ),
          );
        }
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
        _registeredContactRows = rows;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _contactsLoading = false;
        _registeredContactRows = [];
      });
    }
  }

  Widget _registeredContactTile(
    _RegisteredContactRow row,
    Color heading,
    Color muted,
  ) {
    final initials = row.contactDisplayName.trim().isNotEmpty
        ? row.contactDisplayName.trim()[0].toUpperCase()
        : '?';
    final showAppName =
        row.appDisplayName.toLowerCase() !=
        row.contactDisplayName.toLowerCase();
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _opening
            ? null
            : () {
                Navigator.of(context).pop();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _openChatFromRegisteredContact(row);
                });
              },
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
                      row.contactPhoneLabel,
                      style: TextStyle(fontSize: 12, color: muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (showAppName) ...[
                      const SizedBox(height: 2),
                      Text(
                        'App: ${row.appDisplayName}',
                        style: TextStyle(
                          fontSize: 11,
                          color: muted.withValues(alpha: 0.85),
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

  String _drawerSubtitle() {
    if (_contactsLoading) return 'Checking contacts against app accounts…';
    if (!deviceContactsSupported()) {
      return 'Available on Android, iPhone, or Mac';
    }
    if (_contactsPermissionDenied) {
      return 'Allow contacts to match phone or email with app accounts';
    }
    final n = _registeredContactRows.length;
    if (n == 0) return 'No contacts match a registered app user';
    return '$n contact${n == 1 ? '' : 's'} registered in the app';
  }

  Widget _buildAppContactsDrawer(Color heading, Color muted) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final drawerBg = isDark ? const Color(0xFF1E1E1E) : AppColors.surfaceLight;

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
                          'App contacts',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: heading,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          _drawerSubtitle(),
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
              child: _contactsLoading
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(
                            'Reading contacts and checking the app…',
                            style: TextStyle(fontSize: 14, color: muted),
                          ),
                        ],
                      ),
                    )
                  : !deviceContactsSupported()
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.phone_android_rounded,
                            size: 48,
                            color: muted.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Contacts aren’t available here',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Open this screen on Android, iPhone, or Mac to match your address book with people registered in the app.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                      children: [
                        if (_contactsPermissionDenied) ...[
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
                            'Allow access so we can read phone numbers and emails on your contacts and show only people registered in this app.',
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () async {
                              await FlutterContacts.permissions.openSettings();
                            },
                            icon: const Icon(Icons.settings_rounded, size: 20),
                            label: const Text('Open settings'),
                          ),
                          TextButton(
                            onPressed: _loadContactMatches,
                            child: const Text('Try again'),
                          ),
                        ],
                        if (!_contactsPermissionDenied &&
                            _registeredContactRows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.contact_page_outlined,
                                  size: 56,
                                  color: muted.withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No matches',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: heading,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'No contact matches an active, verified app user by phone or email. Use the same phone they registered with (including country code) or add their app email to the contact.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: muted,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (!_contactsPermissionDenied &&
                            _registeredContactRows.isNotEmpty)
                          ..._registeredContactRows.map(
                            (row) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _registeredContactTile(
                                row,
                                heading,
                                muted,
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

  @override
  Widget build(BuildContext context) {
    final heading = context.textPrimary;
    final muted = context.textSecondary;
    final accent = const Color(0xFF5A7A8A);

    final donorsLoaded = !_loading && _error == null;

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: donorsLoaded ? _buildAppContactsDrawer(heading, muted) : null,
      onEndDrawerChanged: donorsLoaded ? _onEndDrawerChanged : null,
      appBar: AppBar(
        title: const Text('Chat with donor'),
        actions: [
          IconButton(
            tooltip: 'App contacts (device address book + registered donors)',
            icon: Icon(
              Icons.contact_page_rounded,
              color: donorsLoaded ? _kContactBookIconColor : null,
            ),
            onPressed: donorsLoaded ? _openAppContactsDrawer : null,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: ResponsiveMaxWidth(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline_rounded, size: 48, color: muted),
                      const SizedBox(height: 16),
                      Text(
                        'Could not load donors',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: muted),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : _donors.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 56,
                        color: muted.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'No donors yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'When someone donates to you through the app (non-anonymous), they will appear here so you can thank them.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: muted,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.responsive.horizontalPadding,
                      8,
                      context.responsive.horizontalPadding,
                      4,
                    ),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search by name or email',
                        filled: true,
                        fillColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? heading.withValues(alpha: 0.08)
                            : AppColors.surfaceLight,
                        prefixIcon: Icon(
                          Icons.contact_page_rounded,
                          color: _kContactBookIconColor,
                          size: 26,
                        ),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear',
                                icon: Icon(Icons.clear_rounded, color: muted),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: heading.withValues(alpha: 0.12),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: heading.withValues(alpha: 0.12),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: _kContactBookIconColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _filteredDonors.isEmpty
                        ? _DonorListEmptyState(
                            heading: heading,
                            muted: muted,
                            hasSearchQuery: _searchController.text
                                .trim()
                                .isNotEmpty,
                          )
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              context.responsive.horizontalPadding,
                              8,
                              context.responsive.horizontalPadding,
                              28,
                            ),
                            itemCount: _filteredDonors.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final d = _filteredDonors[i];
                              final initials = d.donorName.trim().isNotEmpty
                                  ? d.donorName.trim()[0].toUpperCase()
                                  : '?';
                              return Material(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: _opening ? null : () => _onSelect(d),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: accent.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            initials,
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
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
                                                d.donorName,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color: heading,
                                                ),
                                              ),
                                              if (d.donorEmail.isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  d.donorEmail,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: muted,
                                                  ),
                                                ),
                                              ],
                                              if (d.registeredInApp) ...[
                                                const SizedBox(height: 6),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        _kContactBookIconColor
                                                            .withValues(
                                                              alpha: 0.15,
                                                            ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'App account',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          _kContactBookIconColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (_opening)
                                          const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        else
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            color: muted.withValues(alpha: 0.5),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _DonorListEmptyState extends StatelessWidget {
  const _DonorListEmptyState({
    required this.heading,
    required this.muted,
    required this.hasSearchQuery,
  });

  final Color heading;
  final Color muted;
  final bool hasSearchQuery;

  @override
  Widget build(BuildContext context) {
    if (!hasSearchQuery) {
      return const SizedBox.shrink();
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.contact_page_rounded,
              size: 48,
              color: _kContactBookIconColor.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 12),
            Text(
              'No donors match your search',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try a different name or email.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}
