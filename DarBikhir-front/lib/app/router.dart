import 'package:go_router/go_router.dart';

import '../features/auth/models/auth_state.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/visitor/presentation/visitor_dashboard_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const welcome = '/welcome';
  static const profile = '/profile';
  static const visitor = '/visitor';
}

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
        if (location == AppRoutes.splash || location == AppRoutes.welcome) {
          return AppRoutes.profile;
        }
        return null;
      }

      if (location == AppRoutes.splash || location == AppRoutes.profile) {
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
        path: AppRoutes.profile,
        builder: (context, state) => ProfileScreen(controller: authController),
      ),
      GoRoute(
        path: AppRoutes.visitor,
        builder: (context, state) =>
            VisitorDashboardScreen(authController: authController),
      ),
    ],
  );
}
