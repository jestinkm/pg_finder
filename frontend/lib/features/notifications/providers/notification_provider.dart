import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../services/quote_widget_service.dart';

/// Manages FCM initialization, device token lifecycle, daily quote preference,
/// and notification history state.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required NotificationService notificationService})
      : _notificationService = notificationService;

  final NotificationService _notificationService;

  String? _activeUserId;
  List<AppNotification> _notifications = <AppNotification>[];
  bool _dailyQuoteEnabled = true;
  DailyQuoteInfo? _latestQuote;
  bool _isLoading = false;
  bool _isUpdatingPreference = false;
  String? _errorMessage;

  List<AppNotification> get notifications => _notifications;
  bool get dailyQuoteEnabled => _dailyQuoteEnabled;
  DailyQuoteInfo? get latestQuote => _latestQuote;
  String? get dailyQuoteText {
    if (_latestQuote != null && _latestQuote!.text.isNotEmpty) {
      return _latestQuote!.text;
    }
    for (final AppNotification item in _notifications) {
      if (item.type == 'daily_quote' && item.body.trim().isNotEmpty) {
        return item.body.trim();
      }
    }
    return null;
  }

  String? get dailyQuoteAuthor => _latestQuote?.author;
  String? get dailyQuoteCategory => _latestQuote?.category;
  String? get dailyQuoteDate => _latestQuote?.date;
  bool get isLoading => _isLoading;
  bool get isUpdatingPreference => _isUpdatingPreference;
  bool get isFirebaseConfigured => _notificationService.isFirebaseAvailable;
  String? get registeredToken => _notificationService.currentToken;
  String? get errorMessage => _errorMessage;

  Future<void> initForUser({
    required String userId,
    void Function(String pgId)? onOpenPg,
    VoidCallback? onOpenNotifications,
  }) async {
    if (_activeUserId == userId) return;
    _activeUserId = userId;

    try {
      await _notificationService.initializeAndRegisterDevice(
        onNotificationTap: (Map<String, dynamic> data) {
          handleNotificationData(
            data,
            onOpenPg: onOpenPg,
            onOpenNotifications: onOpenNotifications,
          );
        },
      );
    } catch (_) {}

    await loadNotifications();
  }

  void handleNotificationData(
    Map<String, dynamic> data, {
    void Function(String pgId)? onOpenPg,
    VoidCallback? onOpenNotifications,
  }) {
    final String? type = data['type']?.toString();
    final String? pgId = data['pgId']?.toString();

    if ((type == 'pg_added' || type == 'new_pg') &&
        pgId != null &&
        pgId.isNotEmpty) {
      onOpenPg?.call(pgId);
      return;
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
      final DailyQuoteInfo? quoteToSync =
          result.latestQuote ?? _fallbackQuoteFromNotifications(result.notifications);
      if (quoteToSync != null) {
        unawaited(QuoteWidgetService.syncDailyQuote(quoteToSync));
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
        _latestQuote = quote;
        notifyListeners();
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

