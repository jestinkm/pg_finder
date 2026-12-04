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

