import 'dart:async';

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:quran_app/core/network/dio_error_message.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/features/events/utils/image_url_resolver.dart';
import 'package:quran_app/features/quran_learning/data/quran_learning_teacher_kyc_api.dart';
import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Read-only view of the teacher’s KYC submission (from profile menu).
class QuranLearningTeacherKycDetailsScreen extends ConsumerStatefulWidget {
  const QuranLearningTeacherKycDetailsScreen({super.key});

  @override
  ConsumerState<QuranLearningTeacherKycDetailsScreen> createState() =>
      _QuranLearningTeacherKycDetailsScreenState();
}

class _QuranLearningTeacherKycDetailsScreenState
    extends ConsumerState<QuranLearningTeacherKycDetailsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _fields = [];
  Map<String, dynamic>? _submission;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(quranLearningAuthServiceProvider);
      await auth.ensureAuthTokenOnDio();
      List<Map<String, dynamic>> fields = [];
      try {
        fields = await fetchPublicTeacherKycFields(auth.dio);
      } catch (_) {}
      final bundle = await fetchTeacherKycBundle(auth.dio);
      final bundleFields = bundle['fields'];
      if (bundleFields is List && bundleFields.isNotEmpty) {
        fields = bundleFields
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      final sub = bundle['submission'];
      Map<String, dynamic>? submission;
      if (sub is Map) submission = Map<String, dynamic>.from(sub);
      if (!mounted) return;
      setState(() {
        _fields = fields;
        _submission = submission;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is DioException ? dioErrorMessage(e) : e.toString();
      });
    }
  }

  String _statusLabel() {
    final s = _submission?['status']?.toString().toLowerCase();
    if (s == null || s.isEmpty) return 'Not submitted';
    return s[0].toUpperCase() + s.substring(1);
  }

  Color _statusColor(BuildContext context) {
    final s = _submission?['status']?.toString().toLowerCase();
    if (s == 'approved') return const Color(0xFF2E7D32);
    if (s == 'rejected') return const Color(0xFFC62828);
    if (s == 'pending') return const Color(0xFF1565C0);
    return context.textSecondary;
  }

  Map<String, dynamic> _responses() {
    final r = _submission?['responses'];
    if (r is Map) return Map<String, dynamic>.from(r);
    return {};
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : AppColors.bgBase;
    final primary = context.primaryColor;
    final border = context.dividerColor.withValues(alpha: isDark ? 0.45 : 0.75);
    final onCard = context.textPrimary;
    final muted = context.textSecondary;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: const Text('KYC details'),
        backgroundColor: pageBg,
        foregroundColor: onCard,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 14,
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              color: primary,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  if (_fields.isEmpty)
                    Text(
                      'No verification fields are configured for teachers yet.',
                      style: TextStyle(fontSize: 14, color: muted, height: 1.4),
                    )
                  else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: muted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusColor(
                                    context,
                                  ).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _statusLabel(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: _statusColor(context),
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_submission?['reviewedAt'] != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Reviewed: ${_formatIso(_submission!['reviewedAt']?.toString())}',
                              style: TextStyle(fontSize: 13, color: muted),
                            ),
                          ],
                          if (_submission?['rejectionReason'] != null &&
                              '${_submission!['rejectionReason']}'
                                  .trim()
                                  .isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Rejection reason',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_submission!['rejectionReason']}',
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context).colorScheme.error,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Your answers',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: onCard,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._fields.map(
                      (f) =>
                          _fieldTile(context, f, border, onCard, muted, isDark),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          context
                              .push('/quran-learning/teacher-kyc-onboarding')
                              .then((_) {
                                if (mounted) unawaited(_load());
                              });
                        },
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        label: const Text('Update or resubmit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(
                            color: primary.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  String _formatIso(String? iso) {
    final d = iso != null ? DateTime.tryParse(iso) : null;
    if (d == null) return '—';
    return DateFormat.yMMMd().add_jm().format(d.toLocal());
  }

  Widget _fieldTile(
    BuildContext context,
    Map<String, dynamic> f,
    Color border,
    Color onCard,
    Color muted,
    bool isDark,
  ) {
    final key = f['fieldKey']?.toString() ?? '';
    final label = f['label']?.toString() ?? key;
    final type = f['fieldType']?.toString() ?? 'text';
    final responses = _responses();
    final raw = responses[key];
    final str = raw?.toString().trim() ?? '';
    final isFile = type == 'file' && str.isNotEmpty;
    final resolved = isFile ? resolveImageUrl(str) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: onCard,
                    ),
                  ),
                ),
                Text(
                  type == 'file'
                      ? 'Photo'
                      : type == 'textarea'
                      ? 'Long text'
                      : 'Text',
                  style: TextStyle(
                    fontSize: 11,
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (str.isEmpty)
              Text(
                '—',
                style: TextStyle(
                  fontSize: 14,
                  color: muted.withValues(alpha: 0.8),
                ),
              )
            else if (isFile && resolved != null && resolved.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  resolved,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Text(str, style: TextStyle(fontSize: 12, color: muted)),
                ),
              )
            else
              SelectableText(
                str,
                style: TextStyle(fontSize: 14, height: 1.4, color: onCard),
              ),
          ],
        ),
      ),
    );
  }
}
