import 'dart:io';

import 'package:dio/dio.dart';

import '../../auth/data/auth_service.dart';

class KycService {
  KycService(this._authService);

  final AuthService _authService;

  Dio get _dio {
    final dio = _authService.dio;
    return dio;
  }

  Future<void> _ensureAuth() async {
    final token = await _authService.getStoredToken();
    if (token != null && token.isNotEmpty) _authService.setAuthToken(token);
  }

  Future<Map<String, dynamic>> getStatus() async {
    await _ensureAuth();
    final res = await _dio.get('/api/kyc/status');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submit({
    required String documentType,
    String? documentNumber,
    required File documentFront,
    required File documentBack,
    File? selfie,
  }) async {
    await _ensureAuth();
    final formData = FormData.fromMap({
      'documentType': documentType,
      if (documentNumber != null && documentNumber.isNotEmpty)
        'documentNumber': documentNumber,
      'documentFront': await MultipartFile.fromFile(
        documentFront.path,
        filename: 'front.jpg',
      ),
      'documentBack': await MultipartFile.fromFile(
        documentBack.path,
        filename: 'back.jpg',
      ),
      if (selfie != null)
        'selfie': await MultipartFile.fromFile(
          selfie.path,
          filename: 'selfie.jpg',
        ),
    });
    final res = await _dio.post('/api/kyc/submit', data: formData);
    return res.data as Map<String, dynamic>;
  }
}
