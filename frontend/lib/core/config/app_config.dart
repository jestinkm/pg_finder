/// Centralized runtime configuration for the PG Finder Flutter app.
///
/// Defaults to the production backend (`productionApiBaseUrl`). Switch cleanly
/// between environments at build/run time using `--dart-define=API_BASE_URL=...`,
/// for example:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api`
class AppConfig {
  const AppConfig._();

  static const String appName = 'PG Finder';

  static const String productionApiBaseUrl =
      'https://pg-finder-api-prod.onrender.com/api';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: productionApiBaseUrl,
  );

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  /// Normalizes [rawUrl] so both `https://host` and `https://host/api`
  /// resolve cleanly to the `/api` root without trailing slashes.
  static String normalizeApiUrl(String rawUrl) {
    final String trimmed = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) {
      return productionApiBaseUrl;
    }
    return trimmed.endsWith('/api') ? trimmed : '$trimmed/api';
  }

  /// Normalized base API URL used by [ApiClient] and all REST services.
  static String get normalizedApiBaseUrl => normalizeApiUrl(apiBaseUrl);

  /// Root origin (without `/api`) used only if resolving legacy relative paths.
  static String get serverOrigin {
    final String base = normalizedApiBaseUrl;
    return base.endsWith('/api') ? base.substring(0, base.length - 4) : base;
  }

  /// Resolves PG image URLs, using Cloudinary HTTPS URLs directly and
  /// falling back to [serverOrigin] for legacy relative paths.
  static String resolveMediaUrl(String rawUrl) {
    final String trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://res.cloudinary.com/')) {
      return trimmed.replaceFirst('http://', 'https://');
    }
    if (trimmed.startsWith('/')) {
      return '$serverOrigin$trimmed';
    }
    return trimmed;
  }

  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
}
