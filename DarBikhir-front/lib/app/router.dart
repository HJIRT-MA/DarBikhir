import 'package:go_router/go_router.dart';

import '../features/auth/models/auth_state.dart';
import '../features/auth/presentation/about_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/authenticated_shell.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/public_profile_screen.dart';
import '../features/auth/presentation/session_security_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/visitor/presentation/visitor_dashboard_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const welcome = '/welcome';
  static const about = '/about';
  static const visitor = '/visitor';
  static const profile = '/profile';
  static const publicProfile = '/public-profile';
  static const session = '/session';
}

bool _isProtectedRoute(String location) =>
    location == AppRoutes.profile ||
    location == AppRoutes.publicProfile ||
    location == AppRoutes.session;

bool _isPublicAuthRoute(String location) =>
    location == AppRoutes.splash ||
    location == AppRoutes.welcome ||
    location == AppRoutes.about;

GoRouter createAppRouter(AuthController authController) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authController,
    redirect: (context, state) {
      final authState = authController.state;
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.initial ||
          authState.status == AuthStatus.loading) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      if (authState.isAuthenticated) {
        if (_isPublicAuthRoute(location)) {
          return AppRoutes.profile;
        }
        return null;
      }

      if (location == AppRoutes.splash || _isProtectedRoute(location)) {
        return AppRoutes.welcome;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => WelcomeScreen(controller: authController),
      ),
      GoRoute(
        path: AppRoutes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthenticatedShell(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.profile,
            builder: (context, state) =>
                ProfileScreen(controller: authController),
          ),
          GoRoute(
            path: AppRoutes.publicProfile,
            builder: (context, state) =>
                PublicProfileScreen(controller: authController),
          ),
          GoRoute(
            path: AppRoutes.session,
            builder: (context, state) =>
                SessionSecurityScreen(controller: authController),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.visitor,
        builder: (context, state) =>
            VisitorDashboardScreen(authController: authController),
      ),
    ],
  );
}
