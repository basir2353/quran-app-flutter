import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/kyc_service.dart';

class KycStatusScreen extends ConsumerStatefulWidget {
  const KycStatusScreen({super.key});

  @override
  ConsumerState<KycStatusScreen> createState() => _KycStatusScreenState();
}

class _KycStatusScreenState extends ConsumerState<KycStatusScreen> {
  Map<String, dynamic>? _status;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final authService = ref.read(authServiceProvider);
      final kycService = KycService(authService);
      final res = await kycService.getStatus();
      setState(() {
        _status = res;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = 'Failed to load status';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final status = _status?['status'] as String? ?? 'NotSubmitted';
    final kyc = _status?['kyc'] as Map<String, dynamic>?;

    return Scaffold(
      appBar: AppBar(
        title: const Text('KYC Status'),
        actions: [
          if (status == 'NotSubmitted' || status == 'Rejected')
            TextButton(
              onPressed: () => context.push('/kyc/upload').then((_) => _load()),
              child: const Text('Submit'),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStatusCard(status, kyc),
                    if (status == 'NotSubmitted' || status == 'Rejected') ...[
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () =>
                            context.push('/kyc/upload').then((_) => _load()),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: AppColors.primary,
                        ),
                        child: const Text('Submit KYC'),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(String status, Map<String, dynamic>? kyc) {
    IconData icon;
    Color color;
    String label;
    switch (status) {
      case 'Pending':
        icon = Icons.schedule;
        color = AppColors.softGold;
        label = 'Pending review';
        break;
      case 'Approved':
        icon = Icons.check_circle;
        color = AppColors.goldPrimary;
        label = 'Approved';
        break;
      case 'Rejected':
        icon = Icons.cancel;
        color = Colors.red;
        label = 'Rejected';
        break;
      default:
        icon = Icons.help_outline;
        color = AppColors.textHint;
        label = 'Not submitted';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (kyc?['rejectionReason'] != null) ...[
              const SizedBox(height: 12),
              Text(
                kyc!['rejectionReason'].toString(),
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
