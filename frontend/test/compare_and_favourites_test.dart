import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/owner_dashboard/widgets/owner_pg_card.dart';
import 'package:pg_finderr/features/pg_listings/models/pg_model.dart';
import 'package:pg_finderr/features/pg_listings/providers/favourite_provider.dart';
import 'package:pg_finderr/features/pg_listings/providers/pg_provider.dart';
import 'package:pg_finderr/features/pg_listings/screens/compare_pg_screen.dart';
import 'package:pg_finderr/features/pg_listings/services/favourite_service.dart';
import 'package:pg_finderr/features/pg_listings/services/pg_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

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

ResponseBody _json(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _pgJson({
  required String id,
  required String name,
  required int minRent,
  required int maxRent,
  required String genderType,
  required String roomType,
  required String food,
  required List<int> sharing,
  required List<String> features,
  double? distanceKm,
}) =>
    <String, dynamic>{
      '_id': id,
      'owner': 'owner_1',
      'pgName': name,
      'contact': '9876543210',
      'address': '$name Street, Bengaluru',
      'rent': <String, dynamic>{'minimum': minRent, 'maximum': maxRent},
      'genderType': genderType,
      'sharing': sharing,
      'roomType': roomType,
      'food': food,
      'features': features,
      'photos': <String>[],
      'favouritesCount': 7,
      if (distanceKm != null) 'distanceKm': distanceKm,
    };

void main() {
  test('FavouriteProvider adds, removes, prevents duplicates, and rolls back on failure',
      () async {
    bool failNext = false;
    final Set<String> serverFavs = <String>{};

    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      if (failNext) {
        return _json(<String, dynamic>{'message': 'Server error'}, 500);
      }

      if (options.path == '/favourites' && options.method == 'GET') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': serverFavs.contains('pg_1')
                ? <Map<String, dynamic>>[
                    _pgJson(
                      id: 'pg_1',
                      name: 'Alpha PG',
                      minRent: 7000,
                      maxRent: 11000,
                      genderType: 'boys',
                      roomType: 'AC',
                      food: 'with_food',
                      sharing: <int>[1, 2],
                      features: <String>['Wi-Fi'],
                    ),
                  ]
                : <Map<String, dynamic>>[],
          },
        }, 200);
      }

      if (options.path == '/favourites/pg_1' && options.method == 'POST') {
        if (serverFavs.contains('pg_1')) {
          return _json(<String, dynamic>{'message': 'Duplicate'}, 409);
        }
        serverFavs.add('pg_1');
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 201,
          'data': <String, dynamic>{'pgId': 'pg_1', 'favouritesCount': 1},
        }, 201);
      }

      if (options.path == '/favourites/pg_1' && options.method == 'DELETE') {
        serverFavs.remove('pg_1');
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'pgId': 'pg_1', 'favouritesCount': 0},
        }, 200);
      }

      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });

    final FavouriteProvider favProvider = FavouriteProvider(
      favouriteService: FavouriteService(ApiClient(dio: dio)),
    );

    final PgModel pg = PgModel.fromJson(
      _pgJson(
        id: 'pg_1',
        name: 'Alpha PG',
        minRent: 7000,
        maxRent: 11000,
        genderType: 'boys',
        roomType: 'AC',
        food: 'with_food',
        sharing: <int>[1, 2],
        features: <String>['Wi-Fi'],
      ),
    );

    await favProvider.loadFavourites();
    expect(favProvider.favouritePgs, isEmpty);

    // Add favourite
    final bool added = await favProvider.toggleFavourite(pg);
    expect(added, isTrue);
    expect(favProvider.isFavourite('pg_1'), isTrue);
    expect(favProvider.favouritePgs.length, 1);

    // Rollback on failure when removing
    failNext = true;
    final bool failedRemove = await favProvider.toggleFavourite(pg);
    expect(failedRemove, isFalse);
    expect(favProvider.isFavourite('pg_1'), isTrue);
    expect(favProvider.errorMessage, 'Server error');

    // Successful removal
    failNext = false;
    final bool removed = await favProvider.toggleFavourite(pg);
    expect(removed, isTrue);
    expect(favProvider.isFavourite('pg_1'), isFalse);
  });

  testWidgets(
      'ComparePgScreen prevents duplicates, displays comparison table, and removes PGs',
      (WidgetTester tester) async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/pgs') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'pgs': <Map<String, dynamic>>[
              _pgJson(
                id: 'pg_1',
                name: 'Alpha Boys PG',
                minRent: 7500,
                maxRent: 12000,
                genderType: 'boys',
                roomType: 'AC',
                food: 'with_food',
                sharing: <int>[1, 2],
                features: <String>['Wi-Fi', 'Laundry'],
                distanceKm: 1.2,
              ),
              _pgJson(
                id: 'pg_2',
                name: 'Beta Unisex PG',
                minRent: 9000,
                maxRent: 14500,
                genderType: 'unisex',
                roomType: 'Non-AC',
                food: 'without_food',
                sharing: <int>[2, 3],
                features: <String>['CCTV', 'Parking'],
                distanceKm: 2.5,
              ),
            ],
            'pagination': <String, dynamic>{'total': 2, 'page': 1, 'totalPages': 1},
          },
        }, 200);
      }
      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });

    final ApiClient apiClient = ApiClient(dio: dio);
    final PgProvider pgProvider = PgProvider(pgService: PgService(apiClient));
    final FavouriteProvider favProvider = FavouriteProvider(
      favouriteService: FavouriteService(apiClient),
    );
    await tester.runAsync(() => pgProvider.loadAllPgs());

    // Verify duplicate selection prevention at provider level
    final PgModel pg1 = pgProvider.allPgs.first;
    final PgModel pg2 = pgProvider.allPgs.last;
    expect(pgProvider.addToCompare(pg1), isTrue);
    expect(pgProvider.addToCompare(pg1), isFalse);
    expect(pgProvider.comparePgs.length, 1);

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ChangeNotifierProvider<PgProvider>.value(value: pgProvider),
          ChangeNotifierProvider<FavouriteProvider>.value(value: favProvider),
        ],
        child: const MaterialApp(
          home: ComparePgScreen(),
        ),
      ),
    );

    expect(find.text('Select one more PG to compare'), findsOneWidget);

    // Add second PG via picker
    await tester.tap(find.text('Select PGs'));
    await tester.pumpAndSettle();

    expect(find.text('Added'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Add').first);
    await tester.pumpAndSettle();

    // Close picker sheet
    Navigator.of(tester.element(find.text('Select PGs to Compare'))).pop();
    await tester.pumpAndSettle();

    // Comparison table renders all compared attributes
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('₹7500 - ₹12000/mo'), findsOneWidget);
    expect(find.text('₹9000 - ₹14500/mo'), findsOneWidget);
    expect(find.text('Wi-Fi, Laundry'), findsOneWidget);
    expect(find.text('CCTV, Parking'), findsOneWidget);
    expect(find.text('1.2 km'), findsOneWidget);
    expect(find.text('2.5 km'), findsOneWidget);

    // Remove one PG -> reverts to prompt
    await tester.tap(find.byTooltip('Remove ${pg2.pgName}'));
    await tester.pumpAndSettle();
    expect(pgProvider.comparePgs.length, 1);
    expect(find.text('Select one more PG to compare'), findsOneWidget);
  });

  testWidgets('OwnerPgCard shows aggregate favourites count only',
      (WidgetTester tester) async {
    final PgModel ownerPg = PgModel.fromJson(
      _pgJson(
        id: 'pg_owner_1',
        name: 'Owner Crown PG',
        minRent: 8000,
        maxRent: 13000,
        genderType: 'girls',
        roomType: 'AC',
        food: 'with_food',
        sharing: <int>[1, 2],
        features: <String>['Wi-Fi'],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OwnerPgCard(
            pg: ownerPg,
            isDeleting: false,
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      ),
    );

    expect(find.text('Owner Crown PG'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });
}

