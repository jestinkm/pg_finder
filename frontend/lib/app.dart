import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/config/app_config.dart';
import 'core/constants/user_role.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/models/user_model.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/services/token_storage_service.dart';
import 'features/bookings/providers/booking_provider.dart';
import 'features/bookings/services/booking_service.dart';
import 'features/chat/providers/chat_provider.dart';
import 'features/chat/services/chat_service.dart';
import 'features/chat/services/chat_socket_service.dart';
import 'features/notifications/providers/notification_provider.dart';
import 'features/notifications/services/notification_service.dart';
import 'features/owner_dashboard/providers/owner_pg_provider.dart';
import 'features/pg_listings/providers/favourite_provider.dart';
import 'features/pg_listings/providers/pg_provider.dart';
import 'features/pg_listings/services/favourite_service.dart';
import 'features/pg_listings/services/pg_service.dart';
import 'features/pg_listings/services/user_preferences_service.dart';
import 'features/pg_map/providers/pg_map_provider.dart';
import 'features/pg_map/services/location_service.dart';
import 'features/pg_map/services/pg_map_service.dart';
import 'services/auth_service.dart';

class PgFinderApp extends StatefulWidget {
  const PgFinderApp({
    super.key,
    this.apiClient,
    this.tokenStorageService,
    this.authService,
    this.pgService,
    this.favouriteService,
    this.preferencesService,
    this.pgMapService,
    this.locationService,
    this.notificationService,
    this.bookingService,
    this.chatService,
    this.chatSocketService,
  });

  final ApiClient? apiClient;
  final TokenStorageService? tokenStorageService;
  final AuthService? authService;
  final PgService? pgService;
  final FavouriteService? favouriteService;
  final UserPreferencesService? preferencesService;
  final PgMapService? pgMapService;
  final LocationService? locationService;
  final NotificationService? notificationService;
  final BookingService? bookingService;
  final ChatService? chatService;
  final ChatSocketService? chatSocketService;

  @override
  State<PgFinderApp> createState() => _PgFinderAppState();
}

class _PgFinderAppState extends State<PgFinderApp> with WidgetsBindingObserver {
  late final ApiClient _apiClient;
  late final TokenStorageService _tokenStorageService;
  late final AuthService _authService;
  late final PgService _pgService;
  late final FavouriteService _favouriteService;
  late final NotificationService _notificationService;
  late final AuthProvider _authProvider;
  late final PgProvider _pgProvider;
  late final FavouriteProvider _favouriteProvider;
  late final OwnerPgProvider _ownerPgProvider;
  late final PgMapProvider _pgMapProvider;
  late final NotificationProvider _notificationProvider;
  late final BookingProvider _bookingProvider;
  late final ChatProvider _chatProvider;
  late final AppRouter _appRouter;
  StreamSubscription<Uri?>? _widgetClickSub;
  String? _pendingNotificationRoute;

  @override
  void initState() {
    super.initState();
    _apiClient = widget.apiClient ?? ApiClient();
    _tokenStorageService = widget.tokenStorageService ?? TokenStorageService();
    _authService = widget.authService ??
        AuthService(
          apiClient: _apiClient,
          tokenStorageService: _tokenStorageService,
        );
    _pgService = widget.pgService ?? PgService(_apiClient);
    _favouriteService =
        widget.favouriteService ?? FavouriteService(_apiClient);
    _notificationService =
        widget.notificationService ?? NotificationService(_apiClient);

    _notificationProvider = NotificationProvider(
      notificationService: _notificationService,
    );
    _authProvider = AuthProvider(
      apiClient: _apiClient,
      authService: _authService,
      onBeforeLogout: _notificationProvider.removeDeviceOnLogout,
    );
    _pgProvider = PgProvider(
      pgService: _pgService,
      preferencesService: widget.preferencesService,
    );
    _favouriteProvider = FavouriteProvider(
      favouriteService: _favouriteService,
    );
    _ownerPgProvider = OwnerPgProvider(pgService: _pgService);
    _pgMapProvider = PgMapProvider(
      pgMapService: widget.pgMapService ?? PgMapService(_apiClient),
      locationService: widget.locationService,
    );
    _bookingProvider = BookingProvider(
      bookingService: widget.bookingService ?? BookingService(_apiClient),
    );
    _chatProvider = ChatProvider(
      chatService: widget.chatService ?? ChatService(_apiClient),
      socketService: widget.chatSocketService,
    );
    _appRouter = AppRouter(_authProvider);

    _authProvider.addListener(_onAuthChanged);
    _appRouter.router.routerDelegate.addListener(_flushPendingNotificationRoute);
    WidgetsBinding.instance.addObserver(this);
    _initHomeWidgetNavigation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final UserModel? user = _authProvider.user;
    if (user == null || !_authProvider.isAuthenticated) return;
    if (user.role == UserRole.owner) {
      _bookingProvider.loadOwnerBookings();
    } else {
      _bookingProvider.loadMyBookings();
    }
  }

