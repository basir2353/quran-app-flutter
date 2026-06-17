import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import '../providers/hajj_providers.dart';
import '../widgets/hajj_flow_shell.dart';

// ─── Document type options ────────────────────────────────────────────────────
/// Admin-uploaded files for completed trips (backend [HajjDocument.type]).
const _kCompletionMediaType = 'completion_media';

const _docTypes = [
  ('passport_copy', 'Passport Copy'),
  ('id_copy_front', 'National ID — Front'),
  ('id_copy_back', 'National ID — Back'),
  ('id_copy', 'National ID / Residence (single)'),
  ('photo', 'Passport Photo'),
  ('vaccination', 'Vaccination Card'),
  ('other', 'Other Document'),
];

// ─── Status meta ──────────────────────────────────────────────────────────────
class _SM {
  const _SM(this.label, this.color, this.icon, this.description);
  final String label;
  final Color color;
  final IconData icon;
  final String description;
}

const _statusMeta = <String, _SM>{
  'draft': _SM(
    'Draft',
    Color(0xFF9e9e9e),
    Icons.edit_outlined,
    'Application created but not yet submitted',
  ),
  'submitted': _SM(
    'Submitted',
    Color(0xFF1565c0),
    Icons.send_outlined,
    'Your application has been received',
  ),
  'review': _SM(
    'Under Review',
    Color(0xFFf57c00),
    Icons.search_outlined,
    'Our team is reviewing your application',
  ),
  'documents_verified': _SM(
    'Documents Verified',
    Color(0xFF0288d1),
    Icons.verified_outlined,
    'All documents have been verified',
  ),
  'awaiting_payment': _SM(
    'Awaiting Payment',
    Color(0xFFe65100),
    Icons.payment_outlined,
    'Please complete the payment to proceed',
  ),
  'approved': _SM(
    'Approved',
    Color(0xFF2e7d32),
    Icons.check_circle_outline,
    'Your application is approved',
  ),
  'visa_processing': _SM(
    'Visa Processing',
    Color(0xFF6a1b9a),
    Icons.airplane_ticket_outlined,
    'Saudi visa is being processed',
  ),
  'confirmed': _SM(
    'Confirmed',
    Color(0xFF00695c),
    Icons.flight_takeoff_outlined,
    'Your journey is confirmed!',
  ),
  'completed': _SM(
    'Completed',
    Color(0xFF1b5e20),
    Icons.emoji_events_outlined,
    'Journey completed — JazakAllah Khairan',
  ),
  'rejected': _SM(
    'Rejected',
    Color(0xFFc62828),
    Icons.cancel_outlined,
    'Application was not approved',
  ),
};

const _timelineOrder = [
  'submitted',
  'review',
  'documents_verified',
  'awaiting_payment',
  'approved',
  'visa_processing',
  'confirmed',
  'completed',
];

_SM _meta(String? s) =>
    _statusMeta[s ?? ''] ??
    const _SM('Unknown', Color(0xFF9e9e9e), Icons.help_outline, '');

/// Groups completion docs by admin [heading]; section order follows first appearance.
List<({String? title, List<Map<String, dynamic>> items})>
_groupCompletionByHeading(List<Map<String, dynamic>> docs) {
  final orderKeys = <String>[];
  final byKey = <String, List<Map<String, dynamic>>>{};
  for (final d in docs) {
    final raw = (d['heading'] as String?)?.trim() ?? '';
    if (!byKey.containsKey(raw)) {
      byKey[raw] = [];
      orderKeys.add(raw);
    }
    byKey[raw]!.add(d);
  }
  return [
    for (final k in orderKeys) (title: k.isEmpty ? null : k, items: byKey[k]!),
  ];
}

