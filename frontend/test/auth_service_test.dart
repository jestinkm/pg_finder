import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/app.dart';
import 'package:pg_finderr/core/config/app_config.dart';
import 'package:pg_finderr/core/constants/user_role.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/auth/models/auth_request_models.dart';
import 'package:pg_finderr/features/auth/models/auth_response_model.dart';
import 'package:pg_finderr/features/auth/models/user_model.dart';
import 'package:pg_finderr/features/auth/providers/auth_provider.dart';
import 'package:pg_finderr/services/auth_service.dart';
import 'package:pg_finderr/features/auth/services/token_storage_service.dart';

class _InMemoryTokenStorage extends TokenStorageService {
  String? token;

  @override
  Future<void> saveToken(String value) async {
    token = value;
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    token = null;
  }
}

typedef _RequestHandler = ResponseBody Function(RequestOptions options);

class _MockDioAdapter implements HttpClientAdapter {
  _MockDioAdapter(this._handler);

  final _RequestHandler _handler;
  final List<RequestOptions> recordedRequests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  test('AppConfig uses production base URL and normalizes /api suffix', () {
    expect(
      AppConfig.normalizedApiBaseUrl,
      'https://pg-finder-api-prod.onrender.com/api',
    );
    expect(
      AppConfig.normalizeApiUrl('https://pg-finder-api-prod.onrender.com'),
      'https://pg-finder-api-prod.onrender.com/api',
    );
    expect(
      AppConfig.normalizeApiUrl('https://pg-finder-api-prod.onrender.com/api/'),
      'https://pg-finder-api-prod.onrender.com/api',
    );
  });