  void _initHomeWidgetNavigation() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      HomeWidget.initiallyLaunchedFromHomeWidget()
          .then(_handleHomeWidgetLaunchUri)
          .catchError((_) {});
      _widgetClickSub = HomeWidget.widgetClicked.listen(
        _handleHomeWidgetLaunchUri,
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _handleHomeWidgetLaunchUri(Uri? uri) {
    if (uri == null || !mounted) return;
    _navigateFromNotification(AppRoutes.notifications);
  }

  void _onAuthChanged() {
    final UserModel? user = _authProvider.user;
    if (user != null) {
      _notificationProvider.initForUser(
        userId: user.id,
        onOpenPg: (String pgId) =>
            _navigateFromNotification(AppRoutes.pgDetailsPath(pgId)),
        onOpenOwnerBookings: (String? bookingId) {
          _bookingProvider.loadOwnerBookings();
          _navigateFromNotification(AppRoutes.ownerBookingsPath(bookingId));
        },
        onOpenMyBookings: () {
          _bookingProvider.loadMyBookings();
          _navigateFromNotification(AppRoutes.myBookings);
        },
        onOpenChat: (String conversationId) {
          _chatProvider.loadConversations();
          _navigateFromNotification(AppRoutes.chatThreadPath(conversationId));
        },
        onOpenNotifications: () =>
            _navigateFromNotification(AppRoutes.notifications),
        shouldSuppressForegroundNotification: (Map<String, dynamic> data) {
          final String? type = data['type']?.toString();
          final String? conversationId = data['conversationId']?.toString();
          return type == 'chat_message' &&
              conversationId != null &&
              conversationId.isNotEmpty &&
              _chatProvider.activeConversationId == conversationId;
        },
        onForegroundNotification: (Map<String, dynamic> data) {
          if (!mounted || !_authProvider.isAuthenticated) return;
          final String? type = data['type']?.toString();
          _notificationProvider.loadNotifications();
          if (type == 'booking_request') {
            _bookingProvider.loadOwnerBookings();
          } else if (type == 'booking_status') {
            _bookingProvider.loadMyBookings();
          } else if (type == 'chat_message') {
            _chatProvider.loadConversations();
          }
        },
      );
      _bookingProvider.initForUser(user);
      final bool enableRealtimeSocket =
          widget.chatSocketService != null || widget.apiClient == null;
      _chatProvider.initForUser(
        userId: user.id,
        tokenProvider: _tokenStorageService.getToken,
        enableSocket: enableRealtimeSocket,
      );
    } else {
      _pendingNotificationRoute = null;
      _notificationProvider.reset();
      _bookingProvider.reset();
      _chatProvider.reset();
    }
  }

  void _navigateFromNotification(String route) {
    final Uri currentUri =
        _appRouter.router.routerDelegate.currentConfiguration.uri;
    final String currentPath = currentUri.path;
    if (currentPath.isEmpty ||
        currentPath == AppRoutes.splash ||
        !_authProvider.isAuthenticated) {
      _pendingNotificationRoute = route;
      return;
    }

    _notificationProvider.loadNotifications();
    if (currentUri.toString() == route) return;

    final Uri targetUri = Uri.parse(route);
    if (currentPath == targetUri.path) {
      _appRouter.router.pushReplacement(route);
    } else {
      _appRouter.router.push(route);
    }
  }

  void _flushPendingNotificationRoute() {
    final String? pendingRoute = _pendingNotificationRoute;
    if (pendingRoute == null || !_authProvider.isAuthenticated) return;

    final Uri currentUri =
        _appRouter.router.routerDelegate.currentConfiguration.uri;
    final String currentPath = currentUri.path;
    if (currentPath.isEmpty || currentPath == AppRoutes.splash) return;

    _pendingNotificationRoute = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final Uri postFrameUri =
          _appRouter.router.routerDelegate.currentConfiguration.uri;
      _notificationProvider.loadNotifications();
      if (postFrameUri.toString() == pendingRoute) return;

      final Uri targetUri = Uri.parse(pendingRoute);
      if (postFrameUri.path == targetUri.path) {
        _appRouter.router.pushReplacement(pendingRoute);
      } else {
        _appRouter.router.push(pendingRoute);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetClickSub?.cancel();
    _authProvider.removeListener(_onAuthChanged);
    _appRouter.router.routerDelegate
        .removeListener(_flushPendingNotificationRoute);
    _authProvider.dispose();
    _pgProvider.dispose();
    _favouriteProvider.dispose();
    _ownerPgProvider.dispose();
    _pgMapProvider.dispose();
    _bookingProvider.dispose();
    _chatProvider.dispose();
    _notificationProvider.dispose();
    _notificationService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<PgProvider>.value(value: _pgProvider),
        ChangeNotifierProvider<FavouriteProvider>.value(
          value: _favouriteProvider,
        ),
        ChangeNotifierProvider<OwnerPgProvider>.value(value: _ownerPgProvider),
        ChangeNotifierProvider<PgMapProvider>.value(value: _pgMapProvider),
        ChangeNotifierProvider<NotificationProvider>.value(
          value: _notificationProvider,
        ),
        ChangeNotifierProvider<BookingProvider>.value(
          value: _bookingProvider,
        ),
        ChangeNotifierProvider<ChatProvider>.value(
          value: _chatProvider,
        ),
      ],
      child: MaterialApp.router(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _appRouter.router,
      ),
    );
  }
}
