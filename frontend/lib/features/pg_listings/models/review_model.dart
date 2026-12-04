import 'package:equatable/equatable.dart';

class ReviewAuthor extends Equatable {
  const ReviewAuthor({
    required this.id,
    required this.name,
    this.role,
    this.profilePicture,
  });

  final String id;
  final String name;
  final String? role;
  final String? profilePicture;

  factory ReviewAuthor.fromDynamic(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return ReviewAuthor(
        id: (raw['_id'] ?? raw['id'] ?? '').toString(),
        name: (raw['name'] ?? 'Anonymous User').toString(),
        role: raw['role'] as String?,
        profilePicture: raw['profilePicture'] as String?,
      );
    }
    return ReviewAuthor(
      id: raw?.toString() ?? '',
      name: 'PG Finder User',
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, role, profilePicture];
}

class ReviewModel extends Equatable {
  const ReviewModel({
    required this.id,
    required this.pgId,
    required this.user,
    required this.rating,
    required this.comment,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String pgId;
  final ReviewAuthor user;
  final int rating;
  final String comment;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isEdited {
    if (createdAt == null || updatedAt == null) return false;
    return updatedAt!.difference(createdAt!).inSeconds.abs() >= 2;
  }

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      pgId: (json['pg'] ?? '').toString(),
      user: ReviewAuthor.fromDynamic(json['user']),
      rating: ((json['rating'] as num?)?.round() ?? 1).clamp(1, 5),
      comment: (json['comment'] ?? '').toString(),
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] is String
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        pgId,
        user,
        rating,
        comment,
        createdAt,
        updatedAt,
      ];
}

class ReviewSummary extends Equatable {
  const ReviewSummary({
    required this.averageRating,
    required this.totalReviews,
  });

  final double averageRating;
  final int totalReviews;

  factory ReviewSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const ReviewSummary(averageRating: 0, totalReviews: 0);
    }
    return ReviewSummary(
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => <Object?>[averageRating, totalReviews];
}

class PgReviewsResponse {
  const PgReviewsResponse({
    required this.reviews,
    required this.summary,
  });

  final List<ReviewModel> reviews;
  final ReviewSummary summary;
}

class ReviewMutationResult {
  const ReviewMutationResult({
    this.review,
    required this.summary,
    this.deletedId,
  });

  final ReviewModel? review;
  final ReviewSummary summary;
  final String? deletedId;
}
