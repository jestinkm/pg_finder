/// REST API route paths relative to [AppConfig.apiBaseUrl].
class ApiEndpoints {
  const ApiEndpoints._();

  static const String health = '/health';

  // Authentication endpoints
  static const String registerUser = '/auth/register';
  static const String registerOwner = '/auth/register-owner';
  static const String login = '/auth/login';
  static const String googleAuth = '/auth/google';
  static const String me = '/auth/me';

  // PG listing endpoints
  static const String pgs = '/pgs';
  static const String nearbyPgs = '/pgs/nearby';
  static const String myListings = '/pgs/my-listings';
  static const String uploadPgImages = '/pgs/upload-images';
  static String pgById(String id) => '/pgs/$id';

  // Favourites endpoints
  static const String favourites = '/favourites';
  static String favouriteByPg(String pgId) => '/favourites/$pgId';
  static String favouriteCount(String pgId) => '/favourites/count/$pgId';

  // Smart recommendations endpoints
  static const String recommendations = '/recommendations';
  static const String recommendationPreferences =
      '/recommendations/preferences';

  // Reviews endpoints
  static String reviewsByPg(String pgId) => '/reviews/pg/$pgId';
  static String reviewById(String reviewId) => '/reviews/$reviewId';

  // Bookings & enquiries endpoints
  static const String bookings = '/bookings';
  static const String myBookings = '/bookings/my';
  static const String ownerBookings = '/bookings/owner';
  static String bookingStatus(String bookingId) => '/bookings/$bookingId/status';

  // Chat endpoints
  static const String chatConversations = '/chat/conversations';
  static String chatMessages(String conversationId) =>
      '/chat/conversations/$conversationId/messages';
  static String chatMarkRead(String conversationId) =>
      '/chat/conversations/$conversationId/read';

  // Notifications endpoints
  static const String notifications = '/notifications';
  static const String dailyQuote = '/notifications/daily-quote';
  static const String registerDevice = '/notifications/register-device';
  static const String removeDevice = '/notifications/remove-device';
  static const String notificationPreferences = '/notifications/preferences';
  static const String testNotification = '/notifications/test';
}
