/// Events API service — wraps all /api/events and /api/scanner endpoints.
/// Follows the same Dio + AuthApiConfig pattern as AuthService.
import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../auth/data/auth_storage.dart';

class EventsService {
  EventsService({AuthStorage? storage}) : _storage = storage ?? AuthStorage() {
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
    // Use a lazy interceptor that reads the token from secure storage on each request
    _dio.interceptors.add(_LazyTokenInterceptor(_storage));
  }

  final AuthStorage _storage;
  late final Dio _dio;

  /// Load the stored token and attach it to the Dio instance.
  /// Call this before making any authenticated requests.
  Future<void> initToken() async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      _dio.interceptors.removeWhere((e) => e is _TokenInterceptor);
      _dio.interceptors.add(_TokenInterceptor(token));
    }
  }

  /// Re-attach the token after login.
  void setAuthToken(String token) {
    _dio.interceptors.removeWhere((e) => e is _TokenInterceptor);
    _dio.interceptors.add(_TokenInterceptor(token));
  }

  // ─── User-facing APIs ─────────────────────────────────────────────────────

  /// GET /api/donations/payment-methods — same endpoint as donations (active payment methods for app)
  Future<List<Map<String, dynamic>>> getPaymentMethods() async {
    final res = await _dio.get('/api/donations/payment-methods');
    final data = res.data as Map<String, dynamic>?;
    final list = data?['paymentMethods'];
    if (list is! List) return [];
    return list
        .map((e) => Map<String, dynamic>.from(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/events — list published events
  Future<List<Map<String, dynamic>>> getPublishedEvents() async {
    final res = await _dio.get('/api/events');
    final data = res.data as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['events'] as List);
  }

  /// GET /api/events/:id — event detail with ticket types
  Future<Map<String, dynamic>> getEventDetail(String eventId) async {
    final res = await _dio.get('/api/events/$eventId');
    final data = res.data as Map<String, dynamic>;
    return data['event'] as Map<String, dynamic>;
  }

  /// POST /api/events/book — book a ticket. Optional paymentMethod/paymentMethodFields for paid tickets.
  Future<Map<String, dynamic>> bookTicket({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    String? paymentMethod,
    Map<String, String>? paymentMethodFields,
  }) async {
    final payload = <String, dynamic>{
      'event_id': eventId,
      'ticket_type_id': ticketTypeId,
      'quantity': quantity,
    };
    if (paymentMethod != null && paymentMethod.isNotEmpty) {
      payload['paymentMethod'] = paymentMethod;
      if (paymentMethodFields != null && paymentMethodFields.isNotEmpty) {
        payload['paymentMethodFields'] = paymentMethodFields;
      }
    }
    final res = await _dio.post('/api/events/book', data: payload);
    final data = res.data as Map<String, dynamic>;
    return data['booking'] as Map<String, dynamic>;
  }

  /// GET /api/events/my-tickets — user's bookings with QR codes
  Future<List<Map<String, dynamic>>> getMyTickets() async {
    final res = await _dio.get('/api/events/my-tickets');
    final data = res.data as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['bookings'] as List);
  }

  // ─── Scanner APIs ─────────────────────────────────────────────────────────

  /// POST /api/scanner/login — scanner staff login → returns JWT + event info
  Future<Map<String, dynamic>> scannerLogin({
    required String username,
    required String password,
  }) async {
    final res = await _dio.post(
      '/api/scanner/login',
      data: {'username': username.trim(), 'password': password},
    );
    return res.data as Map<String, dynamic>;
  }

  /// POST /api/scanner/scan — verify a scanned ticket code
  Future<Map<String, dynamic>> verifyTicket({
    required String ticketCode,
    required String scannerToken,
  }) async {
    final res = await _dio.post(
      '/api/scanner/scan',
      data: {'ticket_code': ticketCode},
      options: Options(headers: {'Authorization': 'Bearer $scannerToken'}),
    );
    return res.data as Map<String, dynamic>;
  }
}

/// Static token interceptor — used when a specific token is passed (scanner login).
class _TokenInterceptor extends Interceptor {
  _TokenInterceptor(this.token);
  final String token;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
}

/// Lazy token interceptor — reads the JWT from secure storage on every request.
/// This ensures the token is always fresh without requiring an explicit init call.
class _LazyTokenInterceptor extends QueuedInterceptor {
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
