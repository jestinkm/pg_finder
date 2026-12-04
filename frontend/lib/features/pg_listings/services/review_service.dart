import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/review_model.dart';

/// REST API client wrapper for PG ratings and reviews.
class ReviewService {
  ReviewService(this._apiClient);

  final ApiClient _apiClient;

  Future<PgReviewsResponse> getReviewsForPg(String pgId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.reviewsByPg(pgId),
    );

    final Map<String, dynamic> data = _extractData(response.data);
    final dynamic rawReviews = data['reviews'];
    final List<ReviewModel> reviews = rawReviews is List
        ? rawReviews
            .whereType<Map<String, dynamic>>()
            .map(ReviewModel.fromJson)
            .toList()
        : <ReviewModel>[];

    final ReviewSummary summary = ReviewSummary.fromJson(
      data['summary'] is Map<String, dynamic>
          ? data['summary'] as Map<String, dynamic>
          : null,
    );

    return PgReviewsResponse(reviews: reviews, summary: summary);
  }

  Future<ReviewMutationResult> addReview({
    required String pgId,
    required int rating,
    required String comment,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.reviewsByPg(pgId),
      data: <String, dynamic>{
        'rating': rating,
        'comment': comment.trim(),
      },
    );

    return _parseMutation(response.data);
  }

  Future<ReviewMutationResult> updateReview({
    required String reviewId,
    required int rating,
    required String comment,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.reviewById(reviewId),
      data: <String, dynamic>{
        'rating': rating,
        'comment': comment.trim(),
      },
    );

    return _parseMutation(response.data);
  }

  Future<ReviewMutationResult> deleteReview(String reviewId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.delete<Map<String, dynamic>>(
      ApiEndpoints.reviewById(reviewId),
    );

    final Map<String, dynamic> data = _extractData(response.data);
    return ReviewMutationResult(
      deletedId: data['deletedId']?.toString() ?? reviewId,
      summary: ReviewSummary.fromJson(
        data['summary'] is Map<String, dynamic>
            ? data['summary'] as Map<String, dynamic>
            : null,
      ),
    );
  }

  ReviewMutationResult _parseMutation(Map<String, dynamic>? body) {
    final Map<String, dynamic> data = _extractData(body);
    final dynamic rawReview = data['review'];
    return ReviewMutationResult(
      review: rawReview is Map<String, dynamic>
          ? ReviewModel.fromJson(rawReview)
          : null,
      summary: ReviewSummary.fromJson(
        data['summary'] is Map<String, dynamic>
            ? data['summary'] as Map<String, dynamic>
            : null,
      ),
    );
  }

  Map<String, dynamic> _extractData(Map<String, dynamic>? body) {
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const ApiException(message: 'Unexpected response format from server');
  }
}
