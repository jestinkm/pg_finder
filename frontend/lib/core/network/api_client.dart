import 'package:dio/dio.dart';

import '../config/api_endpoints.dart';
import '../config/app_config.dart';
import '../errors/api_exception.dart';

/// Reusable REST API client built on top of [Dio].
///
/// Automatically attaches the stored JWT token via an `Authorization: Bearer`
/// interceptor and triggers [onUnauthorized] when a protected endpoint rejects
/// an expired or invalid token with HTTP 401.
class ApiClient {
  ApiClient({
    Dio? dio,
    Future<String?> Function()? tokenProvider,
    Future<void> Function()? onUnauthorized,
  })  : _tokenProvider = tokenProvider,
        _onUnauthorized = onUnauthorized,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.normalizedApiBaseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: const <String, dynamic>{
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (
          RequestOptions options,
          RequestInterceptorHandler handler,
        ) async {
          if (!options.headers.containsKey('Authorization') &&
              _tokenProvider != null) {
            final String? token = await _tokenProvider!.call();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (
          DioException error,
          ErrorInterceptorHandler handler,
        ) async {
          final int? statusCode = error.response?.statusCode;
          final String path = error.requestOptions.path;
          final bool isPublicAuthEndpoint = path == ApiEndpoints.login ||
              path == ApiEndpoints.googleAuth ||
              path == ApiEndpoints.registerUser ||
              path == ApiEndpoints.registerOwner;

          if (statusCode == 401 &&
              !isPublicAuthEndpoint &&
              _onUnauthorized != null) {
            await _onUnauthorized!.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  Future<String?> Function()? _tokenProvider;
  Future<void> Function()? _onUnauthorized;

  Dio get client => _dio;

  /// Registers callbacks used by the Dio interceptor for token attachment
  /// and automatic expired/invalid-session handling.
  void configureAuthCallbacks({
    Future<String?> Function()? tokenProvider,
    Future<void> Function()? onUnauthorized,
  }) {
    if (tokenProvider != null) {
      _tokenProvider = tokenProvider;
    }
    if (onUnauthorized != null) {
      _onUnauthorized = onUnauthorized;
    }
  }

  /// Sets or clears the Bearer JWT authorization header for authenticated calls.
  void setAuthToken(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _send(
      () => _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      ),
    );
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _send(
      () => _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      ),
    );
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _send(
      () => _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      ),
    );
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _send(
      () => _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      ),
    );
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _send(
      () => _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      ),
    );
  }

  Future<Response<T>> _send<T>(Future<Response<T>> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
  }

  ApiException _mapDioException(DioException error) {
    final int? statusCode = error.response?.statusCode;
    final dynamic responseData = error.response?.data;

    String message = 'Unexpected network error occurred';
    if (responseData is Map<String, dynamic> &&
        responseData['message'] is String) {
      message = responseData['message'] as String;
    } else if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      message = 'Request timed out. Please check your connection.';
    } else if (error.type == DioExceptionType.connectionError) {
      message = 'Unable to reach the server.';
    } else if (error.message != null) {
      message = error.message!;
    }

    return ApiException(
      message: message,
      statusCode: statusCode,
      details: responseData,
    );
  }
}
