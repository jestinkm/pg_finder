import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/auth_request_models.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';

/// Communicates with the Node.js Express authentication REST API.
class AuthApiService {
  AuthApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthResponseModel> registerUser(UserRegisterRequest request) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.registerUser,
      data: request.toJson(),
    );

    return _parseAuthResponse(response.data);
  }

  Future<AuthResponseModel> registerOwner(OwnerRegisterRequest request) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.registerOwner,
      data: request.toJson(),
    );

    return _parseAuthResponse(response.data);
  }

  Future<AuthResponseModel> login(LoginRequest request) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.login,
      data: request.toJson(),
    );

    return _parseAuthResponse(response.data);
  }

  Future<AuthResponseModel> loginWithGoogle(String idToken) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.googleAuth,
      data: <String, dynamic>{'idToken': idToken},
    );

    return _parseAuthResponse(response.data);
  }

  Future<GoogleLoginResult> authenticateWithGoogle(
    String idToken, {
    bool requireExisting = false,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.googleAuth,
      data: <String, dynamic>{
        'idToken': idToken,
        if (requireExisting) 'requireExisting': true,
      },
    );

    final Map<String, dynamic>? body = response.data;
    if (body == null) {
      throw const ApiException(message: 'Empty response from server');
    }

    final Map<String, dynamic> payload = body['data'] is Map<String, dynamic>
        ? body['data'] as Map<String, dynamic>
        : body;

    if (payload['registrationRequired'] == true) {
      final Map<String, dynamic> profile =
          payload['googleProfile'] is Map<String, dynamic>
              ? payload['googleProfile'] as Map<String, dynamic>
              : const <String, dynamic>{};
      return GoogleLoginResult.needsRegistration(
        GoogleSignUpPrefill(
          idToken: idToken,
          email: (profile['email'] ?? '').toString(),
          name: profile['name']?.toString(),
          photoUrl: profile['picture']?.toString(),
        ),
      );
    }

    return GoogleLoginResult.authenticated(_parseAuthResponse(body));
  }

  Future<UserModel> getMe() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.me);

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['user'] is Map<String, dynamic>) {
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    }

    throw const ApiException(
      message: 'Unexpected profile response from server',
    );
  }

  Future<UserModel> updateProfile(Map<String, dynamic> payload) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.me,
      data: payload,
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['user'] is Map<String, dynamic>) {
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    }

    throw const ApiException(
      message: 'Unexpected profile update response from server',
    );
  }

  AuthResponseModel _parseAuthResponse(Map<String, dynamic>? body) {
    if (body == null) {
      throw const ApiException(message: 'Empty response from server');
    }
    return AuthResponseModel.fromJson(body);
  }
}

