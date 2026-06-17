import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

/// Summary + transactions for the signed-in Sadaqa beneficiary (mobile portal).
final sadaqaRecipientPortalSummaryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      final auth = ref.watch(authServiceProvider);
      await auth.ensureAuthTokenOnDio();
      return auth.fetchSadaqaRecipientPortalSummary();
    });
