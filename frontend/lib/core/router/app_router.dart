import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/user_role.dart';
import '../../features/auth/models/auth_response_model.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/complete_profile_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/owner_registration_screen.dart';
import '../../features/auth/screens/role_selection_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/user_registration_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../../features/bookings/screens/owner_bookings_screen.dart';
import '../../features/bookings/screens/user_bookings_screen.dart';
import '../../features/chat/models/chat_model.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/chat/screens/conversations_screen.dart';
import '../../features/notifications/screens/notification_screen.dart';
import '../../features/owner_dashboard/screens/add_edit_pg_screen.dart';
import '../../features/owner_dashboard/screens/owner_dashboard_screen.dart';
import '../../features/owner_dashboard/screens/owner_profile_screen.dart';
import '../../features/pg_listings/models/pg_model.dart';
import '../../features/pg_listings/screens/compare_pg_screen.dart';
import '../../features/pg_listings/screens/pg_details_screen.dart';
import '../../features/pg_listings/screens/user_shell_screen.dart';
import '../../features/pg_map/screens/map_screen.dart';
import 'app_routes.dart';

class AppRouter {
  AppRouter(this._authProvider);

  final AuthProvider _authProvider;

  /// Navigates with [GoRouter.go] only if [GoRouter] has not already moved to
  /// [target] via its `refreshListenable` redirect, preventing duplicate
  /// dashboard or auth-screen openings.
  static void navigateIfNeeded(BuildContext context, String target) {
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router == null) return;
    final String currentPath =
        router.routerDelegate.currentConfiguration.uri.path;
    if (currentPath != target) {
      router.go(target);
    }
  }

  static const Set<String> _publicAuthRoutes = <String>{
    AppRoutes.welcome,
    AppRoutes.roleSelection,
    AppRoutes.login,
    AppRoutes.registerUser,
    AppRoutes.registerOwner,
  };

  static const Set<String> _ownerRoutes = <String>{
    AppRoutes.ownerHome,
    AppRoutes.ownerAddPg,
    AppRoutes.ownerEditPg,
    AppRoutes.ownerProfile,
    AppRoutes.ownerBookings,
  };

  static const Set<String> _userOnlyRoutes = <String>{
    AppRoutes.userHome,
    AppRoutes.myBookings,
  };

  late final GoRouter router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: _authProvider,
    redirect: (BuildContext context, GoRouterState state) {
      final String location = state.matchedLocation;

      if (location == AppRoutes.splash) {
        return null;
      }

      final bool isAuthenticated = _authProvider.isAuthenticated;

      if (!isAuthenticated && !_publicAuthRoutes.contains(location)) {
        return AppRoutes.login;
      }

      if (isAuthenticated) {
        final bool incompleteProfile = _authProvider.user!.isProfileIncomplete;
        if (incompleteProfile && location != AppRoutes.completeProfile) {
          return AppRoutes.completeProfile;
        }
        if (!incompleteProfile &&
            (_publicAuthRoutes.contains(location) ||
                location == AppRoutes.completeProfile)) {
          return AppRoutes.homeRouteForRole(_authProvider.user!.role);
        }
      }

      if (isAuthenticated &&
          _ownerRoutes.contains(location) &&
          _authProvider.user!.role != UserRole.owner) {
        return AppRoutes.userHome;
      }

      if (isAuthenticated &&
          _userOnlyRoutes.contains(location) &&
          _authProvider.user!.role != UserRole.user) {
        return AppRoutes.ownerHome;
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const WelcomeScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.roleSelection,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const RoleSelectionScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.registerUser,
        pageBuilder: (BuildContext context, GoRouterState state) {
          final GoogleSignUpPrefill? prefill =
              state.extra is GoogleSignUpPrefill
                  ? state.extra as GoogleSignUpPrefill
                  : null;
          return _buildTransitionPage(
            key: state.pageKey,
            child: UserRegistrationScreen(googlePrefill: prefill),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.registerOwner,
        pageBuilder: (BuildContext context, GoRouterState state) {
          final GoogleSignUpPrefill? prefill =
              state.extra is GoogleSignUpPrefill
                  ? state.extra as GoogleSignUpPrefill
                  : null;
          return _buildTransitionPage(
            key: state.pageKey,
            child: OwnerRegistrationScreen(googlePrefill: prefill),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.completeProfile,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const CompleteProfileScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.userHome,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const UserShellScreen(),
          beginOffset: const Offset(0, 0.03),
        ),
      ),
      GoRoute(
        path: AppRoutes.pgMap,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const MapScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.comparePg,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const ComparePgScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const NotificationScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.myBookings,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const UserBookingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.conversations,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const ConversationsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.chatThread,
        pageBuilder: (BuildContext context, GoRouterState state) {
          final ConversationModel? conv = state.extra is ConversationModel
              ? state.extra as ConversationModel
              : null;
          return _buildTransitionPage(
            key: state.pageKey,
            child: ChatScreen(
              conversationId: state.pathParameters['conversationId'] ?? '',
              initialConversation: conv,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.ownerHome,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const OwnerDashboardScreen(),
          beginOffset: const Offset(0, 0.03),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerAddPg,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const AddEditPgScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerEditPg,
        pageBuilder: (BuildContext context, GoRouterState state) {
          final PgModel? existingPg =
              state.extra is PgModel ? state.extra as PgModel : null;
          return _buildTransitionPage(
            key: state.pageKey,
            child: AddEditPgScreen(existingPg: existingPg),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.ownerProfile,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: const OwnerProfileScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerBookings,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: OwnerBookingsScreen(
            highlightedBookingId: state.uri.queryParameters['bookingId'],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.pgDetails,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            _buildTransitionPage(
          key: state.pageKey,
          child: PgDetailsScreen(
            pgId: state.pathParameters['id'] ?? '',
            heroTag: state.uri.queryParameters['heroTag'],
          ),
        ),
      ),
    ],
  );

  static CustomTransitionPage<void> _buildTransitionPage({
    required LocalKey key,
    required Widget child,
    Offset beginOffset = const Offset(0.06, 0),
  }) {
    return CustomTransitionPage<void>(
      key: key,
      child: child,
      transitionDuration: const Duration(milliseconds: 230),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget pageChild,
      ) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return pageChild;
        }
        final CurvedAnimation curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curve,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: beginOffset,
              end: Offset.zero,
            ).animate(curve),
            child: pageChild,
          ),
        );
      },
    );
  }
}
