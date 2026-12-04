import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/app.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/auth/services/token_storage_service.dart';
import 'package:pg_finderr/features/pg_listings/models/location_preset.dart';
import 'package:pg_finderr/features/pg_listings/services/user_preferences_service.dart';

class _InMemoryTokenStorage extends TokenStorageService {
  String? token;

  @override
  Future<void> saveToken(String value) async {
    token = value;
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    token = null;
  }
}

class _InMemoryPrefsService extends UserPreferencesService {
  SelectedLocation location = SelectedLocation.defaultLocation;
  Set<String> favourites = <String>{};

  @override
  Future<SelectedLocation> getSelectedLocation(String userId) async => location;

  @override
  Future<void> saveSelectedLocation(
    String userId,
    SelectedLocation next,
  ) async {
    location = next;
  }

  @override
  Future<Set<String>> getFavouriteIds(String userId) async => favourites;

  @override
  Future<void> saveFavouriteIds(String userId, Set<String> ids) async {
    favourites = ids;
  }
}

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

ResponseBody _json(Map<String, dynamic> data, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _samplePgJson() => <String, dynamic>{
      '_id': 'pg_1',
      'owner': <String, dynamic>{
        '_id': 'owner_1',
        'name': 'Suresh Nair',
        'phone': '8765432109',
        'email': 'suresh@example.com',
      },
      'pgName': 'Emerald Residency PG',
      'contact': '9876543210',
      'email': 'emerald@example.com',
      'address': 'Koramangala 4th Block, Bengaluru',
      'location': <String, dynamic>{'latitude': 12.9352, 'longitude': 77.6245},
      'rent': <String, dynamic>{'minimum': 8000, 'maximum': 13000},
      'genderType': 'boys',
      'sharing': <int>[1, 2],
      'roomType': 'AC',
      'food': 'with_food',
      'features': <String>['WiFi', 'Laundry', 'Power Backup'],
      'photos': <String>[],
      'distanceKm': 0.8,
    };

void main() {
  testWidgets(
      'User login loads Home, Bottom Nav tabs, Favourites, Filters, and Details',
      (WidgetTester tester) async {
    final _InMemoryTokenStorage storage = _InMemoryTokenStorage();
    final _InMemoryPrefsService prefs = _InMemoryPrefsService();
    final Set<String> serverFavourites = <String>{};

    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    final _MockAdapter adapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/auth/login') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'token': 'jwt_user_123',
            'user': <String, dynamic>{
              '_id': 'u1',
              'name': 'Rohan Verma',
              'email': 'rohan@example.com',
              'phone': '9876543210',
              'gender': 'male',
              'role': 'user',
            },
          },
        }, 200);
      }
      if (options.path == '/favourites' && options.method == 'GET') {
        final List<Map<String, dynamic>> favs = serverFavourites.contains('pg_1')
            ? <Map<String, dynamic>>[_samplePgJson()]
            : <Map<String, dynamic>>[];
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'pgs': favs, 'total': favs.length},
        }, 200);
      }
      if (options.path == '/favourites/pg_1' && options.method == 'POST') {
        serverFavourites.add('pg_1');
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 201,
          'data': <String, dynamic>{
            'pgId': 'pg_1',
            'favouritesCount': serverFavourites.length,
          },
        }, 201);
      }
      if (options.path == '/favourites/pg_1' && options.method == 'DELETE') {
        serverFavourites.remove('pg_1');
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgId': 'pg_1',
            'favouritesCount': serverFavourites.length,
          },
        }, 200);
      }
      if (options.path == '/pgs' || options.path == '/pgs/nearby') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': <Map<String, dynamic>>[_samplePgJson()],
            'pagination': <String, dynamic>{
              'total': 1,
              'page': 1,
              'limit': 20,
              'totalPages': 1,
            },
          },
        }, 200);
      }
      if (options.path == '/pgs/pg_1') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'pg': _samplePgJson()},
        }, 200);
      }
      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });
    dio.httpClientAdapter = adapter;

    await tester.pumpWidget(
      PgFinderApp(
        apiClient: ApiClient(dio: dio),
        tokenStorageService: storage,
        preferencesService: prefs,
      ),
    );

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'rohan@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'User@1234',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    // Home screen assertions
    expect(find.text('Welcome, Rohan Verma'), findsOneWidget);
    expect(find.text('Koramangala, Bengaluru'), findsOneWidget);
    expect(find.text('Nearby PG Listings'), findsOneWidget);
    expect(find.text('Emerald Residency PG'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Recently Added'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recently Added'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Recommended for You'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recommended for You'), findsOneWidget);

    // Bottom navigation tabs present
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('All PG'), findsOneWidget);
    expect(find.text('Favourites'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Toggle Favourite on visible card -> hits POST /api/favourites/pg_1
    final Finder favButton = find.byTooltip('Add to favourites').last;
    await tester.ensureVisible(favButton);
    await tester.tap(favButton);
    await tester.pumpAndSettle();
    expect(serverFavourites, contains('pg_1'));

    // Open Favourites tab
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Emerald Residency PG'), findsWidgets);

    // Open All PG tab and verify filter sheet
    await tester.tap(find.text('All PG'));
    await tester.pumpAndSettle();
    expect(find.text('All PG Listings'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('Filter PG Listings'), findsOneWidget);

    await tester.ensureVisible(find.text('Apply Filters'));
    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();

    // Open PG Details screen via View Details
    await tester.ensureVisible(find.text('View Details').last);
    await tester.tap(find.text('View Details').last);
    await tester.pumpAndSettle();

    expect(find.text('PG Details'), findsOneWidget);
    expect(find.text('Amenities & Features'), findsOneWidget);
    expect(find.text('Power Backup'), findsOneWidget);
    expect(find.text('Suresh Nair'), findsOneWidget);

    // Back to UserShell and check Profile tab
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Rohan Verma'), findsOneWidget);
    expect(find.text('rohan@example.com'), findsOneWidget);
  });
}
