import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../firebase_options.dart';
import '../models/app_notification.dart';
import 'quote_widget_service.dart';

const String kPgFinderNotificationChannelId = 'pg_finder_high_importance';
const String kPgFinderNotificationChannelName = 'PG Finder Alerts';
const String kPgFinderNotificationChannelDescription =
    'Notifications for new PG listings and daily motivational quotes.';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await NotificationService.ensureFirebaseInitialized();
  await QuoteWidgetService.syncFromNotificationPayload(
    message.data,
    fallbackBody:
        message.notification?.body ?? message.data['body']?.toString(),
  );

  // Android displays messages containing a notification block automatically in
  // background/terminated states; render data-only messages via local alerts.
  if (message.notification == null && !kIsWeb) {
    final String? title = message.data['title']?.toString();
    final String? body = message.data['body']?.toString();
    if (title != null || body != null) {
      final FlutterLocalNotificationsPlugin plugin =
          FlutterLocalNotificationsPlugin();
      const InitializationSettings initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await plugin.initialize(settings: initSettings);
      await plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              kPgFinderNotificationChannelId,
              kPgFinderNotificationChannelName,
              description: kPgFinderNotificationChannelDescription,
              importance: Importance.high,
            ),
          );
      await plugin.show(
        id: message.hashCode,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            kPgFinderNotificationChannelId,
            kPgFinderNotificationChannelName,
            channelDescription: kPgFinderNotificationChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );
    }
  }
}

class DailyQuoteInfo {
  const DailyQuoteInfo({
    required this.text,
    this.author,
    this.category,
    this.date,
  });

  final String text;
  final String? author;
  final String? category;
  final String? date;

  static DailyQuoteInfo? fromJsonOrNull(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final String text = raw['text']?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final String? author = raw['author']?.toString().trim();
    final String? category = raw['category']?.toString().trim();
    final String? date = raw['date']?.toString().trim();
    return DailyQuoteInfo(
      text: text,
      author: (author != null && author.isNotEmpty) ? author : null,
      category: (category != null && category.isNotEmpty) ? category : null,
      date: (date != null && date.isNotEmpty) ? date : null,
    );
  }
}

class NotificationHistoryResult {
  const NotificationHistoryResult({
    required this.notifications,
    required this.dailyQuoteEnabled,
    this.latestQuote,
  });

  final List<AppNotification> notifications;
  final bool dailyQuoteEnabled;
  final DailyQuoteInfo? latestQuote;
}

/// Coordinates Firebase Cloud Messaging, local foreground notifications,
/// permission requests, device token registration/removal, and history APIs.
class NotificationService {
  NotificationService(
    this._apiClient, {
    FlutterLocalNotificationsPlugin? localNotifications,
  }) : _localNotifications =
            localNotifications ?? FlutterLocalNotificationsPlugin();

  final ApiClient _apiClient;
  final FlutterLocalNotificationsPlugin _localNotifications;

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  StreamSubscription<String>? _tokenRefreshSub;

  bool _isFirebaseAvailable = false;
  bool _localInitialized = false;
  bool _initialMessageHandled = false;
  String? _currentToken;
  final Set<String> _displayedMessageKeys = <String>{};
  final Set<String> _handledTapMessageIds = <String>{};
  String? _lastTapSignature;
  DateTime? _lastTapAt;

  bool get isFirebaseAvailable => _isFirebaseAvailable;
  String? get currentToken => _currentToken;

  static Future<bool>? _firebaseInitFuture;

  /// Ensures the default Firebase app is initialized at most once across
  /// concurrent callers (e.g. startup init and notification service setup).
  static Future<bool> ensureFirebaseInitialized() {
    if (Firebase.apps.isNotEmpty) {
      return Future<bool>.value(true);
    }
    return _firebaseInitFuture ??= _doInitializeFirebase();
  }