  test('AuthService attaches Bearer JWT and handles expired 401 token', () async {
    final _InMemoryTokenStorage storage = _InMemoryTokenStorage();
    bool expireProfile = false;

    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    final _MockDioAdapter adapter = _MockDioAdapter((RequestOptions options) {
      if (options.path == '/auth/register') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 201,
          'data': <String, dynamic>{
            'token': 'jwt_user_token_123',
            'user': <String, dynamic>{
              '_id': 'u1',
              'name': 'Rohan Verma',
              'email': 'rohan@example.com',
              'phone': '9876543210',
              'role': 'user',
            },
          },
        }, 201);
      }

      if (options.path == '/auth/me') {
        if (expireProfile) {
          return _jsonResponse(<String, dynamic>{
            'success': false,
            'statusCode': 401,
            'message': 'Authentication token has expired',
          }, 401);
        }
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'user': <String, dynamic>{
              '_id': 'u1',
              'name': 'Rohan Verma',
              'email': 'rohan@example.com',
              'phone': '9876543210',
              'role': 'user',
            },
          },
        }, 200);
      }

      if (options.path == '/pgs/my-listings') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': <Map<String, dynamic>>[],
            'stats': <String, dynamic>{
              'totalListings': 0,
              'activeListings': 0,
              'totalFavourites': 0,
            },
          },
        }, 200);
      }
      return _jsonResponse(<String, dynamic>{'message': 'Not found'}, 404);
    });
    dio.httpClientAdapter = adapter;

    final ApiClient apiClient = ApiClient(dio: dio);
    final AuthService authService = AuthService(
      apiClient: apiClient,
      tokenStorageService: storage,
    );
    final AuthProvider authProvider = AuthProvider(
      apiClient: apiClient,
      authService: authService,
    );

    // Register user via AuthProvider -> stores token
    final bool registered = await authProvider.registerUser(
      const UserRegisterRequest(
        name: 'Rohan Verma',
        email: 'rohan@example.com',
        password: 'User@1234',
        phone: '9876543210',
      ),
    );
    expect(registered, isTrue);
    expect(storage.token, 'jwt_user_token_123');
    expect(authProvider.user?.role, UserRole.user);

    // Clear manual header to verify interceptor injects stored token from storage
    apiClient.setAuthToken(null);
    final bool refreshed = await authProvider.refreshProfile();
    expect(refreshed, isTrue);

    final RequestOptions meRequest = adapter.recordedRequests.last;
    expect(meRequest.headers['Authorization'], 'Bearer jwt_user_token_123');

    // Simulate expired JWT (401) -> clears token and logs out
    expireProfile = true;
    final bool expiredRefresh = await authProvider.refreshProfile();
    expect(expiredRefresh, isFalse);
    expect(storage.token, isNull);
    expect(authProvider.isAuthenticated, isFalse);
    expect(authProvider.sessionNotice, isNotNull);

    // Explicit logout via AuthService clears token cleanly
    await storage.saveToken('temp_token');
    await authService.logout();
    expect(storage.token, isNull);
  });

  test('AuthService login & registerOwner map roles and API validation errors',
      () async {
    final _InMemoryTokenStorage storage = _InMemoryTokenStorage();
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockDioAdapter((RequestOptions options) {
      if (options.path == '/auth/register-owner') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 201,
          'data': <String, dynamic>{
            'token': 'jwt_owner_token_456',
            'user': <String, dynamic>{
              '_id': 'o1',
              'name': 'Suresh Nair',
              'email': 'suresh@example.com',
              'phone': '8765432109',
              'role': 'owner',
            },
          },
        }, 201);
      }

      if (options.path == '/auth/login') {
        final dynamic data = options.data;
        if (data is Map<String, dynamic> && data['password'] == 'Wrong@123') {
          return _jsonResponse(<String, dynamic>{
            'success': false,
            'statusCode': 401,
            'message': 'Invalid email or password',
            'errors': <Map<String, String>>[
              <String, String>{
                'field': 'password',
                'message': 'Invalid credentials',
              },
            ],
          }, 401);
        }
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'token': 'jwt_login_token',
            'user': <String, dynamic>{
              '_id': 'o1',
              'name': 'Suresh Nair',
              'email': 'suresh@example.com',
              'phone': '8765432109',
              'role': 'owner',
            },
          },
        }, 200);
      }

      if (options.path == '/pgs/my-listings') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': <Map<String, dynamic>>[],
            'stats': <String, dynamic>{
              'totalListings': 0,
              'activeListings': 0,
              'totalFavourites': 0,
            },
          },
        }, 200);
      }
      return _jsonResponse(<String, dynamic>{'message': 'Not found'}, 404);
    });

    final ApiClient apiClient = ApiClient(dio: dio);
    final AuthService authService = AuthService(
      apiClient: apiClient,
      tokenStorageService: storage,
    );
    final AuthProvider provider = AuthProvider(
      apiClient: apiClient,
      authService: authService,
    );

    final AuthResponseModel ownerRes = await authService.registerOwner(
      const OwnerRegisterRequest(
        name: 'Suresh Nair',
        email: 'suresh@example.com',
        password: 'Owner@1234',
        phone: '8765432109',
      ),
    );
    expect(ownerRes.user.role, UserRole.owner);
    expect(storage.token, 'jwt_owner_token_456');

    final bool failedLogin = await provider.login(
      const LoginRequest(email: 'suresh@example.com', password: 'Wrong@123'),
    );
    expect(failedLogin, isFalse);
    expect(provider.errorMessage, 'Invalid email or password');
    expect(provider.fieldError('password'), 'Invalid credentials');
  });

  testWidgets('Owner login navigates to Owner Dashboard and shows profile',
      (WidgetTester tester) async {
    final _InMemoryTokenStorage storage = _InMemoryTokenStorage();
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockDioAdapter((RequestOptions options) {
      if (options.path == '/auth/login') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'token': 'jwt_owner_login',
            'user': <String, dynamic>{
              '_id': 'o1',
              'name': 'Suresh Nair',
              'email': 'suresh@example.com',
              'phone': '8765432109',
              'address': 'Indiranagar, Bengaluru',
              'role': 'owner',
            },
          },
        }, 200);
      }
      if (options.path == '/pgs/my-listings') {
        return _jsonResponse(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': <Map<String, dynamic>>[],
            'stats': <String, dynamic>{
              'totalListings': 0,
              'activeListings': 0,
              'totalFavourites': 0,
            },
          },
        }, 200);
      }
      return _jsonResponse(<String, dynamic>{'message': 'Not found'}, 404);
    });

    final ApiClient apiClient = ApiClient(dio: dio);
    await tester.pumpWidget(
      PgFinderApp(
        apiClient: apiClient,
        tokenStorageService: storage,
      ),
    );

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'suresh@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Owner@1234',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Owner Dashboard'), findsOneWidget);
    expect(find.text('Welcome, Suresh Nair'), findsOneWidget);
    expect(storage.token, 'jwt_owner_login');
    expect(UserModel, isNotNull);
  });
}

