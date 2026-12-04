/// Centralized runtime configuration for the PG Finder Flutter app.
///
/// Override values at build/run time using `--dart-define`, for example:
/// `flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com`
class AppConfig {
  const AppConfig._();

  static const String appName = 'PG Finder';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  /// Normalizes [apiBaseUrl] so both `http://host:5000` and
  /// `http://host:5000/api` resolve cleanly to the `/api` root.
  static String get normalizedApiBaseUrl {
    final String trimmed = apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return trimmed.endsWith('/api') ? trimmed : '$trimmed/api';
  }

  /// Root origin (without `/api`) used to resolve relative `/uploads/...` URLs.
  static String get serverOrigin {
    final String base = normalizedApiBaseUrl;
    return base.endsWith('/api') ? base.substring(0, base.length - 4) : base;
  }

  static String resolveMediaUrl(String rawUrl) {
    final String trimmed = rawUrl.trim();
    if (trimmed.startsWith('/')) {
      return '$serverOrigin$trimmed';
    }
    return trimmed;
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
}