/// Opens Hajj attachments in-app (PDF / image / video) via [LmsProductContentScreen].
void openHajjAttachmentInApp(
  BuildContext context,
  String? relativeUrl,
  String title,
) {
  if (relativeUrl == null || relativeUrl.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No file is available for this item.')),
    );
    return;
  }
  final fileName = relativeUrl.split('/').last;
  context.pushNamed(
    'lmsProductContent',
    extra: <String, dynamic>{
      'title': title,
      'url': relativeUrl.trim(),
      'fileName': fileName,
    },
  );
}

// ─── Screen ───────────────────────────────────────────────────────────────────
class HajjApplicationDetailScreen extends ConsumerStatefulWidget {
  const HajjApplicationDetailScreen({super.key, required this.applicationId});
  final String applicationId;

  @override
  ConsumerState<HajjApplicationDetailScreen> createState() =>
      _HajjApplicationDetailScreenState();
}

class _HajjApplicationDetailScreenState
    extends ConsumerState<HajjApplicationDetailScreen> {
  bool _uploadingDoc = false;
  String? _uploadError;

  // ─── Upload a document ───────────────────────────────────────────────────

  Future<void> _uploadDocument() async {
    // Show picker sheet
    final docType = await _pickDocType();
    if (docType == null || !mounted) return;

    final picked = await _pickFile();
    if (picked == null || !mounted) return;

    setState(() {
      _uploadingDoc = true;
      _uploadError = null;
    });

    try {
      final service = ref.read(hajjServiceProvider);
      await service.uploadHajjDocument(
        File(picked.path),
        widget.applicationId,
        docType,
      );
      if (!mounted) return;
      // Refresh the application detail
      ref.invalidate(hajjApplicationDetailProvider(widget.applicationId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document uploaded successfully!'),
          backgroundColor: AppColors.goldPrimary,
        ),
      );
    } catch (e) {
      setState(
        () => _uploadError = e.toString().replaceAll('Exception:', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _uploadingDoc = false);
    }
  }

  Future<String?> _pickDocType() async {
    return showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Select Document Type',
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(height: 1),
            ..._docTypes.map(
              (dt) => ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(dt.$2),
                onTap: () => Navigator.pop(ctx, dt.$1),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<XFile?> _pickFile() async {
    return showModalBottomSheet<XFile>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () async {
                final f = await ImagePicker().pickImage(
                  source: ImageSource.camera,
                  imageQuality: 85,
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx, f);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () async {
                final f = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx, f);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(
      hajjApplicationDetailProvider(widget.applicationId),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: HajjFlowUi.appBar(
        context,
        title: 'Application detail',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(
              hajjApplicationDetailProvider(widget.applicationId),
            ),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: HajjFlowUi.pageBackground(context),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _ErrorView(
            error: e.toString(),
            onRetry: () => ref.invalidate(
              hajjApplicationDetailProvider(widget.applicationId),
            ),
          ),
          data: (app) => _Body(
            app: app,
            uploadingDoc: _uploadingDoc,
            uploadError: _uploadError,
            onUploadDoc: _uploadDocument,
          ),
        ),
      ),
    );
  }
}

// ─── Body ─────────────────────────────────────────────────────────────────────
class _Body extends StatelessWidget {
  const _Body({
    required this.app,
    required this.uploadingDoc,
    required this.uploadError,
    required this.onUploadDoc,
  });
  final Map<String, dynamic> app;
  final bool uploadingDoc;
  final String? uploadError;
  final VoidCallback onUploadDoc;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = app['status'] as String? ?? 'submitted';
    final meta = _meta(status);
    final appId = app['id'] as String? ?? '';
    final type = app['type'] as String? ?? 'Hajj';
    final history =
        (app['statusHistory'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final docs =
        (app['documents'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final applicantDocs = docs
        .where((d) => (d['type'] as String?) != _kCompletionMediaType)
        .toList();
    final completionDocs = docs
        .where((d) => (d['type'] as String?) == _kCompletionMediaType)
        .toList();
    final completionGroups = _groupCompletionByHeading(completionDocs);

    /// false = admin has not published yet; null/true = show materials when present (legacy API).
    final tripMaterialsStagedOnly =
        app['completionTripMaterialsPublished'] == false;
    final pkg = app['package'] as Map<String, dynamic>?;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ResponsiveMaxWidth(
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.md,
          AppSpacing.screenH,
          AppSpacing.xl,
        ),
        children: [
          // ── Status banner ──────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [meta.color, meta.color.withValues(alpha: 0.78)],
              ),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.white.withValues(alpha: 0.2)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.goldDark.withValues(
                    alpha: isDark ? 0.25 : 0.1,
                  ),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(meta.icon, color: AppColors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.label,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta.description,
                            style: TextStyle(
                              color: AppColors.white.withValues(alpha: 0.88),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '#${appId.substring(0, 8).toUpperCase()}  •  $type',
                            style: TextStyle(
                              color: AppColors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (status == 'awaiting_payment') ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () =>
                        context.push('/hajj/application/$appId/pay'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: meta.color,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.payment_rounded),
                    label: const Text(
                      'Pay now',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // ── 9-Step Timeline ────────────────────────────────────────
          _SectionCard(
            title: 'Application journey',
            icon: Icons.timeline_rounded,
            child: _Timeline(currentStatus: status, history: history),
          ),
          const SizedBox(height: AppSpacing.smd),

          // ── Documents (your uploads) ──────────────────────────────
          _SectionCard(
            title: 'Documents (${applicantDocs.length} uploaded)',
            icon: Icons.folder_outlined,
            action: uploadingDoc
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : FilledButton.icon(
                    onPressed: onUploadDoc,
                    icon: const Icon(Icons.upload_rounded, size: 16),
                    label: const Text('Upload'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                  ),
            child: Column(
              children: [
                if (uploadError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            uploadError!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (applicantDocs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 48,
                          color: cs.primary.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No documents uploaded yet.',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap "Upload" to add your passport copy, ID, or photo.',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: applicantDocs
                        .map((doc) => _DocTile(doc: doc))
                        .toList(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (status == 'completed') ...[
            _SectionCard(
              title: tripMaterialsStagedOnly
                  ? 'Materials from your journey'
                  : (completionDocs.isEmpty
                        ? 'Materials from your journey (0)'
                        : 'Materials from your journey (${completionDocs.length} · ${completionGroups.length} ${completionGroups.length == 1 ? 'section' : 'sections'})'),
              icon: Icons.collections_outlined,
              child: tripMaterialsStagedOnly
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Photos and documents from your journey will show here after your organizer saves and publishes them in the admin portal.',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    )
                  : completionDocs.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'When your trip is complete, the team may share photos, videos, or documents here.',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < completionGroups.length; i++) ...[
                          if (i > 0) const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              completionGroups[i].title ?? 'General',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.goldDark,
                              ),
                            ),
                          ),
                          ...completionGroups[i].items.map(
                            (doc) => _CompletionMediaTile(doc: doc),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 12),
          ],

          // ── Personal Info ──────────────────────────────────────────
          _SectionCard(
            title: 'Personal Information',
            icon: Icons.person_outlined,
            child: Column(
              children: [
                _Row('Full Name', app['fullName']),
                _Row('Arabic Name', app['arabicName']),
                _Row('Gender', app['gender']),
                _Row('Date of Birth', _fmtDate(app['dob'])),
                _Row('Phone', app['phone']),
                _Row('City', app['city']),
                _Row(
                  'Emergency Contact',
                  _joinNotNull([
                    app['emergencyContactName'],
                    app['emergencyContactPhone'],
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Identity ──────────────────────────────────────────────
          _SectionCard(
            title: 'Identity & Passport',
            icon: Icons.badge_outlined,
            child: Column(
              children: [
                _Row('National ID', app['nationalId']),
                _Row('Residence ID', app['residenceId']),
                _Row('Passport No.', app['passportNumber']),
                _Row('Passport Expiry', _fmtDate(app['passportExpiry'])),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Travel ────────────────────────────────────────────────
          _SectionCard(
            title: 'Travel Preferences',
            icon: Icons.flight_outlined,
            child: Column(
              children: [
                _Row('Travel Type', app['travelType']),
                _Row('Departure', app['departureCity']),
                _Row('Month', app['travelMonth']),
                _Row('Travellers', app['travelerCount']?.toString()),
                _Row(
                  'Previous Hajj',
                  app['previousHajj'] == true ? 'Yes' : 'No',
                ),
                _Row(
                  'Flight',
                  app['flightIncluded'] == true ? 'Included' : 'Not included',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Accommodation ─────────────────────────────────────────
          _SectionCard(
            title: 'Accommodation',
            icon: Icons.hotel_outlined,
            child: Column(
              children: [
                _Row('Room', app['roomPreference']),
                _Row(
                  'Destination',
                  app['makkahMadinah'] == true
                      ? 'Makkah + Madinah'
                      : 'Makkah Only',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Package ───────────────────────────────────────────────
          _SectionCard(
            title: 'Package',
            icon: Icons.inventory_2_outlined,
            child: Column(
              children: [
                _Row('Package Type', app['packageType']),
                if (pkg != null) ...[
                  _Row('Name', pkg['name']),
                  _Row('Price', pkg['price']?.toString()),
                  _Row('Duration', pkg['duration']),
                  _Row('Hotel', pkg['hotel']),
                  _Row(
                    'Flight',
                    pkg['flight'] == true ? 'Included' : 'Not included',
                  ),
                ],
                if ((app['notes'] as String?)?.isNotEmpty ?? false)
                  _Row('Notes', app['notes']),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String? _fmtDate(dynamic v) {
    if (v == null) return null;
    try {
      return DateFormat('d MMM yyyy').format(DateTime.parse(v as String));
    } catch (_) {
      return v.toString();
    }
  }

  String? _joinNotNull(List<dynamic> parts) {
    final v = parts.where((p) => p != null && p.toString().isNotEmpty).toList();
    return v.isEmpty ? null : v.join(' — ');
  }
}

// ─── Document tile ────────────────────────────────────────────────────────────
class _CompletionMediaTile extends StatelessWidget {
  const _CompletionMediaTile({required this.doc});
  final Map<String, dynamic> doc;

  IconData _iconForUrl(String? path) {
    final p = (path ?? '').toLowerCase();
    if (p.contains('.mp4') ||
        p.contains('.webm') ||
        p.contains('.mov') ||
        p.contains('.mpeg') ||
        p.contains('.avi') ||
        p.contains('.mkv') ||
        p.contains('.3gp')) {
      return Icons.videocam_outlined;
    }
    if (p.contains('.pdf')) return Icons.picture_as_pdf_outlined;
    if (p.contains('.jpg') ||
        p.contains('.jpeg') ||
        p.contains('.png') ||
        p.contains('.gif') ||
        p.contains('.webp')) {
      return Icons.image_outlined;
    }
    return Icons.attach_file_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final url = doc['fileUrl'] as String?;
    final name = url != null && url.isNotEmpty ? url.split('/').last : 'File';
    final date = doc['uploadedAt'] != null
        ? DateFormat(
            'd MMM yyyy',
          ).format(DateTime.parse(doc['uploadedAt'] as String))
        : '—';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.goldFaint.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: InkWell(
          onTap: () => openHajjAttachmentInApp(context, url, name),
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smd,
              vertical: AppSpacing.smd,
            ),
            child: Row(
              children: [
                Icon(_iconForUrl(url), color: AppColors.goldDark, size: 28),
                const SizedBox(width: AppSpacing.smd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        date,
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppColors.goldMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc});
  final Map<String, dynamic> doc;

  static const _labels = {
    'passport_copy': 'Passport Copy',
    'id_copy': 'ID / Residence Copy',
    'id_copy_front': 'National ID — Front',
    'id_copy_back': 'National ID — Back',
    'photo': 'Passport Photo',
    'vaccination': 'Vaccination Card',
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final type = doc['type'] as String? ?? 'document';
    final label = _labels[type] ?? type;
    final url = doc['fileUrl'] as String?;
    final date = doc['uploadedAt'] != null
        ? DateFormat(
            'd MMM yyyy',
          ).format(DateTime.parse(doc['uploadedAt'] as String))
        : '—';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: url != null && url.isNotEmpty
            ? () => openHajjAttachmentInApp(context, url, label)
            : null,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.smd),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.surfaceDark
                : AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.medium),
            boxShadow: [
              BoxShadow(
                color: AppColors.goldDark.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.goldFaint.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: AppColors.goldDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.smd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if (url != null)
                      Text(
                        url.split('/').last,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.goldPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.check_circle_outline,
                color: AppColors.goldPrimary,
                size: 20,
              ),
              if (url != null && url.isNotEmpty) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.goldMuted,
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Timeline ─────────────────────────────────────────────────────────────────
class _Timeline extends StatelessWidget {
  const _Timeline({required this.currentStatus, required this.history});
  final String currentStatus;
  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rejected = currentStatus == 'rejected';

    final historyByStatus = <String, String>{};
    for (final h in history) {
      final s = h['newStatus'] as String?;
      if (s != null) historyByStatus[s] = h['createdAt'] as String? ?? '';
    }

    Widget step(String status, {bool isLast = false}) {
      final m = _meta(status);
      final current = currentStatus == status;
      final reached = !rejected && _isReached(status, currentStatus);
      final ts = historyByStatus[status];
      final histEntry = history.firstWhere(
        (h) =>
            h['newStatus'] == status &&
            (h['notes'] as String?)?.isNotEmpty == true,
        orElse: () => {},
      );
      final note = histEntry['notes'] as String?;

      final circleColor = (reached || current) && !rejected
          ? m.color
          : AppColors.bgSubtle;

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: circleColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: current && !rejected
                          ? m.color
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    (reached || current) && !rejected ? Icons.check : m.icon,
                    size: 13,
                    color: (reached || current) && !rejected
                        ? Colors.white
                        : cs.onSurfaceVariant,
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 36,
                    color: reached
                        ? m.color.withValues(alpha: 0.3)
                        : AppColors.goldFaint,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        m.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: current
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: current ? m.color : cs.onSurface,
                        ),
                      ),
                      if (current) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: m.color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Current',
                            style: TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (ts != null && ts.isNotEmpty)
                    Text(
                      DateFormat(
                        'd MMM yyyy, HH:mm',
                      ).format(DateTime.parse(ts).toLocal()),
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  if (note != null && note.isNotEmpty)
                    Text(
                      note,
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...List.generate(
          _timelineOrder.length,
          (i) => step(
            _timelineOrder[i],
            isLast: !rejected && i == _timelineOrder.length - 1,
          ),
        ),
        if (rejected) step('rejected', isLast: true),
      ],
    );
  }

  bool _isReached(String status, String current) {
    if (current == 'rejected') return false;
    final si = _timelineOrder.indexOf(status);
    final ci = _timelineOrder.indexOf(current);
    return si >= 0 && ci >= 0 && si <= ci;
  }
}

// ─── Reusable widgets ─────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.action,
  });
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.white;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Ink(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.goldDark.withValues(alpha: isDark ? 0.22 : 0.07),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 3,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.goldDark, AppColors.goldPrimary],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.smd,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: AppColors.goldPrimary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (action != null) action!,
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: AppColors.goldFaint.withValues(alpha: 0.85),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v = value?.toString();
    if (v == null || v.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 52, color: cs.error),
            const SizedBox(height: AppSpacing.smd),
            Text(
              error,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
