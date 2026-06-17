/// Hajj & Umrah API service — wraps all /api/hajj endpoints.
import 'dart:io';
import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../../core/network/dio_error_message.dart';
import '../../auth/data/auth_storage.dart';

class HajjService {
  HajjService({AuthStorage? storage}) : _storage = storage ?? AuthStorage() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        connectTimeout: const Duration(
          milliseconds: AuthApiConfig.connectTimeout,
        ),
        receiveTimeout: const Duration(
          milliseconds: AuthApiConfig.receiveTimeout,
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(_LazyTokenInterceptor(_storage));
  }

  final AuthStorage _storage;
  late final Dio _dio;

  // ─── Packages ──────────────────────────────────────────────────────────────

  /// Public list of room type labels for Hajj/Umrah applications (admin-managed).
  Future<List<Map<String, dynamic>>> getRoomTypes() async {
    try {
      final res = await _dio.get('/api/hajj/room-types');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['roomTypes'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load room types: ${dioErrorMessage(e)}');
    }
  }

  Future<List<Map<String, dynamic>>> getPackages() async {
    try {
      final res = await _dio.get('/api/hajj/packages');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['packages'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load packages: ${dioErrorMessage(e)}');
    }
  }

  // ─── Applications ──────────────────────────────────────────────────────────

  /// POST /api/hajj/apply — submit full multi-step application
  Future<Map<String, dynamic>> submitApplication(
    HajjApplicationPayload p,
  ) async {
    final payload = p.toJson();
    try {
      final res = await _dio.post('/api/hajj/apply', data: payload);
      final data = res.data as Map<String, dynamic>;
      return data['application'] as Map<String, dynamic>;
    } on DioException catch (e) {
      final errMsg = e.response?.data is Map
          ? ((e.response!.data as Map)['error']?.toString() ??
                dioErrorMessage(e))
          : dioErrorMessage(e);
      throw Exception(errMsg);
    }
  }

  Future<List<Map<String, dynamic>>> getMyApplications() async {
    try {
      final res = await _dio.get('/api/hajj/my-applications');
      final data = res.data as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(data['applications'] as List);
    } on DioException catch (e) {
      throw Exception('Cannot load applications: ${dioErrorMessage(e)}');
    }
  }

  Future<Map<String, dynamic>> getApplicationDetail(String id) async {
    try {
      final res = await _dio.get('/api/hajj/application/$id');
      final data = res.data as Map<String, dynamic>;
      final app = Map<String, dynamic>.from(data['application'] as Map);
      final preview = data['paymentPreview'];
      if (preview is Map) {
        app['paymentPreview'] = Map<String, dynamic>.from(preview);
      }
      return app;
    } on DioException catch (e) {
      throw Exception('Cannot load application: ${dioErrorMessage(e)}');
    }
  }

  /// POST /api/hajj/application/:id/pay — when status is [awaiting_payment].
  Future<Map<String, dynamic>> submitApplicationPayment({
    required String applicationId,
    required String paymentMethod,
    Map<String, String>? paymentMethodFields,
  }) async {
    try {
      final res = await _dio.post(
        '/api/hajj/application/$applicationId/pay',
        data: {
          'paymentMethod': paymentMethod,
          if (paymentMethodFields != null && paymentMethodFields.isNotEmpty)
            'paymentMethodFields': paymentMethodFields,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? ((e.response!.data as Map)['error']?.toString() ??
                dioErrorMessage(e))
          : dioErrorMessage(e);
      throw Exception(msg);
    }
  }

  // ─── Document Upload ───────────────────────────────────────────────────────

  /// Fetch documents for an application.
  Future<List<Map<String, dynamic>>> getDocuments(String applicationId) async {
    try {
      final res = await _dio.get('/api/hajj/application/$applicationId');
      final app = res.data['application'] as Map<String, dynamic>;
      return List<Map<String, dynamic>>.from(app['documents'] as List? ?? []);
    } on DioException catch (e) {
      throw Exception('Cannot load documents: ${dioErrorMessage(e)}');
    }
  }

  /// Upload a single Hajj document file linked to [applicationId].
  /// [docType] should be one of: passport_copy, id_copy, id_copy_front, id_copy_back, photo, vaccination, other
  /// Returns the server-side file URL.
  Future<String> uploadHajjDocument(
    File file,
    String applicationId,
    String docType,
  ) async {
    final token = await _storage.getToken();
    final uploadDio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        headers: {
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.path.split('/').last,
      ),
    });
    final res = await uploadDio.post(
      '/api/hajj/documents/$applicationId',
      queryParameters: {'type': docType},
      data: formData,
    );
    final data = res.data as Map<String, dynamic>;
    return (data['document'] as Map<String, dynamic>)['fileUrl'] as String;
  }
}

// ─── Payload model ────────────────────────────────────────────────────────────

/// Co-traveller rows (Traveller 2, 3, …). Primary applicant stays on the main payload.
class HajjAdditionalApplicantPayload {
  const HajjAdditionalApplicantPayload({
    required this.fullName,
    required this.arabicName,
    required this.gender,
    this.dob,
    required this.passportNumber,
    this.passportExpiry,
    required this.nationalId,
    required this.phone,
  });

  final String fullName;
  final String arabicName;
  final String gender;
  final DateTime? dob;
  final String passportNumber;
  final DateTime? passportExpiry;
  final String nationalId;
  final String phone;

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    if (arabicName.isNotEmpty) 'arabicName': arabicName,
    'gender': gender,
    if (dob != null) 'dob': dob!.toIso8601String(),
    if (passportNumber.isNotEmpty) 'passportNumber': passportNumber,
    if (passportExpiry != null)
      'passportExpiry': passportExpiry!.toIso8601String(),
    if (nationalId.isNotEmpty) 'nationalId': nationalId,
    if (phone.isNotEmpty) 'phone': phone,
  };
}

class HajjApplicationPayload {
  // Step 1 — Personal
  final String type;
  final String fullName;
  final String arabicName;
  final String gender;
  final DateTime? dob;
  final String phone;
  final String city;
  final String emergencyContactName;
  final String emergencyContactPhone;

