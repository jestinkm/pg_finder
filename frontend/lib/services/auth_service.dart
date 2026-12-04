import '../core/network/api_client.dart';
import '../features/auth/models/auth_request_models.dart';
import '../features/auth/models/auth_response_model.dart';
import '../features/auth/models/user_model.dart';
import '../features/auth/services/auth_api_service.dart';
import '../features/auth/services/google_auth_client.dart';
import '../features/auth/services/token_storage_service.dart';

/// Authentication service built on Dio and Flutter Secure Storage.
///
/// Handles user signup, PG owner signup, login, Google Sign-In, profile fetching, and logout.
class AuthService {
  AuthService({
    required ApiClient apiClient,
    required TokenStorageService tokenStorageService,
    AuthApiService? authApiService,
    Future<String?> Function()? googleIdTokenProvider,
    Future<void> Function()? onGoogleSignOut,
  })  : _apiClient = apiClient,
        _tokenStorageService = tokenStorageService,
        _authApiService = authApiService ?? AuthApiService(apiClient),
        _googleIdTokenProvider =
            googleIdTokenProvider ?? GoogleAuthClient.requestIdToken,
        _onGoogleSignOut = onGoogleSignOut ?? GoogleAuthClient.signOut;

  final ApiClient _apiClient;
  final TokenStorageService _tokenStorageService;
  final AuthApiService _authApiService;
  final Future<String?> Function() _googleIdTokenProvider;
  final Future<void> Function() _onGoogleSignOut;

  /// Registers a PG seeker (`POST /api/auth/register`) and stores the JWT.
  Future<AuthResponseModel> registerUser(UserRegisterRequest request) async {
    final AuthResponseModel response =
        await _authApiService.registerUser(request);
    await _persistToken(response.token);
    return response;
  }

  /// Registers a PG owner (`POST /api/auth/register-owner`) and stores the JWT.
  Future<AuthResponseModel> registerOwner(OwnerRegisterRequest request) async {
    final AuthResponseModel response =
        await _authApiService.registerOwner(request);
    await _persistToken(response.token);
    return response;
  }

  /// Authenticates an existing user or owner (`POST /api/auth/login`).
  Future<AuthResponseModel> login(LoginRequest request) async {
    final AuthResponseModel response = await _authApiService.login(request);
    await _persistToken(response.token);
    return response;
  }

  /// Signs in or registers a user via Google Sign-In (`POST /api/auth/google`),
  /// returning `null` if account selection is cancelled.
  Future<AuthResponseModel?> signInWithGoogle() async {
    final String? idToken = await _googleIdTokenProvider();
    if (idToken == null || idToken.trim().isEmpty) {
      return null;
    }

    final AuthResponseModel response =
        await _authApiService.loginWithGoogle(idToken);
    await _persistToken(response.token);
    return response;
  }

  /// Loads the currently authenticated user's profile (`GET /api/auth/me`).
  Future<UserModel> getProfile() {
    return _authApiService.getMe();
  }

  /// Updates permitted profile fields (`PUT /api/auth/me`).
  Future<UserModel> updateProfile(Map<String, dynamic> payload) {
    return _authApiService.updateProfile(payload);
  }

  /// Reads the stored JWT from secure storage.
  Future<String?> getStoredToken() {
    return _tokenStorageService.getToken();
  }

  /// Removes the stored JWT and clears the Dio Authorization header.
  Future<void> logout() => clearSession();

  /// Clears persisted token, cached Google session, and in-memory Authorization header.
  Future<void> clearSession() async {
    await _tokenStorageService.deleteToken();
    _apiClient.setAuthToken(null);
    try {
      await _onGoogleSignOut();
    } catch (_) {}
  }

  Future<void> _persistToken(String token) async {
    await _tokenStorageService.saveToken(token);
    _apiClient.setAuthToken(token);
  }
}

