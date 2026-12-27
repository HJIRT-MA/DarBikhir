import 'package:go_router/go_router.dart';

import '../features/auth/models/auth_state.dart';
import '../features/auth/presentation/about_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/public_profile_screen.dart';
import '../features/auth/presentation/session_security_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/listings/data/listing_repository.dart';
import '../features/listings/presentation/explore_screen.dart';
import '../features/listings/presentation/favorites_screen.dart';
import '../features/listings/presentation/listing_detail_screen.dart';
import '../features/listings/presentation/listing_form_screen.dart';
import '../features/listings/presentation/listing_list_controller.dart';
import '../features/listings/presentation/my_listings_screen.dart';
import '../features/splash/splash_screen.dart';
import 'app_shell.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const welcome = '/welcome';
  static const about = '/about';
  static const explore = '/explore';
  static const favorites = '/favorites';
  static const myListings = '/my-listings';
  static const newListing = '/my-listings/new';
  static const profile = '/profile';
  static const publicProfile = '/public-profile';
  static const session = '/session';

  static String listing(String id) => '/listings/$id';

  static String editListing(String id) => '/my-listings/$id/edit';
}

bool _isPublisherRoute(String location) =>
    location == AppRoutes.myListings ||
    location.startsWith('${AppRoutes.myListings}/');

bool _isProtectedRoute(String location) =>
    location == AppRoutes.profile ||
    location == AppRoutes.publicProfile ||
    location == AppRoutes.session ||
    _isPublisherRoute(location);

bool _isPublicAuthRoute(String location) =>
    location == AppRoutes.splash ||
    location == AppRoutes.welcome ||
    location == AppRoutes.about;

GoRouter createAppRouter({
  required AuthController authController,
  required ListingRepository listingRepository,
  required ExploreController exploreController,
}) {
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
        if (_isPublisherRoute(location) &&
            !authState.profile!.canPublishListings) {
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
        builder: (context, state, child) => AppShell(
          currentLocation: state.matchedLocation,
          authController: authController,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.explore,
            builder: (context, state) => ExploreScreen(
              controller: exploreController,
              repository: listingRepository,
              authController: authController,
            ),
          ),
          GoRoute(
            path: AppRoutes.favorites,
            builder: (context, state) => FavoritesScreen(
              repository: listingRepository,
              exploreController: exploreController,
              authController: authController,
            ),
          ),
          GoRoute(
            path: AppRoutes.myListings,
            builder: (context, state) => MyListingsScreen(
              repository: listingRepository,
              exploreController: exploreController,
            ),
          ),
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
        path: AppRoutes.newListing,
        builder: (context, state) => ListingFormScreen(
          repository: listingRepository,
          exploreController: exploreController,
        ),
      ),
      GoRoute(
        path: '${AppRoutes.myListings}/:id/edit',
        builder: (context, state) => ListingFormScreen(
          listingId: state.pathParameters['id']!,
          repository: listingRepository,
          exploreController: exploreController,
        ),
      ),
      GoRoute(
        path: '/listings/:id',
        builder: (context, state) => ListingDetailScreen(
          listingId: state.pathParameters['id']!,
          repository: listingRepository,
          exploreController: exploreController,
          authController: authController,
        ),
      ),
    ],
  );
}
