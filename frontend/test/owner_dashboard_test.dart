import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/app.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/auth/services/token_storage_service.dart';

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

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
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

void main() {
  testWidgets(
      'Owner Dashboard loads listings, adds PG, edits PG, confirms delete, and views profile',
      (WidgetTester tester) async {
    final _InMemoryTokenStorage storage = _InMemoryTokenStorage();
    final List<Map<String, dynamic>> serverPgs = <Map<String, dynamic>>[
      <String, dynamic>{
        '_id': 'pg_existing',
        'owner': 'o1',
        'pgName': 'Existing Royal PG',
        'contact': '9876543210',
        'address': 'HSR Layout, Bengaluru',
        'rent': <String, dynamic>{'minimum': 8000, 'maximum': 12000},
        'genderType': 'boys',
        'sharing': <int>[1, 2],
        'roomType': 'AC',
        'food': 'with_food',
        'features': <String>['Wi-Fi'],
        'photos': <String>[],
        'isActive': true,
        'favouritesCount': 4,
      },
    ];

    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/auth/login') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'token': 'jwt_owner_token',
            'user': <String, dynamic>{
              '_id': 'o1',
              'name': 'Suresh Nair',
              'email': 'suresh@example.com',
              'phone': '8765432109',
              'address': 'Indiranagar, Bengaluru',
              'role': 'owner',
            },
          },
        }, 200);
      }

      if (options.path == '/pgs/my-listings') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': serverPgs,
            'stats': <String, dynamic>{
              'totalListings': serverPgs.length,
              'activeListings':
                  serverPgs.where((Map<String, dynamic> p) => p['isActive'] == true).length,
              'totalFavourites': serverPgs.fold<int>(
                0,
                (int sum, Map<String, dynamic> p) =>
                    sum + ((p['favouritesCount'] as int?) ?? 0),
              ),
            },
          },
        }, 200);
      }

      if (options.path == '/pgs' && options.method == 'POST') {
        final Map<String, dynamic> body = options.data as Map<String, dynamic>;
        final Map<String, dynamic> created = <String, dynamic>{
          '_id': 'pg_new_1',
          'owner': 'o1',
          'pgName': body['pgName'],
          'contact': body['contact'],
          'address': body['address'],
          'rent': body['rent'],
          'genderType': body['genderType'],
          'sharing': body['sharing'],
          'roomType': body['roomType'],
          'food': body['food'],
          'features': body['features'],
          'photos': body['photos'],
          'isActive': body['isActive'] ?? true,
          'favouritesCount': 0,
        };
        serverPgs.insert(0, created);
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 201,
          'data': <String, dynamic>{'pg': created},
        }, 201);
      }

      if (options.path == '/pgs/pg_new_1' && options.method == 'PUT') {
        final Map<String, dynamic> body = options.data as Map<String, dynamic>;
        final int idx = serverPgs.indexWhere(
          (Map<String, dynamic> p) => p['_id'] == 'pg_new_1',
        );
        serverPgs[idx] = <String, dynamic>{
          ...serverPgs[idx],
          ...body,
        };
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'pg': serverPgs[idx]},
        }, 200);
      }

      if (options.path == '/pgs/pg_new_1' && options.method == 'DELETE') {
        serverPgs.removeWhere((Map<String, dynamic> p) => p['_id'] == 'pg_new_1');
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'id': 'pg_new_1'},
        }, 200);
      }

      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });

    await tester.pumpWidget(
      PgFinderApp(
        apiClient: ApiClient(dio: dio),
        tokenStorageService: storage,
      ),
    );

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    // Login as Owner
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'suresh@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Owner@1234',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();

    // Verify Owner Dashboard stats and listing
    expect(find.text('Owner Dashboard'), findsOneWidget);
    expect(find.text('Welcome, Suresh Nair'), findsOneWidget);
    expect(find.text('Total PG Listings'), findsOneWidget);
    expect(find.text('Total Favourites'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('4'), findsNWidgets(2));
    expect(find.text('Existing Royal PG'), findsOneWidget);

    // Navigate to Add PG screen
    await tester.tap(find.text('Add New PG').first);
    await tester.pumpAndSettle();
    expect(find.text('Add PG Listing'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'PG Name'),
      'Sunrise Executive PG',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contact Number'),
      '9876543211',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full Address'),
      '24 BTM 2nd Stage, Bengaluru',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Minimum Rent (₹)'),
      '7500',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Maximum Rent (₹)'),
      '12500',
    );

    await tester.ensureVisible(find.text('Publish PG Listing'));
    await tester.tap(find.text('Publish PG Listing'));
    await tester.pumpAndSettle();

    // Back on Dashboard with newly added PG
    expect(find.text('Sunrise Executive PG'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    // Scroll down so the first PG card's Edit & Delete buttons are centered in viewport
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();

    // Edit newly added PG
    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit PG Listing'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'PG Name'),
      'Sunrise Executive Updated',
    );
    await tester.ensureVisible(find.text('Update PG Listing'));
    await tester.tap(find.text('Update PG Listing'));
    await tester.pumpAndSettle();

    expect(find.text('Sunrise Executive Updated'), findsOneWidget);

    // Delete with confirmation dialog
    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete PG Listing'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Sunrise Executive Updated'), findsNothing);
    expect(find.text('Existing Royal PG'), findsOneWidget);

    // Check Owner Profile navigation
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Owner Profile'), findsOneWidget);
    expect(find.text('Suresh Nair'), findsOneWidget);
  });
}

