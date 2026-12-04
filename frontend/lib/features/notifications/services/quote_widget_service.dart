import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'notification_service.dart';

/// Synchronizes the latest daily motivational quote to the native Android
/// home-screen widget via SharedPreferences backed by `home_widget`.
class QuoteWidgetService {
  const QuoteWidgetService._();

  static const String androidWidgetName = 'DailyQuoteWidgetProvider';
  static const String qualifiedAndroidName =
      'com.example.pg_finderr.DailyQuoteWidgetProvider';
  static const String launchUriString = 'pgfinder://notifications';

  static const String _keyQuoteText = 'quote_text';
  static const String _keyQuoteAuthor = 'quote_author';
  static const String _keyQuoteCategory = 'quote_category';
  static const String _keyQuoteDate = 'quote_date';

  static bool get _isAndroidSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Persists [quote] into widget SharedPreferences and refreshes any active
  /// home-screen widget instances.
  static Future<void> syncDailyQuote(DailyQuoteInfo quote) async {
    if (!_isAndroidSupported) return;

    final String cleanText = quote.text.trim();
    if (cleanText.isEmpty) return;

    try {
      await HomeWidget.saveWidgetData<String>(_keyQuoteText, cleanText);
      await HomeWidget.saveWidgetData<String>(
        _keyQuoteAuthor,
        quote.author?.trim() ?? '',
      );
      await HomeWidget.saveWidgetData<String>(
        _keyQuoteCategory,
        quote.category?.trim() ?? '',
      );
      await HomeWidget.saveWidgetData<String>(
        _keyQuoteDate,
        quote.date?.trim() ?? '',
      );
      await HomeWidget.updateWidget(
        androidName: androidWidgetName,
        qualifiedAndroidName: qualifiedAndroidName,
      );
    } catch (_) {
      // Widget updates are best-effort so tests and non-widget environments
      // remain unaffected if the platform channel is unavailable.
    }
  }

  /// Builds a [DailyQuoteInfo] from a notification [data] map and optional
  /// [fallbackBody] (stripping a duplicated trailing author suffix if present).
  static DailyQuoteInfo? parseQuoteFromPayload(
    Map<String, dynamic> data, {
    String? fallbackBody,
  }) {
    final String author = data['author']?.toString().trim() ?? '';
    final String category = data['category']?.toString().trim() ?? '';
    final String date =
        (data['dateKey'] ?? data['date'])?.toString().trim() ?? '';

    String rawText =
        (data['quoteText'] ?? data['text'] ?? fallbackBody ?? data['body'])
                ?.toString()
                .trim() ??
            '';
    if (rawText.isEmpty) return null;

    if (author.isNotEmpty) {
      final String emSuffix = ' — $author';
      final String hyphenSuffix = ' - $author';
      if (rawText.endsWith(emSuffix)) {
        rawText = rawText.substring(0, rawText.length - emSuffix.length).trim();
      } else if (rawText.endsWith(hyphenSuffix)) {
        rawText =
            rawText.substring(0, rawText.length - hyphenSuffix.length).trim();
      }
    }

    if (rawText.isEmpty) return null;

    return DailyQuoteInfo(
      text: rawText,
      author: author.isNotEmpty ? author : null,
      category: category.isNotEmpty ? category : null,
      date: date.isNotEmpty ? date : null,
    );
  }

  /// Extracts a quote from an incoming FCM `daily_quote` payload and pushes it
  /// to the home-screen widget.
  static Future<void> syncFromNotificationPayload(
    Map<String, dynamic> data, {
    String? fallbackBody,
  }) async {
    if (data['type']?.toString() != 'daily_quote') return;

    final DailyQuoteInfo? quote =
        parseQuoteFromPayload(data, fallbackBody: fallbackBody);
    if (quote == null) return;

    await syncDailyQuote(quote);
  }
}
