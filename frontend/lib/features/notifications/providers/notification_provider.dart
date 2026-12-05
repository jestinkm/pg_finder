import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/api_exception.dart';
import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../services/quote_widget_service.dart';

/// Manages FCM initialization, device token lifecycle, daily quote preference,
/// offline quote caching, Android home-widget sync, and notification history.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required NotificationService notificationService})
      : _notificationService = notificationService;

  static const String _quoteCacheKey = 'pgfinder_daily_quote_cache_v1';

  static const DailyQuoteInfo fallbackDailyQuote = DailyQuoteInfo(
    text: 'Believe in yourself. Every small step takes you closer to success.',
    author: 'PG Finder',
    category: 'Motivation',
  );

  final NotificationService _notificationService;

  String? _activeUserId;
  List<AppNotification> _notifications = <AppNotification>[];
  bool _dailyQuoteEnabled = true;
  DailyQuoteInfo? _latestQuote;
  DailyQuoteInfo? _cachedQuote;
  bool _isLoading = false;
  bool _isUpdatingPreference = false;
  String? _errorMessage;

  List<AppNotification> get notifications => _notifications;
  bool get dailyQuoteEnabled => _dailyQuoteEnabled;
  DailyQuoteInfo? get latestQuote => _latestQuote ?? _cachedQuote;

  /// Returns the latest backend quote, or the offline cached quote, or a
  /// built-in motivational fallback quote when offline without cached data.
  DailyQuoteInfo get effectiveDailyQuote {
    final DailyQuoteInfo? liveOrHistory = _resolveLiveQuote();
    if (liveOrHistory != null) return liveOrHistory;
    if (_cachedQuote != null && _cachedQuote!.text.trim().isNotEmpty) {
      return _cachedQuote!;
    }
    return fallbackDailyQuote;
  }

  bool get isUsingOfflineFallbackQuote =>
      _resolveLiveQuote() == null && _cachedQuote == null;

  String? get dailyQuoteText => effectiveDailyQuote.text;
  String? get dailyQuoteAuthor => effectiveDailyQuote.author;
  String? get dailyQuoteCategory => effectiveDailyQuote.category;
  String? get dailyQuoteDate => effectiveDailyQuote.date;

  bool get isLoading => _isLoading;
  bool get isUpdatingPreference => _isUpdatingPreference;
  bool get isFirebaseConfigured => _notificationService.isFirebaseAvailable;
  String? get registeredToken => _notificationService.currentToken;
  String? get errorMessage => _errorMessage;

  DailyQuoteInfo? _resolveLiveQuote() {
    if (_latestQuote != null && _latestQuote!.text.trim().isNotEmpty) {
      return _latestQuote;
    }
    return _fallbackQuoteFromNotifications(_notifications);
  }

  Future<void> initForUser({
    required String userId,
    void Function(String pgId)? onOpenPg,
    void Function(String? bookingId)? onOpenOwnerBookings,
    VoidCallback? onOpenMyBookings,
    void Function(String conversationId)? onOpenChat,
    VoidCallback? onOpenNotifications,
    bool Function(Map<String, dynamic> data)?
        shouldSuppressForegroundNotification,
    void Function(Map<String, dynamic> data)? onForegroundNotification,
  }) async {
    if (_activeUserId == userId) return;
    _activeUserId = userId;

    await _loadCachedQuote();

    try {
      await _notificationService.initializeAndRegisterDevice(
        shouldSuppressForegroundNotification:
            shouldSuppressForegroundNotification,
        onDailyQuoteReceived: _applyDailyQuote,
        onForegroundNotification: onForegroundNotification,
        onNotificationTap: (Map<String, dynamic> data) {
          handleNotificationData(
            data,
            onOpenPg: onOpenPg,
            onOpenOwnerBookings: onOpenOwnerBookings,
            onOpenMyBookings: onOpenMyBookings,
            onOpenChat: onOpenChat,
            onOpenNotifications: onOpenNotifications,
          );
        },
      );
    } catch (_) {}

    await loadNotifications();
  }

  void _applyDailyQuote(DailyQuoteInfo quote) {
    if (quote.text.trim().isEmpty) return;
    _latestQuote = quote;
    _cachedQuote = quote;
    notifyListeners();
    unawaited(_saveCachedQuote(quote));
    unawaited(QuoteWidgetService.syncDailyQuote(quote));
  }

  Future<void> _loadCachedQuote() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_quoteCacheKey);
      if (raw == null || raw.isEmpty) return;
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final DailyQuoteInfo? parsed = DailyQuoteInfo.fromJsonOrNull(decoded);
        if (parsed != null) {
          _cachedQuote = parsed;
          notifyListeners();
          unawaited(QuoteWidgetService.syncDailyQuote(parsed));
        }
      }
    } catch (_) {}
  }

  Future<void> _saveCachedQuote(DailyQuoteInfo quote) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _quoteCacheKey,
        jsonEncode(<String, dynamic>{
          'text': quote.text,
          if (quote.author != null) 'author': quote.author,
          if (quote.category != null) 'category': quote.category,
          if (quote.date != null) 'date': quote.date,
        }),
      );
    } catch (_) {}
  }

  void handleNotificationData(
    Map<String, dynamic> data, {
    void Function(String pgId)? onOpenPg,
    void Function(String? bookingId)? onOpenOwnerBookings,
    VoidCallback? onOpenMyBookings,
    void Function(String conversationId)? onOpenChat,
    VoidCallback? onOpenNotifications,
  }) {
    final String? type = data['type']?.toString();
    final String? pgId = data['pgId']?.toString();
    final String? conversationId = data['conversationId']?.toString();
    final String? bookingId =
        data['requestId']?.toString() ?? data['bookingId']?.toString();

    if (type == 'chat_message' &&
        conversationId != null &&
        conversationId.isNotEmpty) {
      if (onOpenChat != null) {
        onOpenChat(conversationId);
        return;
      }
    }

    if ((type == 'pg_added' || type == 'new_pg') &&
        pgId != null &&
        pgId.isNotEmpty) {
      onOpenPg?.call(pgId);
      return;
    }

    if (type == 'booking_request') {
      if (onOpenOwnerBookings != null) {
        onOpenOwnerBookings(bookingId);
        return;
      }
    }

    if (type == 'booking_status') {
      if (onOpenMyBookings != null) {
        onOpenMyBookings();
        return;
      }
    }

    onOpenNotifications?.call();
  }

  Future<void> loadNotifications() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final NotificationHistoryResult result =
          await _notificationService.getNotifications();
      _notifications = result.notifications;
      _dailyQuoteEnabled = result.dailyQuoteEnabled;
      _latestQuote = result.latestQuote;
      final DailyQuoteInfo? quoteToSync = result.latestQuote ??
          _fallbackQuoteFromNotifications(result.notifications);
      if (quoteToSync != null) {
        _cachedQuote = quoteToSync;
        unawaited(_saveCachedQuote(quoteToSync));
        unawaited(QuoteWidgetService.syncDailyQuote(quoteToSync));
      } else {
        unawaited(QuoteWidgetService.syncDailyQuote(effectiveDailyQuote));
      }
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = 'Unable to load notifications.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshDailyQuote() async {
    try {
      final DailyQuoteInfo? quote =
          await _notificationService.getLatestDailyQuote();
      if (quote != null) {
        _applyDailyQuote(quote);
      }
    } catch (_) {}
  }

  Future<bool> toggleDailyQuote(bool enabled) async {
    if (_isUpdatingPreference) return false;

    final bool previous = _dailyQuoteEnabled;
    _dailyQuoteEnabled = enabled;
    _isUpdatingPreference = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _dailyQuoteEnabled =
          await _notificationService.setDailyQuotePreference(enabled);
      return true;
    } on ApiException catch (error) {
      _dailyQuoteEnabled = previous;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _dailyQuoteEnabled = previous;
      _errorMessage = 'Failed to update daily quote preference.';
      return false;
    } finally {
      _isUpdatingPreference = false;
      notifyListeners();
    }
  }

  Future<void> removeDeviceOnLogout() async {
    try {
      await _notificationService.removeDeviceToken();
    } catch (_) {}
  }

  void reset() {
    _activeUserId = null;
    _notifications = <AppNotification>[];
    _dailyQuoteEnabled = true;
    _latestQuote = null;
    _errorMessage = null;
    _isLoading = false;
    unawaited(_notificationService.stopTokenRefreshListener());
    notifyListeners();
  }

  DailyQuoteInfo? _fallbackQuoteFromNotifications(
    List<AppNotification> items,
  ) {
    for (final AppNotification item in items) {
      if (item.type == 'daily_quote' && item.body.trim().isNotEmpty) {
        return QuoteWidgetService.parseQuoteFromPayload(
          item.data,
          fallbackBody: item.body,
        );
      }
    }
    return null;
  }
}
