/// Typed exception for REST API and network failures.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.details,
  });

  final String message;
  final int? statusCode;
  final dynamic details;

  /// Extracts field-level validation errors returned by the Express API
  /// in the `{ errors: [{ field, message }] }` format.
  Map<String, String> get fieldErrors {
    final Map<String, String> parsed = <String, String>{};
    if (details is Map<String, dynamic>) {
      final dynamic rawErrors = (details as Map<String, dynamic>)['errors'];
      if (rawErrors is List) {
        for (final dynamic item in rawErrors) {
          if (item is Map<String, dynamic>) {
            final dynamic field = item['field'];
            final dynamic msg = item['message'];
            if (field is String && msg is String && !parsed.containsKey(field)) {
              parsed[field] = msg;
            }
          }
        }
      }
    }
    return parsed;
  }

  /// Returns a combined list of validation error messages if present.
  List<String> get validationMessages => fieldErrors.values.toList();

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, message: $message)';
}
