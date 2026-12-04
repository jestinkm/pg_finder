/// Application user roles supported by PG Finder.
enum UserRole {
  user('user', 'User'),
  owner('owner', 'PG Owner');

  const UserRole(this.apiValue, this.displayName);

  /// Value sent to and received from the REST API.
  final String apiValue;

  /// Human-readable label for UI display.
  final String displayName;

  static UserRole fromApiValue(String value) {
    return UserRole.values.firstWhere(
      (role) => role.apiValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown UserRole'),
    );
  }
}

