import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/core/network/api_client.dart';
import 'package:pg_finderr/features/notifications/providers/notification_provider.dart';
import 'package:pg_finderr/features/notifications/screens/notification_screen.dart';
import 'package:pg_finderr/features/notifications/services/notification_service.dart';
import 'package:pg_finderr/features/pg_listings/providers/favourite_provider.dart';
import 'package:pg_finderr/features/pg_listings/providers/pg_provider.dart';
import 'package:pg_finderr/features/pg_listings/screens/pg_details_screen.dart';
import 'package:pg_finderr/features/pg_listings/services/favourite_service.dart';
import 'package:pg_finderr/features/pg_listings/services/pg_service.dart';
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

ResponseBody _json(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  test('NotificationProvider registers/removes tokens, toggles quote pref, and handles tap navigation',
      () async {
    bool dailyQuoteEnabled = true;
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    final _MockAdapter adapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/notifications/register-device') {
        return _json(<String, dynamic>{'success': true, 'statusCode': 201}, 201);
      }
      if (options.path == '/notifications/remove-device') {
        return _json(<String, dynamic>{'success': true, 'statusCode': 200}, 200);
      }
      if (options.path == '/notifications' && options.method == 'GET') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'dailyQuoteEnabled': dailyQuoteEnabled,
            'notifications': <Map<String, dynamic>>[
              <String, dynamic>{
                '_id': 'n1',
                'title': 'New PG Available!',
                'body': 'Emerald Residency PG in Koramangala',
                'type': 'new_pg',
                'data': <String, dynamic>{'type': 'new_pg', 'pgId': 'pg_99'},
                'isRead': false,
              },
              <String, dynamic>{
                '_id': 'n2',
                'title': 'Daily Motivation',
                'body': 'Small steps lead to big wins.',
                'type': 'daily_quote',
                'data': <String, dynamic>{'type': 'daily_quote'},
                'isRead': false,
              },
            ],
          },
        }, 200);
      }
      if (options.path == '/notifications/preferences' &&
          options.method == 'PATCH') {
        final Map<String, dynamic> body = options.data as Map<String, dynamic>;
        dailyQuoteEnabled = body['dailyQuoteEnabled'] as bool;
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'dailyQuoteEnabled': dailyQuoteEnabled},
        }, 200);
      }
      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });
    dio.httpClientAdapter = adapter;

    final NotificationService service = NotificationService(ApiClient(dio: dio));
    final NotificationProvider provider = NotificationProvider(
      notificationService: service,
    );

    // Token registration & removal
    await service.registerDeviceToken('fcm_device_token_123456');
    expect(service.currentToken, 'fcm_device_token_123456');

    await provider.loadNotifications();
    expect(provider.notifications.length, 2);
    expect(provider.dailyQuoteEnabled, isTrue);

    // Disable daily quote preference
    final bool toggled = await provider.toggleDailyQuote(false);
    expect(toggled, isTrue);
    expect(provider.dailyQuoteEnabled, isFalse);

    // Notification tap routing for pg_added and new_pg
    String? openedPgId;
    bool openedNotifications = false;
    provider.handleNotificationData(
      <String, dynamic>{'type': 'pg_added', 'pgId': 'pg_101'},
      onOpenPg: (String id) => openedPgId = id,
      onOpenNotifications: () => openedNotifications = true,
    );
    expect(openedPgId, 'pg_101');
    expect(openedNotifications, isFalse);

    provider.handleNotificationData(
      <String, dynamic>{'type': 'new_pg', 'pgId': 'pg_99'},
      onOpenPg: (String id) => openedPgId = id,
      onOpenNotifications: () => openedNotifications = true,
    );
    expect(openedPgId, 'pg_99');
    expect(openedNotifications, isFalse);

    // Notification tap routing fallback to Notifications screen
    provider.handleNotificationData(
      <String, dynamic>{'type': 'general', 'source': 'test'},
      onOpenPg: (String id) => openedPgId = id,
      onOpenNotifications: () => openedNotifications = true,
    );
    expect(openedNotifications, isTrue);

    // Device removal on logout
    await provider.removeDeviceOnLogout();
    expect(service.currentToken, isNull);
    expect(
      adapter.requests.any((RequestOptions r) => r.path == '/notifications/remove-device'),
      isTrue,
    );
  });

  test('NotificationService.sendTestNotification calls POST /notifications/test',
      () async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    final _MockAdapter adapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/notifications/test' && options.method == 'POST') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'notifiedUsers': 1,
            'fcm': <String, dynamic>{'configured': true, 'sentCount': 1},
          },
        }, 200);
      }
      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });
    dio.httpClientAdapter = adapter;

    final NotificationService service = NotificationService(ApiClient(dio: dio));
    final Map<String, dynamic> result = await service.sendTestNotification(
      title: 'Test Push',
      body: 'Hello Emulator',
    );
    expect(result['notifiedUsers'], 1);
    expect(
      adapter.requests.any(
        (RequestOptions r) =>
            r.path == '/notifications/test' && r.method == 'POST',
      ),
      isTrue,
    );
  });

  testWidgets('NotificationScreen renders daily quote toggle and notification history',
      (WidgetTester tester) async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      if (options.path == '/notifications' && options.method == 'GET') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{
            'dailyQuoteEnabled': true,
            'notifications': <Map<String, dynamic>>[
              <String, dynamic>{
                '_id': 'n1',
                'title': 'New PG Available!',
                'body': 'Sunrise PG in HSR Layout',
                'type': 'new_pg',
                'data': <String, dynamic>{'type': 'new_pg', 'pgId': 'pg_42'},
                'isRead': false,
              },
            ],
          },
        }, 200);
      }
      if (options.path == '/notifications/preferences') {
        return _json(<String, dynamic>{
          'success': true,
          'statusCode': 200,
          'data': <String, dynamic>{'dailyQuoteEnabled': false},
        }, 200);
      }
      return _json(<String, dynamic>{'message': 'Not found'}, 404);
    });

    final NotificationProvider provider = NotificationProvider(
      notificationService: NotificationService(ApiClient(dio: dio)),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: NotificationScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Daily Motivational Quote'), findsOneWidget);
    expect(find.text('New PG Available!'), findsOneWidget);
    expect(find.text('Sunrise PG in HSR Layout'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(provider.dailyQuoteEnabled, isFalse);
  });

  testWidgets('PgDetailsScreen handles deleted or unavailable PG cleanly',
      (WidgetTester tester) async {
    final Dio dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:5000/api'));
    dio.httpClientAdapter = _MockAdapter((RequestOptions options) {
      return _json(<String, dynamic>{
        'success': false,
        'statusCode': 404,
        'message': 'PG listing not found',
      }, 404);
    });

    final ApiClient apiClient = ApiClient(dio: dio);
    final PgProvider pgProvider = PgProvider(pgService: PgService(apiClient));
    final FavouriteProvider favProvider = FavouriteProvider(
      favouriteService: FavouriteService(apiClient),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ChangeNotifierProvider<PgProvider>.value(value: pgProvider),
          ChangeNotifierProvider<FavouriteProvider>.value(value: favProvider),
        ],
        child: const MaterialApp(
          home: PgDetailsScreen(pgId: 'deleted_pg_123'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('PG listing unavailable'), findsOneWidget);
    expect(
      find.text(
        'This PG listing may have been deleted or is no longer available.',
      ),
      findsOneWidget,
    );
    expect(find.text('Go Back'), findsOneWidget);
  });
}

