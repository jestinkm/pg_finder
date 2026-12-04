import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/auth_request_models.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';
import '../services/auth_api_service.dart';
import '../services/auth_service.dart';
import '../services/token_storage_service.dart';

/// Holds authentication state and orchestrates auth API calls + JWT storage.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required ApiClient apiClient,
    AuthService? authService,
    AuthApiService? authApiService,
    TokenStorageService? tokenStorageService,
    Future<void> Function()? onBeforeLogout,
  })  : _apiClient = apiClient,
        _onBeforeLogout = onBeforeLogout,
        _authService = authService ??
            AuthService(
              apiClient: apiClient,
              tokenStorageService:
                  tokenStorageService ?? TokenStorageService(),
              authApiService: authApiService,
            ) {
    _apiClient.configureAuthCallbacks(
      tokenProvider: _authService.getStoredToken,
      onUnauthorized: handleUnauthorized,
    );
  }

  final ApiClient _apiClient;
  final AuthService _authService;
  final Future<void> Function()? _onBeforeLogout;

  UserModel? _user;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isRefreshingProfile = false;
  bool _isUpdatingProfile = false;
  bool _isSessionChecked = false;
  String? _errorMessage;
  String? _sessionNotice;
  Map<String, String> _fieldErrors = const <String, String>{};

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isGoogleLoading => _isGoogleLoading;
  bool get isRefreshingProfile => _isRefreshingProfile;
  bool get isUpdatingProfile => _isUpdatingProfile;
  bool get isSessionChecked => _isSessionChecked;
  bool get isAuthenticated => _user != null;
  String? get errorMessage => _errorMessage;
  String? get sessionNotice => _sessionNotice;
  Map<String, String> get fieldErrors => _fieldErrors;

  String? fieldError(String field) => _fieldErrors[field];

  void clearErrors() {
    if (_errorMessage != null || _fieldErrors.isNotEmpty) {
      _errorMessage = null;
      _fieldErrors = const <String, String>{};
      notifyListeners();
    }
  }

  void clearSessionNotice() {
    if (_sessionNotice != null) {
      _sessionNotice = null;
      notifyListeners();
    }
  }

  /// Checks secure storage for an existing JWT and validates it via `/api/auth/me`.
  Future<void> tryRestoreSession() async {
    if (_isSessionChecked) return;

    try {
      final String? token = await _authService.getStoredToken();
      if (token != null && token.isNotEmpty) {
        _apiClient.setAuthToken(token);
        _user = await _authService.getProfile();
      }
    } on ApiException catch (error) {
      await _authService.clearSession();
      _user = null;
      if (error.statusCode == 401) {
        _sessionNotice = 'Your session has expired. Please login again.';
      }
    } catch (_) {
      await _authService.clearSession();
      _user = null;
    } finally {
      _isSessionChecked = true;
      notifyListeners();
    }
  }

  /// Fetches the latest authenticated profile from `GET /api/auth/me`.
  Future<bool> refreshProfile() async {
    _isRefreshingProfile = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _user = await _authService.getProfile();
      return true;
    } on ApiException catch (error) {
      if (error.statusCode != 401) {
        _errorMessage = error.message;
      }
      return false;
    } catch (_) {
      _errorMessage = 'Unable to refresh profile. Please try again.';
      return false;
    } finally {
      _isRefreshingProfile = false;
      notifyListeners();
    }
  }

  /// Saves permitted profile edits via `PUT /api/auth/me`.
  Future<bool> updateProfile(Map<String, dynamic> payload) async {
    if (_isUpdatingProfile) return false;

    _isUpdatingProfile = true;
    _errorMessage = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      _user = await _authService.updateProfile(payload);
      return true;
    } on ApiException catch (error) {
      if (error.statusCode != 401) {
        _errorMessage = error.message;
        _fieldErrors = error.fieldErrors;
      }
      return false;
    } catch (_) {
      _errorMessage = 'Unable to update profile. Please try again.';
      return false;
    } finally {
      _isUpdatingProfile = false;
      notifyListeners();
    }
  }

  /// Clears stored credentials when a protected API returns HTTP 401.
  Future<void> handleUnauthorized() async {
    await _authService.clearSession();
    _user = null;
    _errorMessage = null;
    _fieldErrors = const <String, String>{};
    _sessionNotice = 'Your session expired or is invalid. Please login again.';
    notifyListeners();
  }

  Future<bool> login(LoginRequest request) {
    return _authenticate(() => _authService.login(request));
  }

  Future<bool> registerUser(UserRegisterRequest request) {
    return _authenticate(() => _authService.registerUser(request));
  }

  Future<bool> registerOwner(OwnerRegisterRequest request) {
    return _authenticate(() => _authService.registerOwner(request));
  }

  Future<bool> signInWithGoogle() async {
    final GoogleLoginResult? result =
        await signInWithGoogleWithFlow(requireExisting: false);
    return result?.auth != null;
  }

  Future<GoogleLoginResult?> signInWithGoogleWithFlow({
    bool requireExisting = true,
  }) async {
    if (_isLoading || _isGoogleLoading) return null;

    _isLoading = true;
    _isGoogleLoading = true;
    _errorMessage = null;
    _sessionNotice = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final GoogleLoginResult? result = await _authService.signInWithGoogleFlow(
        requireExisting: requireExisting,
      );
      if (result == null) {
        return null;
      }
      if (result.auth != null) {
        _user = result.auth!.user;
      }
      return result;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return null;
    } catch (_) {
      _errorMessage = 'Google Sign-In failed. Please try again.';
      return null;
    } finally {
      _isLoading = false;
      _isGoogleLoading = false;
      notifyListeners();
    }
  }

  Future<GoogleSignUpPrefill?> selectGoogleAccountForSignUp() async {
    if (_isLoading || _isGoogleLoading) return null;

    _isGoogleLoading = true;
    _errorMessage = null;
    _sessionNotice = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      return await _authService.selectGoogleAccountForSignUp();
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return null;
    } catch (_) {
      _errorMessage = 'Google Sign-In failed. Please try again.';
      return null;
    } finally {
      _isGoogleLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (_onBeforeLogout != null) {
      try {
        await _onBeforeLogout();
      } catch (_) {}
    }
    await _authService.logout();
    _user = null;
    _errorMessage = null;
    _sessionNotice = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();
  }

  Future<bool> _authenticate(
    Future<AuthResponseModel> Function() action,
  ) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _sessionNotice = null;
    _fieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final AuthResponseModel response = await action();
      _user = response.user;
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return false;
    } catch (_) {
      _errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
