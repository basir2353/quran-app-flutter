import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import 'api_config.dart';
import 'auth_api_config.dart';
import 'dio_error_message.dart';

/// Singleton Dio client for API calls
class DioClient {
  static DioClient? _instance;
  late final Dio _dio;

  DioClient._() {
    _dio = _createDio();
  }

  factory DioClient() {
    _instance ??= DioClient._();
    return _instance!;
  }

  Dio get dio => _dio;

  Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: AuthApiConfig.baseUrl,
        connectTimeout: const Duration(milliseconds: ApiConfig.connectTimeout),
        receiveTimeout: const Duration(milliseconds: ApiConfig.receiveTimeout),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add interceptors
    dio.interceptors.addAll([
      _ErrorInterceptor(),
      if (kDebugMode)
        PrettyDioLogger(
          requestHeader: true,
          requestBody: true,
          responseHeader: false,
          responseBody: true,
          error: true,
          compact: true,
        ),
    ]);

    return dio;
  }
}

/// Error interceptor for handling API errors
class _ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Log the error
    debugPrint('[API Error] ${err.type}: ${err.message}');

    // Transform error for better handling
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        const timeoutMsg =
            'Connection timeout. Please check your internet connection.';
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: timeoutMsg,
            message: timeoutMsg,
            type: err.type,
          ),
        );
        break;
      case DioExceptionType.connectionError:
        const connMsg = 'Unable to connect to server. Please try again later.';
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: connMsg,
            message: connMsg,
            type: err.type,
          ),
        );
        break;
      case DioExceptionType.badResponse:
        final message = dioErrorMessage(err);
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            response: err.response,
            error: message,
            message: message,
            type: err.type,
          ),
        );
        break;
      default:
        handler.next(err);
    }
  }
}
