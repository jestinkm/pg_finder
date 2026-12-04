import 'package:equatable/equatable.dart';

import '../../../core/constants/user_role.dart';

class EducationDetails extends Equatable {
  const EducationDetails({
    this.institutionName,
    this.course,
    this.yearOfStudy,
  });

  final String? institutionName;
  final String? course;
  final String? yearOfStudy;

  factory EducationDetails.fromJson(Map<String, dynamic> json) {
    return EducationDetails(
      institutionName: json['institutionName'] as String?,
      course: json['course'] as String?,
      yearOfStudy: json['yearOfStudy'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (institutionName != null && institutionName!.isNotEmpty)
        'institutionName': institutionName,
      if (course != null && course!.isNotEmpty) 'course': course,
      if (yearOfStudy != null && yearOfStudy!.isNotEmpty)
        'yearOfStudy': yearOfStudy,
    };
  }

  @override
  List<Object?> get props => <Object?>[institutionName, course, yearOfStudy];
}

class EmploymentDetails extends Equatable {
  const EmploymentDetails({
    this.experience,
    this.companyName,
  });

  final double? experience;
  final String? companyName;

  factory EmploymentDetails.fromJson(Map<String, dynamic> json) {
    final dynamic rawExp = json['experience'];
    return EmploymentDetails(
      experience: rawExp is num ? rawExp.toDouble() : null,
      companyName: json['companyName'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (experience != null) 'experience': experience,
      if (companyName != null && companyName!.isNotEmpty)
        'companyName': companyName,
    };
  }

  @override
  List<Object?> get props => <Object?>[experience, companyName];
}

class UserModel extends Equatable {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.dateOfBirth,
    this.address,
    this.gender,
    this.occupation,
    this.educationDetails,
    this.employmentDetails,
    this.authProvider,
    this.profilePicture,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final DateTime? dateOfBirth;
  final String? address;
  final String? gender;
  final String? occupation;
  final EducationDetails? educationDetails;
  final EmploymentDetails? employmentDetails;
  final String? authProvider;
  final String? profilePicture;

  /// Returns `true` when an authenticated Google or legacy account still lacks
  /// mandatory phone or Google profile address details before accessing home.
  bool get isProfileIncomplete =>
      phone.trim().isEmpty ||
      (authProvider == 'google' && (address ?? '').trim().isEmpty);

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawEdu = json['educationDetails'];
    final dynamic rawEmp = json['employmentDetails'];
    final dynamic rawDob = json['dateOfBirth'];

    final dynamic rawRole = json['role'];
    if (rawRole is! String || rawRole.isEmpty) {
      throw const FormatException('Missing user role in API response');
    }

    return UserModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      role: UserRole.fromApiValue(rawRole),
      dateOfBirth: rawDob is String ? DateTime.tryParse(rawDob) : null,
      address: json['address'] as String?,
      gender: json['gender'] as String?,
      occupation: json['occupation'] as String?,
      educationDetails: rawEdu is Map<String, dynamic>
          ? EducationDetails.fromJson(rawEdu)
          : null,
      employmentDetails: rawEmp is Map<String, dynamic>
          ? EmploymentDetails.fromJson(rawEmp)
          : null,
      authProvider: json['authProvider'] as String?,
      profilePicture: json['profilePicture'] as String?,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        email,
        phone,
        role,
        dateOfBirth,
        address,
        gender,
        occupation,
        educationDetails,
        employmentDetails,
        authProvider,
        profilePicture,
      ];
}

