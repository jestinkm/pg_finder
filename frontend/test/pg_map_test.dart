import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pg_finderr/core/errors/api_exception.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/pg_listings/models/location_preset.dart';
import 'package:pg_finderr/features/pg_listings/models/pg_model.dart';
import 'package:pg_finderr/features/pg_listings/providers/pg_provider.dart';
import 'package:pg_finderr/features/pg_listings/services/pg_service.dart';
import 'package:pg_finderr/features/pg_listings/services/user_preferences_service.dart';
import 'package:pg_finderr/features/pg_map/providers/pg_map_provider.dart';
import 'package:pg_finderr/features/pg_map/screens/map_screen.dart';
import 'package:pg_finderr/features/pg_map/services/location_service.dart';
import 'package:pg_finderr/features/pg_map/services/pg_map_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _InMemoryPrefs extends UserPreferencesService {
  @override
  Future<SelectedLocation> getSelectedLocation(String userId) async =>
      SelectedLocation.defaultLocation;

  @override
  Future<Set<String>> getFavouriteIds(String userId) async => <String>{};
}

ResponseBody _json(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

Position _fakePosition(double lat, double lng) {
  return Position(
    longitude: lng,
    latitude: lat,
    timestamp: DateTime(2026, 12, 4),
    accuracy: 10,
    altitude: 0,
    altitudeAccuracy: 1,
    heading: 0,
    headingAccuracy: 1,
    speed: 0,
    speedAccuracy: 1,
  );
}

Map<String, dynamic> _pgJson({
  required String id,
  required String name,
  required String genderType,
  required double lat,
  required double lng,
  required double distanceKm,
}) {
  return <String, dynamic>{
    '_id': id,
    'owner': 'owner_1',
    'pgName': name,
    'contact': '9876543210',
    'address': 'Bengaluru',
    'location': <String, dynamic>{'latitude': lat, 'longitude': lng},
    'rent': <String, dynamic>{'minimum': 8000, 'maximum': 12000},
    'genderType': genderType,
    'sharing': <int>[1, 2],
    'roomType': 'AC',
    'food': 'with_food',
    'features': <String>['Wi-Fi'],
    'photos': <String>[],
    'distanceKm': distanceKm,
  };
}

void main() {
  test('LocationService handles granted, denied, permanently denied, and disabled GPS',
      () async {
    final LocationService grantedService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.denied,
      requestPermission: () async => LocationPermission.whileInUse,
      getCurrentPositionFn: () async => _fakePosition(12.9352, 77.6245),
    );
    final Position pos = await grantedService.getCurrentPosition();
    expect(pos.latitude, 12.9352);
    expect(pos.longitude, 77.6245);

    final LocationService deniedService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.denied,
      requestPermission: () async => LocationPermission.denied,
    );
    expect(
      () => deniedService.getCurrentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (LocationFailure e) => e.issue,
          'issue',
          LocationIssue.permissionDenied,
        ),
      ),
    );

    final LocationService foreverService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.deniedForever,
    );
    expect(
      () => foreverService.getCurrentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (LocationFailure e) => e.issue,
          'issue',
          LocationIssue.permissionPermanentlyDenied,
        ),
      ),
    );

    final LocationService disabledGpsService = LocationService(
      isLocationServiceEnabled: () async => false,
    );
    expect(
      () => disabledGpsService.getCurrentPosition(),
      throwsA(
        isA<LocationFailure>().having(
          (LocationFailure e) => e.issue,
          'issue',
          LocationIssue.serviceDisabled,
        ),
      ),
    );
  });

  test('PgMapService validates coordinates, parses empty results, and builds Directions URI',
      () async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      return _json(<String, dynamic>{
        'success': true,
        'statusCode': 200,
        'data': <String, dynamic>{'pgs': <Map<String, dynamic>>[]},
      }, 200);
    });

    final PgMapService service = PgMapService(ApiClient(dio: dio));

    await expectLater(
      service.getNearbyPgs(latitude: 95, longitude: 77.6),
      throwsA(isA<ApiException>()),
    );

    final List<PgModel> empty =
        await service.getNearbyPgs(latitude: 12.93, longitude: 77.62, radiusKm: 5);
    expect(empty, isEmpty);

    final Uri dirUri = PgMapService.buildDirectionsUri(12.9352, 77.6245);
    expect(
      dirUri.toString(),
      'https://www.google.com/maps/dir/?api=1&destination=12.9352,77.6245',
    );
  });

  testWidgets(
      'MapScreen renders markers by gender, handles denied permission, selects PG card, changes radius & manual location',
      (WidgetTester tester) async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    final _MockAdapter adapter = _MockAdapter((RequestOptions options) {
      final double lat = (options.queryParameters['latitude'] as num).toDouble();
      final double radius = (options.queryParameters['radius'] as num).toDouble();

      if (lat > 18) {
        // Empty nearby result for Pune
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'pgs': <Map<String, dynamic>>[]},
        }, 200);
      }

      final List<Map<String, dynamic>> pgs = <Map<String, dynamic>>[
        _pgJson(
          id: 'pg_boys',
          name: 'Boys Haven PG',
          genderType: 'boys',
          lat: 12.936,
          lng: 77.625,
          distanceKm: 0.4,
        ),
        _pgJson(
          id: 'pg_girls',
          name: 'Girls Nest PG',
          genderType: 'girls',
          lat: 12.938,
          lng: 77.627,
          distanceKm: 0.9,
        ),
        if (radius >= 15)
          _pgJson(
            id: 'pg_unisex',
            name: 'Unisex Hub PG',
            genderType: 'unisex',
            lat: 12.978,
            lng: 77.640,
            distanceKm: 11.2,
          ),
      ];

      return _json(<String, dynamic>{
        'success': true,
        'statusCode': 200,
        'data': <String, dynamic>{'pgs': pgs},
      }, 200);
    });
    dio.httpClientAdapter = adapter;

    final ApiClient apiClient = ApiClient(dio: dio);
    final PgMapProvider mapProvider = PgMapProvider(
      pgMapService: PgMapService(apiClient),
      locationService: LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
      ),
    );
    final PgProvider pgProvider = PgProvider(
      pgService: PgService(apiClient),
      preferencesService: _InMemoryPrefs(),
    );

    Set<Marker> latestMarkers = <Marker>{};

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ChangeNotifierProvider<PgProvider>.value(value: pgProvider),
          ChangeNotifierProvider<PgMapProvider>.value(value: mapProvider),
        ],
        child: MaterialApp(
          home: MapScreen(
            mapBuilder: (
              BuildContext context,
              PgMapProvider p,
              Set<Marker> markers,
              Set<Circle> circles,
            ) {
              latestMarkers = markers;
              return Container(key: const Key('mock_map'));
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Permission denied banner shown + fallback nearby PGs loaded
    expect(find.textContaining('Location permission denied'), findsOneWidget);
    expect(latestMarkers.length, 3); // user_location + boys + girls

    // Tap Boys marker -> bottom info card renders PG details
    final Marker boysMarker = latestMarkers.firstWhere(
      (Marker m) => m.markerId.value == 'pg_pg_boys',
    );
    boysMarker.onTap?.call();
    await tester.pumpAndSettle();

    expect(find.text('Boys Haven PG'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);

    // Change search radius to 15 km -> Unisex PG marker appears
    await tester.tap(find.text('15 km'));
    await tester.pumpAndSettle();
    expect(latestMarkers.length, 4);

    // Manual location change to Pune (returns empty nearby results)
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hinjewadi, Pune'));
    await tester.pumpAndSettle();

    expect(latestMarkers.length, 1); // only center marker
    expect(
      find.textContaining('No PG listings found within 15 km'),
      findsOneWidget,
    );
  });
}
