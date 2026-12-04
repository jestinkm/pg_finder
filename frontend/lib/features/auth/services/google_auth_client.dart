import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';

/// Verified Google account selection output returned prior to backend sign-in
/// or form-backed registration.
class GoogleAccountAuthResult {
  const GoogleAccountAuthResult({
    required this.idToken,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String idToken;
  final String email;
  final String? displayName;
  final String? photoUrl;
}

/// Handles Google Sign-In account selection and ID token retrieval via
/// `google_sign_in` v7 without exposing platform details to UI layers.
class GoogleAuthClient {
  GoogleAuthClient._();

  static Future<void>? _initializeFuture;
  static bool _isInitialized = false;

  static Future<void> _ensureInitialized() async {
    if (_isInitialized) return;

    _initializeFuture ??= GoogleSignIn.instance.initialize(
      serverClientId: AppConfig.googleServerClientId.isNotEmpty
          ? AppConfig.googleServerClientId
          : null,
    );

    try {
      await _initializeFuture;
      _isInitialized = true;
    } catch (error) {
      _initializeFuture = null;
      rethrow;
    }
  }

  /// Opens the interactive Google account selector and returns identity claims
  /// plus a fresh ID token, or `null` if the user dismissed account selection.
  static Future<GoogleAccountAuthResult?> requestAccountAuth() async {
    if (kIsWeb) {
      throw const ApiException(
        message: 'Google Sign-In is only supported on Android/iOS mobile apps.',
      );
    }

    try {
      await _ensureInitialized();

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const ApiException(
          message: 'Interactive Google Sign-In is not supported on this device.',
        );
      }

      // `authenticate()` uses Android Credential Manager's explicit button flow
      // (`GetSignInWithGoogleOption`), which already shows the account chooser
      // without calling `clearCredentialState()` (`signOut()`) on every tap.
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw const ApiException(
          message:
              'Unable to retrieve Google ID token. Verify Firebase SHA-1 and OAuth setup.',
        );
      }
      return GoogleAccountAuthResult(
        idToken: idToken,
        email: account.email,
        displayName: account.displayName,
        photoUrl: account.photoUrl,
      );
    } on ApiException {
      rethrow;
    } on GoogleSignInException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[GoogleAuthClient] GoogleSignInException: code=${error.code}, '
          'description=${error.description}, details=${error.details}',
        );
      }
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw ApiException(message: _mapGoogleError(error));
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[GoogleAuthClient] Unexpected Google Sign-In error: $error');
      }
      throw const ApiException(
        message: 'Google Sign-In failed. Please try again.',
      );
    }
  }

  /// Convenience wrapper returning only the Google ID token, or `null` on cancel.
  static Future<String?> requestIdToken() async {
    final GoogleAccountAuthResult? result = await requestAccountAuth();
    return result?.idToken;
  }

  /// Clears the cached Google Sign-In session on logout.
  static Future<void> signOut() async {
    if (kIsWeb || !_isInitialized) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  static String _mapGoogleError(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Sign-In configuration error. Verify SHA-1 fingerprints and google-services.json.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google account selector is currently unavailable on this device.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Selected Google account does not match the active session.';
      case GoogleSignInExceptionCode.canceled:
      case GoogleSignInExceptionCode.interrupted:
        return 'Google Sign-In was cancelled.';
      case GoogleSignInExceptionCode.unknownError:
        final String? desc = error.description?.trim();
        final String normalized = (desc ?? '').toLowerCase();
        if (normalized.contains('developer console') ||
            normalized.contains('28444') ||
            normalized.contains('caller not configured') ||
            normalized.contains('sha-1') ||
            normalized.contains('configuration')) {
          return 'Google Sign-In configuration error. Add this build\'s SHA-1 fingerprint in Firebase Console and update google-services.json.';
        }
        if (normalized.contains('no credential available')) {
          return 'No Google account credential is available. Verify a Google account is signed in on this device and SHA-1 is registered in Firebase Console.';
        }
        if (desc != null && desc.isNotEmpty) {
          return 'Google Sign-In failed: $desc';
        }
        return 'Unable to complete Google Sign-In right now.';
    }
  }
}
