import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/pg_filter_model.dart';
import '../models/pg_model.dart';
import '../models/pg_upsert_request.dart';
import '../models/recommendation_model.dart';

class PgListResult {
  const PgListResult({
    required this.pgs,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  final List<PgModel> pgs;
  final int total;
  final int page;
  final int totalPages;
}

class OwnerListingsResult {
  const OwnerListingsResult({
    required this.pgs,
    required this.totalListings,
    required this.activeListings,
    required this.inactiveListings,
    required this.totalFavourites,
  });

  final List<PgModel> pgs;
  final int totalListings;
  final int activeListings;
  final int inactiveListings;
  final int totalFavourites;
}

/// REST API client wrapper for PG listings (seeker & owner operations).
class PgService {
  PgService(this._apiClient);

  final ApiClient _apiClient;

  ApiClient get apiClient => _apiClient;

  Future<PgListResult> getAllPgs({
    PgFilter filter = const PgFilter(),
    int page = 1,
    int limit = 20,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.pgs,
      queryParameters: filter.toQueryParameters(page: page, limit: limit),
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Invalid PG list response from server');
    }

    final List<dynamic> rawPgs = (data['pgs'] as List<dynamic>?) ?? <dynamic>[];
    final Map<String, dynamic> pagination =
        (data['pagination'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    return PgListResult(
      pgs: rawPgs
          .whereType<Map<String, dynamic>>()
          .map(PgModel.fromJson)
          .toList(),
      total: (pagination['total'] as num?)?.toInt() ?? rawPgs.length,
      page: (pagination['page'] as num?)?.toInt() ?? page,
      totalPages: (pagination['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  Future<List<PgModel>> getNearbyPgs({
    required double latitude,
    required double longitude,
    double radiusKm = 15,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.nearbyPgs,
      queryParameters: <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'radiusKm': radiusKm,
      },
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Invalid nearby PGs response from server',
      );
    }

    final List<dynamic> rawPgs = (data['pgs'] as List<dynamic>?) ?? <dynamic>[];
    return rawPgs
        .whereType<Map<String, dynamic>>()
        .map(PgModel.fromJson)
        .toList();
  }

  Future<PgModel> getPgById(String id) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.pgById(id));

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['pg'] is Map<String, dynamic>) {
      return PgModel.fromJson(data['pg'] as Map<String, dynamic>);
    }

    throw const ApiException(message: 'Invalid PG details response from server');
  }

  Future<OwnerListingsResult> getMyListings() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.myListings);

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Invalid owner listings response from server',
      );
    }

    final List<dynamic> rawPgs = (data['pgs'] as List<dynamic>?) ?? <dynamic>[];
    final Map<String, dynamic> stats =
        (data['stats'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    final List<PgModel> pgs = rawPgs
        .whereType<Map<String, dynamic>>()
        .map(PgModel.fromJson)
        .toList();

    final int total = (stats['totalListings'] as num?)?.toInt() ?? pgs.length;
    final int active = (stats['activeListings'] as num?)?.toInt() ??
        pgs.where((PgModel p) => p.isActive).length;
    final int inactive =
        (stats['inactiveListings'] as num?)?.toInt() ?? (total - active);

    return OwnerListingsResult(
      pgs: pgs,
      totalListings: total,
      activeListings: active,
      inactiveListings: inactive < 0 ? 0 : inactive,
      totalFavourites: (stats['totalFavourites'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<String>> uploadPgImages(List<XFile> files) async {
    if (files.isEmpty) return const <String>[];

    final List<MultipartFile> multipartFiles = <MultipartFile>[];
    for (final XFile file in files) {
      final Uint8List bytes = await file.readAsBytes();
      final String filename =
          file.name.isNotEmpty ? file.name : 'pg_photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
      multipartFiles.add(
        MultipartFile.fromBytes(
          bytes,
          filename: filename,
        ),
      );
    }

    final FormData formData = FormData.fromMap(<String, dynamic>{
      'photos': multipartFiles,
    });

    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.uploadPgImages,
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic>) {
      final dynamic rawUrls = data['paths'] ?? data['urls'];
      if (rawUrls is List) {
        return rawUrls
            .map((dynamic item) => item.toString().trim())
            .where((String url) => url.isNotEmpty)
            .toList();
      }
    }

    throw const ApiException(message: 'Failed to process uploaded image URLs');
  }

  Future<PgModel> createPg(PgUpsertRequest request) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.pgs,
      data: request.toJson(),
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['pg'] is Map<String, dynamic>) {
      return PgModel.fromJson(data['pg'] as Map<String, dynamic>);
    }

    throw const ApiException(message: 'Unexpected create PG response');
  }

  Future<PgModel> updatePg(String id, PgUpsertRequest request) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.pgById(id),
      data: request.toJson(),
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['pg'] is Map<String, dynamic>) {
      return PgModel.fromJson(data['pg'] as Map<String, dynamic>);
    }

    throw const ApiException(message: 'Unexpected update PG response');
  }

  Future<PgModel> updatePgStatus(String id, bool isActive) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.pgById(id),
      data: <String, dynamic>{'isActive': isActive},
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is Map<String, dynamic> && data['pg'] is Map<String, dynamic>) {
      return PgModel.fromJson(data['pg'] as Map<String, dynamic>);
    }

    throw const ApiException(message: 'Unexpected PG status update response');
  }

  Future<void> deletePg(String id) async {
    await _apiClient.delete<Map<String, dynamic>>(ApiEndpoints.pgById(id));
  }

  Future<RecommendationFeedResult> getRecommendations({
    double? latitude,
    double? longitude,
    int limit = 10,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.recommendations,
      queryParameters: <String, dynamic>{
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'limit': limit,
      },
    );

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Invalid recommendations response from server',
      );
    }

    final List<dynamic> rawList =
        (data['recommendations'] as List<dynamic>?) ?? <dynamic>[];
    final List<RecommendedPg> recommendations = rawList
        .whereType<Map<String, dynamic>>()
        .map(RecommendedPg.fromJson)
        .where((RecommendedPg item) => item.pg.id.isNotEmpty)
        .toList();

    final dynamic rawPrefs = data['preferences'];
    final RecommendationPreferences preferences =
        rawPrefs is Map<String, dynamic>
            ? RecommendationPreferences.fromJson(rawPrefs)
            : const RecommendationPreferences();

    return RecommendationFeedResult(
      recommendations: recommendations,
      preferences: preferences,
      total: (data['total'] as num?)?.toInt() ?? recommendations.length,
    );
  }

  Future<RecommendationPreferences> getRecommendationPreferences() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.recommendationPreferences,
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> &&
        data['preferences'] is Map<String, dynamic>) {
      return RecommendationPreferences.fromJson(
        data['preferences'] as Map<String, dynamic>,
      );
    }

    throw const ApiException(
      message: 'Invalid recommendation preferences response from server',
    );
  }

  Future<RecommendationPreferences> updateRecommendationPreferences(
    RecommendationPreferences preferences, {
    bool reset = false,
  }) async {
    final Map<String, dynamic> payload = reset
        ? <String, dynamic>{'reset': true}
        : preferences.toJson();

    final Response<Map<String, dynamic>> response =
        await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.recommendationPreferences,
      data: payload,
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> &&
        data['preferences'] is Map<String, dynamic>) {
      return RecommendationPreferences.fromJson(
        data['preferences'] as Map<String, dynamic>,
      );
    }

    throw const ApiException(
      message: 'Unable to update recommendation preferences',
    );
  }
}