  // Step 2 — Identity
  final String nationalId;
  final String residenceId;
  final String passportNumber;
  final DateTime? passportExpiry;

  // Step 3 — Travel
  final String travelType;
  final String departureCity;
  final String travelMonth;
  final int travelerCount;
  final bool previousHajj;
  final bool flightIncluded;

  // Step 4 — Accommodation
  final String roomPreference;
  final bool makkahMadinah;

  // Step 5 — Special Needs
  final String healthIssues;
  final bool wheelchairAssistance;
  final String mahramName;
  final String mahramRelation;
  final String mahramPassport;

  // Step 7 — Package
  final String packageType;
  final String? packageId;
  final String notes;

  /// Additional travellers (length should be `travelerCount - 1`).
  final List<HajjAdditionalApplicantPayload> additionalApplicants;

  const HajjApplicationPayload({
    required this.type,
    required this.fullName,
    required this.arabicName,
    required this.gender,
    this.dob,
    required this.phone,
    required this.city,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    required this.nationalId,
    required this.residenceId,
    required this.passportNumber,
    this.passportExpiry,
    required this.travelType,
    required this.departureCity,
    required this.travelMonth,
    required this.travelerCount,
    required this.previousHajj,
    required this.flightIncluded,
    required this.roomPreference,
    required this.makkahMadinah,
    required this.healthIssues,
    required this.wheelchairAssistance,
    required this.mahramName,
    required this.mahramRelation,
    required this.mahramPassport,
    required this.packageType,
    this.packageId,
    required this.notes,
    this.additionalApplicants = const [],
  });

  Map<String, dynamic> toJson() => {
    'type': type,
    'fullName': fullName,
    if (arabicName.isNotEmpty) 'arabicName': arabicName,
    'gender': gender,
    if (dob != null) 'dob': dob!.toIso8601String(),
    'phone': phone,
    'city': city,
    if (emergencyContactName.isNotEmpty)
      'emergencyContactName': emergencyContactName,
    if (emergencyContactPhone.isNotEmpty)
      'emergencyContactPhone': emergencyContactPhone,
    if (nationalId.isNotEmpty) 'nationalId': nationalId,
    if (residenceId.isNotEmpty) 'residenceId': residenceId,
    if (passportNumber.isNotEmpty) 'passportNumber': passportNumber,
    if (passportExpiry != null)
      'passportExpiry': passportExpiry!.toIso8601String(),
    'travelType': travelType,
    'departureCity': departureCity,
    'travelMonth': travelMonth,
    'travelerCount': travelerCount,
    'previousHajj': previousHajj,
    'flightIncluded': flightIncluded,
    'roomPreference': roomPreference,
    'makkahMadinah': makkahMadinah,
    if (healthIssues.isNotEmpty) 'healthIssues': healthIssues,
    'wheelchairAssistance': wheelchairAssistance,
    if (mahramName.isNotEmpty) 'mahramName': mahramName,
    if (mahramRelation.isNotEmpty) 'mahramRelation': mahramRelation,
    if (mahramPassport.isNotEmpty) 'mahramPassport': mahramPassport,
    'packageType': packageType,
    if (packageId != null && packageId!.isNotEmpty) 'packageId': packageId,
    if (notes.isNotEmpty) 'notes': notes,
    if (additionalApplicants.isNotEmpty)
      'applicants': additionalApplicants.map((a) => a.toJson()).toList(),
  };
}

// ─── Lazy token interceptor ────────────────────────────────────────────────────
class _LazyTokenInterceptor extends Interceptor {
  _LazyTokenInterceptor(this._storage);
  final AuthStorage _storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
