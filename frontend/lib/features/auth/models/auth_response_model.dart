import 'user_model.dart';

class AuthResponseModel {
  const AuthResponseModel({
    required this.token,
    required this.user,
  });

  final String token;
  final UserModel user;

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> payload =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;

    return AuthResponseModel(
      token: (payload['token'] ?? '').toString(),
      user: UserModel.fromJson(
        payload['user'] as Map<String, dynamic>,
      ),
    );
  }
}

/// Verified Google profile claims carried into registration screens.
class GoogleSignUpPrefill {
  const GoogleSignUpPrefill({
    required this.idToken,
    required this.email,
    this.name,
    this.photoUrl,
  });

  final String idToken;
  final String email;
  final String? name;
  final String? photoUrl;
}

/// Outcome returned when verifying Google credentials during login.
class GoogleLoginResult {
  const GoogleLoginResult.authenticated(this.auth)
      : registrationRequired = false,
        prefill = null;

  const GoogleLoginResult.needsRegistration(this.prefill)
      : auth = null,
        registrationRequired = true;

  final AuthResponseModel? auth;
  final bool registrationRequired;
  final GoogleSignUpPrefill? prefill;
}

