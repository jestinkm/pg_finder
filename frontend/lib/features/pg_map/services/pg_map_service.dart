import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../pg_listings/models/pg_filter_model.dart';
import '../../pg_listings/models/pg_model.dart';

/// Fetches nearby PG listings from the MongoDB 2dsphere geospatial endpoint
/// and launches Google Maps directions for selected PGs.
class PgMapService {
  PgMapService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<PgModel>> getNearbyPgs({
    required double latitude,
    required double longitude,
    double radiusKm = 10,
    PgFilter? filter,
    String sort = 'distance',
  }) async {
    if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
      throw const ApiException(
        message: 'Invalid coordinates provided for nearby search.',
        statusCode: 400,
      );
    }
    if (radiusKm <= 0 || radiusKm > 100) {
      throw const ApiException(
        message: 'Search radius must be between 1 and 100 km.',
        statusCode: 400,
      );
    }

    final Map<String, dynamic> query = <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
      'radius': radiusKm,
      if (sort != 'distance') 'sort': sort,
    };

    if (filter != null) {
      if (filter.search.trim().isNotEmpty) {
        query['search'] = filter.search.trim();
      }
      if (filter.minRent != null) query['minRent'] = filter.minRent;
      if (filter.maxRent != null) query['maxRent'] = filter.maxRent;
      if (filter.genderType != null && filter.genderType!.isNotEmpty) {
        query['genderType'] = filter.genderType;
      }
      if (filter.roomType != null && filter.roomType!.isNotEmpty) {
        query['roomType'] = filter.roomType;
      }
      if (filter.food != null && filter.food!.isNotEmpty) {
        query['food'] = filter.food;
      }
      if (filter.sharing != null) query['sharing'] = filter.sharing;
    }

    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.nearbyPgs,
      queryParameters: query,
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

  static Uri buildDirectionsUri(double latitude, double longitude) {
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
    );
  }

  Future<bool> openDirections(
    PgModel pg, {
    Future<bool> Function(Uri uri)? urlLauncher,
  }) async {
    final PgLocation? loc = pg.location;
    if (loc == null || !loc.hasCoordinates) {
      return false;
    }

    final Uri uri = buildDirectionsUri(loc.latitude!, loc.longitude!);
    if (urlLauncher != null) {
      return urlLauncher(uri);
    }

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

