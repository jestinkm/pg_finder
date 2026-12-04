import 'user_model.dart';

class LoginRequest {
  const LoginRequest({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'email': email.trim(),
      'password': password,
    };
  }
}

class UserRegisterRequest {
  const UserRegisterRequest({
    required this.name,
    required this.email,
    this.password,
    this.googleIdToken,
    required this.phone,
    this.dateOfBirth,
    this.address,
    this.gender,
    this.occupation,
    this.educationDetails,
    this.employmentDetails,
  });

  final String name;
  final DateTime? dateOfBirth;
  final String email;
  final String? password;
  final String? googleIdToken;
  final String? address;
  final String phone;
  final String? gender;
  final String? occupation;
  final EducationDetails? educationDetails;
  final EmploymentDetails? employmentDetails;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name.trim(),
      if (dateOfBirth != null)
        'dateOfBirth': dateOfBirth!.toIso8601String().split('T').first,
      'email': email.trim(),
      if (password != null && password!.isNotEmpty) 'password': password,
      if (googleIdToken != null && googleIdToken!.trim().isNotEmpty)
        'googleIdToken': googleIdToken!.trim(),
      if (address != null && address!.trim().isNotEmpty)
        'address': address!.trim(),
      'phone': phone.trim(),
      if (gender != null && gender!.isNotEmpty) 'gender': gender,
      if (occupation != null && occupation!.isNotEmpty) 'occupation': occupation,
      if (occupation == 'studying' && educationDetails != null)
        'educationDetails': educationDetails!.toJson(),
      if (occupation == 'employee' && employmentDetails != null)
        'employmentDetails': employmentDetails!.toJson(),
    };
  }
}

class OwnerRegisterRequest {
  const OwnerRegisterRequest({
    required this.name,
    required this.email,
    this.password,
    this.googleIdToken,
    required this.phone,
    this.address,
  });

  final String name;
  final String email;
  final String? password;
  final String? googleIdToken;
  final String phone;
  final String? address;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      if (password != null && password!.isNotEmpty) 'password': password,
      if (googleIdToken != null && googleIdToken!.trim().isNotEmpty)
        'googleIdToken': googleIdToken!.trim(),
      'phone': phone.trim(),
      if (address != null && address!.trim().isNotEmpty)
        'address': address!.trim(),
    };
  }
}

