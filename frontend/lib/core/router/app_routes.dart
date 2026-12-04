import '../constants/user_role.dart';

/// Named route paths for GoRouter navigation.
class AppRoutes {
  const AppRoutes._();

  static const String splash = '/splash';
  static const String welcome = '/welcome';
  static const String roleSelection = '/role-selection';
  static const String login = '/login';
  static const String registerUser = '/register-user';
  static const String registerOwner = '/register-owner';
  static const String completeProfile = '/complete-profile';
  static const String userHome = '/user-home';
  static const String pgMap = '/map';
  static const String comparePg = '/compare-pg';
  static const String notifications = '/notifications';
  static const String myBookings = '/bookings';
  static const String conversations = '/messages';
  static const String chatThread = '/messages/:conversationId';
  static const String ownerHome = '/owner-home';
  static const String ownerAddPg = '/owner/add-pg';
  static const String ownerEditPg = '/owner/edit-pg';
  static const String ownerProfile = '/owner/profile';
  static const String ownerBookings = '/owner/bookings';
  static const String pgDetails = '/pg/:id';

  static String pgDetailsPath(String id, {String? heroTag}) =>
      (heroTag != null && heroTag.isNotEmpty)
          ? '/pg/$id?heroTag=${Uri.encodeQueryComponent(heroTag)}'
          : '/pg/$id';
  static String chatThreadPath(String conversationId) =>
      '/messages/$conversationId';
  static String ownerBookingsPath([String? bookingId]) =>
      (bookingId != null && bookingId.isNotEmpty)
          ? '$ownerBookings?bookingId=${Uri.encodeQueryComponent(bookingId)}'
          : ownerBookings;

  /// Maps the authenticated [UserRole] from the API response to its screen.
  static String homeRouteForRole(UserRole role) {
    return switch (role) {
      UserRole.owner => ownerHome,
      UserRole.user => userHome,
    };
  }
}
