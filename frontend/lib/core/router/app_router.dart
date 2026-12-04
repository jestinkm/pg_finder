import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/user_role.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/owner_registration_screen.dart';
import '../../features/auth/screens/role_selection_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/user_registration_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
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
        return AppRoutes.welcome;
      }

      if (isAuthenticated && _publicAuthRoutes.contains(location)) {
        return AppRoutes.homeRouteForRole(_authProvider.user!.role);
      }

      if (isAuthenticated &&
          _ownerRoutes.contains(location) &&
          _authProvider.user!.role != UserRole.owner) {
        return AppRoutes.userHome;
      }

      if (isAuthenticated &&
          location == AppRoutes.userHome &&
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
        builder: (BuildContext context, GoRouterState state) =>
            const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.roleSelection,
        builder: (BuildContext context, GoRouterState state) =>
            const RoleSelectionScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.registerUser,
        builder: (BuildContext context, GoRouterState state) =>
            const UserRegistrationScreen(),
      ),
      GoRoute(
        path: AppRoutes.registerOwner,
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerRegistrationScreen(),
      ),
      GoRoute(
        path: AppRoutes.userHome,
        builder: (BuildContext context, GoRouterState state) =>
            const UserShellScreen(),
      ),
      GoRoute(
        path: AppRoutes.pgMap,
        builder: (BuildContext context, GoRouterState state) =>
            const MapScreen(),
      ),
      GoRoute(
        path: AppRoutes.comparePg,
        builder: (BuildContext context, GoRouterState state) =>
            const ComparePgScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (BuildContext context, GoRouterState state) =>
            const NotificationScreen(),
      ),
      GoRoute(
        path: AppRoutes.ownerHome,
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.ownerAddPg,
        builder: (BuildContext context, GoRouterState state) =>
            const AddEditPgScreen(),
      ),
      GoRoute(
        path: AppRoutes.ownerEditPg,
        builder: (BuildContext context, GoRouterState state) {
          final PgModel? existingPg =
              state.extra is PgModel ? state.extra as PgModel : null;
          return AddEditPgScreen(existingPg: existingPg);
        },
      ),
      GoRoute(
        path: AppRoutes.ownerProfile,
        builder: (BuildContext context, GoRouterState state) =>
            const OwnerProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.pgDetails,
        builder: (BuildContext context, GoRouterState state) => PgDetailsScreen(
          pgId: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  );
}
