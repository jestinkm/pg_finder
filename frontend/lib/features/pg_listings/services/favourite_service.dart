import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../models/pg_model.dart';

/// REST API client wrapper for user favourites (`/api/favourites`).
class FavouriteService {
  FavouriteService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<PgModel>> getFavourites() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.favourites);

    final Map<String, dynamic>? body = response.data;
    final dynamic data = body?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Invalid favourites response from server',
      );
    }

    final List<dynamic> rawPgs = (data['pgs'] as List<dynamic>?) ?? <dynamic>[];
    return rawPgs
        .whereType<Map<String, dynamic>>()
        .map(PgModel.fromJson)
        .toList();
  }

  Future<int> addFavourite(String pgId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.favouriteByPg(pgId),
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> && data['favouritesCount'] is num) {
      return (data['favouritesCount'] as num).toInt();
    }
    return 0;
  }

  Future<int> removeFavourite(String pgId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.delete<Map<String, dynamic>>(
      ApiEndpoints.favouriteByPg(pgId),
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> && data['favouritesCount'] is num) {
      return (data['favouritesCount'] as num).toInt();
    }
    return 0;
  }

  Future<int> getFavouriteCount(String pgId) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.favouriteCount(pgId),
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> && data['count'] is num) {
      return (data['count'] as num).toInt();
    }
    throw const ApiException(
      message: 'Invalid favourite count response from server',
    );
  }
}