  static Future<bool> _doInitializeFirebase() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      return true;
    } catch (_) {
      _firebaseInitFuture = null;
      return false;
    }
  }

  /// Initializes Firebase, local notification channels, permission requests,
  /// foreground/background listeners, and registers the device token.
  Future<String?> initializeAndRegisterDevice({
    required void Function(Map<String, dynamic> data) onNotificationTap,
    bool Function(Map<String, dynamic> data)? shouldSuppressForegroundNotification,
    void Function(DailyQuoteInfo quote)? onDailyQuoteReceived,
    void Function(Map<String, dynamic> data)? onForegroundNotification,
  }) async {
    await _initLocalNotifications(onNotificationTap: onNotificationTap);

    _isFirebaseAvailable = await ensureFirebaseInitialized();
    if (!_isFirebaseAvailable) {
      return null;
    }

    final FirebaseMessaging messaging = FirebaseMessaging.instance;
    final NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    bool androidGranted = true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final bool? granted = await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      if (granted == false) {
        androidGranted = false;
      }
    }

    if (settings.authorizationStatus == AuthorizationStatus.denied ||
        !androidGranted) {
      return null;
    }

    await _foregroundSub?.cancel();
    _foregroundSub = FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
      unawaited(
        QuoteWidgetService.syncFromNotificationPayload(
          msg.data,
          fallbackBody: msg.notification?.body ?? msg.data['body']?.toString(),
        ),
      );
      if (msg.data['type']?.toString() == 'daily_quote' &&
          onDailyQuoteReceived != null) {
        final DailyQuoteInfo? incomingQuote =
            QuoteWidgetService.parseQuoteFromPayload(
          msg.data,
          fallbackBody: msg.notification?.body ?? msg.data['body']?.toString(),
        );
        if (incomingQuote != null) {
          onDailyQuoteReceived(incomingQuote);
        }
      }
      if (shouldSuppressForegroundNotification != null &&
          shouldSuppressForegroundNotification(msg.data)) {
        onForegroundNotification?.call(msg.data);
        return;
      }
      onForegroundNotification?.call(msg.data);
      _showForegroundLocalNotification(msg);
    });

    await _openedAppSub?.cancel();
    _openedAppSub =
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage msg) {
      _dispatchNotificationTap(
        msg.data,
        onNotificationTap,
        messageId: msg.messageId,
      );
    });

    if (!_initialMessageHandled) {
      _initialMessageHandled = true;
      final RemoteMessage? initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _dispatchNotificationTap(
          initialMessage.data,
          onNotificationTap,
          messageId: initialMessage.messageId,
        );
      }
    }

    await _tokenRefreshSub?.cancel();
    // ignore: deprecated_member_use
    _tokenRefreshSub = messaging.onTokenRefresh.listen((String newToken) async {
      if (newToken.isEmpty) return;
      _currentToken = newToken;
      try {
        await registerDeviceToken(newToken);
      } catch (_) {}
    });

    // ignore: deprecated_member_use
    final String? token = await messaging.getToken();
    if (token != null && token.isNotEmpty) {
      _currentToken = token;
      try {
        await registerDeviceToken(token);
      } catch (_) {}
    }
    return _currentToken;
  }

  Future<void> _initLocalNotifications({
    required void Function(Map<String, dynamic> data) onNotificationTap,
  }) async {
    if (_localInitialized || kIsWeb) return;

    const InitializationSettings initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          try {
            final dynamic decoded = jsonDecode(payload);
            if (decoded is Map<String, dynamic>) {
              _dispatchNotificationTap(
                decoded,
                onNotificationTap,
                messageId: response.id?.toString(),
              );
            }
          } catch (_) {}
        }
      },
    );

    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      kPgFinderNotificationChannelId,
      kPgFinderNotificationChannelName,
      description: kPgFinderNotificationChannelDescription,
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    try {
      final NotificationAppLaunchDetails? launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      final String? launchPayload =
          launchDetails?.notificationResponse?.payload;
      if (!_initialMessageHandled &&
          (launchDetails?.didNotificationLaunchApp ?? false) &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _initialMessageHandled = true;
        final dynamic decoded = jsonDecode(launchPayload);
        if (decoded is Map<String, dynamic>) {
          _dispatchNotificationTap(
            decoded,
            onNotificationTap,
            messageId: launchDetails?.notificationResponse?.id?.toString(),
          );
        }
      }
    } catch (_) {}

    _localInitialized = true;
  }

  void _dispatchNotificationTap(
    Map<String, dynamic> data,
    void Function(Map<String, dynamic> data) onNotificationTap, {
    String? messageId,
  }) {
    if (messageId != null && messageId.isNotEmpty) {
      if (_handledTapMessageIds.contains(messageId)) {
        return;
      }
      _handledTapMessageIds.add(messageId);
      if (_handledTapMessageIds.length > 50) {
        _handledTapMessageIds.remove(_handledTapMessageIds.first);
      }
    }

    final String targetId = data['conversationId']?.toString() ??
        data['requestId']?.toString() ??
        data['bookingId']?.toString() ??
        data['pgId']?.toString() ??
        '';
    final String signature = '${data['type'] ?? ''}|$targetId';
    final DateTime now = DateTime.now();
    if (_lastTapSignature == signature &&
        _lastTapAt != null &&
        now.difference(_lastTapAt!).inMilliseconds < 1500) {
      return;
    }

    _lastTapSignature = signature;
    _lastTapAt = now;
    onNotificationTap(data);
  }

  Future<void> _showForegroundLocalNotification(RemoteMessage message) async {
    final String? title =
        message.notification?.title ?? message.data['title']?.toString();
    final String? body =
        message.notification?.body ?? message.data['body']?.toString();

    if (title == null && body == null) return;

    final String dedupeKey = message.messageId ??
        '${message.sentTime?.millisecondsSinceEpoch ?? ''}|${title ?? ''}|${body ?? ''}';
    if (_displayedMessageKeys.contains(dedupeKey)) {
      return;
    }
    _displayedMessageKeys.add(dedupeKey);
    if (_displayedMessageKeys.length > 50) {
      _displayedMessageKeys.remove(_displayedMessageKeys.first);
    }

    await _localNotifications.show(
      id: dedupeKey.hashCode & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          kPgFinderNotificationChannelId,
          kPgFinderNotificationChannelName,
          channelDescription: kPgFinderNotificationChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Future<void> registerDeviceToken(String token) async {
    await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.registerDevice,
      data: <String, dynamic>{
        'token': token,
        'platform': _currentPlatformName(),
      },
    );
    _currentToken = token;
  }

  Future<void> stopTokenRefreshListener() async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }

  Future<void> removeDeviceToken([String? tokenOverride]) async {
    await stopTokenRefreshListener();

    String? token = tokenOverride ?? _currentToken;
    if ((token == null || token.isEmpty) && _isFirebaseAvailable) {
      try {
        // ignore: deprecated_member_use
        token = await FirebaseMessaging.instance.getToken();
      } catch (_) {}
    }
    if (token == null || token.isEmpty) return;

    await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.removeDevice,
      data: <String, dynamic>{'token': token},
    );
    if (token == _currentToken) {
      _currentToken = null;
    }
  }

  Future<NotificationHistoryResult> getNotifications() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.notifications);

    final dynamic data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Invalid notifications response from server',
      );
    }

    final List<dynamic> rawList =
        (data['notifications'] as List<dynamic>?) ?? <dynamic>[];

    final DailyQuoteInfo? latestQuote =
        DailyQuoteInfo.fromJsonOrNull(data['latestQuote']);

    return NotificationHistoryResult(
      notifications: rawList
          .whereType<Map<String, dynamic>>()
          .map(AppNotification.fromJson)
          .toList(),
      dailyQuoteEnabled: data['dailyQuoteEnabled'] is bool
          ? data['dailyQuoteEnabled'] as bool
          : true,
      latestQuote: latestQuote,
    );
  }

  Future<DailyQuoteInfo?> getLatestDailyQuote() async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.get<Map<String, dynamic>>(ApiEndpoints.dailyQuote);

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic>) {
      final DailyQuoteInfo? quote = DailyQuoteInfo.fromJsonOrNull(data['quote']);
      if (quote != null) {
        unawaited(QuoteWidgetService.syncDailyQuote(quote));
      }
      return quote;
    }
    return null;
  }

  Future<bool> setDailyQuotePreference(bool enabled) async {
    final Response<Map<String, dynamic>> response = await _apiClient.client.patch<
        Map<String, dynamic>>(
      ApiEndpoints.notificationPreferences,
      data: <String, dynamic>{'dailyQuoteEnabled': enabled},
    );

    final dynamic data = response.data?['data'];
    if (data is Map<String, dynamic> && data['dailyQuoteEnabled'] is bool) {
      return data['dailyQuoteEnabled'] as bool;
    }
    return enabled;
  }

  Future<Map<String, dynamic>> sendTestNotification({
    String? title,
    String? body,
    String type = 'general',
    Map<String, dynamic>? data,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.testNotification,
      data: <String, dynamic>{
        if (title != null && title.isNotEmpty) 'title': title,
        if (body != null && body.isNotEmpty) 'body': body,
        'type': type,
        if (data != null) 'data': data,
      },
    );

    final dynamic result = response.data?['data'];
    if (result is Map<String, dynamic>) {
      return result;
    }
    return const <String, dynamic>{};
  }

  String _currentPlatformName() {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'android';
  }

  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedAppSub?.cancel();
    await _tokenRefreshSub?.cancel();
  }
}

