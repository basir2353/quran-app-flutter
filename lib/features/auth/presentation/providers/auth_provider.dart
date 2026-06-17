import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_service.dart';
import '../../data/auth_storage.dart';
import '../../../kyc/data/kyc_service.dart';

final authStorageProvider = Provider<AuthStorage>((ref) => AuthStorage());

final authServiceProvider = Provider<AuthService>((ref) {
  final storage = ref.watch(authStorageProvider);
  return AuthService(storage: storage);
});

final authTokenProvider = FutureProvider<String?>((ref) async {
  final service = ref.watch(authServiceProvider);
  return service.getStoredToken();
});

final authUserProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final service = ref.watch(authServiceProvider);
  final token = await service.getStoredToken();
  if (token == null || token.isEmpty) return null;
  service.setAuthToken(token);
  try {
    final res = await service.getMe();
    return res['user'] as Map<String, dynamic>?;
  } catch (_) {
    return null;
  }
});

final isLoggedInProvider = FutureProvider<bool>((ref) async {
  final token = await ref.watch(authTokenProvider.future);
  return token != null && token.isNotEmpty;
});

/// Matches backend logic in PUT /api/user/profile: gender, DOB, country, city.
bool _hasCompleteProfileFields(Map<String, dynamic> user) {
  bool nonEmpty(String key) {
    final v = user[key];
    if (v == null) return false;
    return v.toString().trim().isNotEmpty;
  }

  return nonEmpty('gender') &&
      nonEmpty('dateOfBirth') &&
      nonEmpty('country') &&
      nonEmpty('city');
}

final profileCompletedProvider = FutureProvider<bool>((ref) async {
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return false;
  if (user['profileCompleted'] == true) return true;
  // Stale cache or flag out of sync — treat as complete if required fields are present.
  return _hasCompleteProfileFields(user);
});

/// Latest KYC workflow status from [GET /api/kyc/status] (`NotSubmitted`, `Pending`, `Approved`, `Rejected`).
/// Null if not logged in or the request failed.
final kycStatusStringProvider = FutureProvider<String?>((ref) async {
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return null;
  final auth = ref.watch(authServiceProvider);
  try {
    await auth.ensureAuthTokenOnDio();
    final kyc = KycService(auth);
    final res = await kyc.getStatus();
    return res['status'] as String?;
  } catch (_) {
    return null;
  }
});

bool _kycStatusIsApproved(String? status) {
  if (status == null) return false;
  return status.trim().toLowerCase() == 'approved';
}

/// Home-screen "Complete your profile" dialog: hide when profile is complete **or** KYC is approved.
final shouldShowCompleteProfilePromptProvider = FutureProvider<bool>((
  ref,
) async {
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return false;
  if (await ref.watch(profileCompletedProvider.future)) return false;
  if (_kycStatusIsApproved(await ref.watch(kycStatusStringProvider.future))) {
    return false;
  }
  return true;
});
