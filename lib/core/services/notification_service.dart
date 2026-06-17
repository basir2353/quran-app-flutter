import 'package:dio/dio.dart';
import '../../../core/network/auth_api_config.dart';
import '../../../features/auth/data/auth_storage.dart';

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      type: json['type'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      isRead: json['isRead'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class NotificationService {
  NotificationService({AuthStorage? storage})
    : _storage = storage ?? AuthStorage() {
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
  }

  final AuthStorage _storage;
  late final Dio _dio;

  Future<Map<String, String>> _authHeaders() async {
    final token = await _storage.getToken();
    if (token == null) return {};
    return {'Authorization': 'Bearer $token'};
  }

  /// Fetch all notifications for the current user
  Future<({List<AppNotification> notifications, int unreadCount})>
  fetchNotifications() async {
    final headers = await _authHeaders();
    final response = await _dio.get(
      '/api/notifications',
      options: Options(headers: headers),
    );
    final data = response.data as Map<String, dynamic>;
    final list = (data['notifications'] as List)
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
    return (notifications: list, unreadCount: data['unreadCount'] as int);
  }

  /// Mark a single notification as read
  Future<void> markAsRead(String notificationId) async {
    final headers = await _authHeaders();
    await _dio.patch(
      '/api/notifications/$notificationId/read',
      options: Options(headers: headers),
    );
  }

  /// Mark all notifications as read
  Future<void> markAllRead() async {
    final headers = await _authHeaders();
    await _dio.patch(
      '/api/notifications/read-all',
      options: Options(headers: headers),
    );
  }
}
