import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../features/ai/data/ai_repository.dart';
import '../features/ai/presentation/ai_search_screen.dart';
import '../features/auth/models/auth_state.dart';
import '../features/auth/presentation/about_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/public_profile_screen.dart';
import '../features/auth/presentation/session_security_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/community/data/community_repository.dart';
import '../features/community/presentation/communities_screen.dart';
import '../features/community/presentation/community_posts_screen.dart';
import '../features/community/presentation/post_detail_screen.dart';
import '../features/community/presentation/post_form_screen.dart';
import '../features/deal/data/deal_repository.dart';
import '../features/deal/presentation/chat_screen.dart';
import '../features/deal/presentation/conversations_screen.dart';
import '../features/explore/data/explore_sources.dart';
import '../features/explore/models/explore.dart';
import '../features/explore/presentation/explore_actions.dart';
import '../features/explore/presentation/explore_map_controller.dart';
import '../features/explore/presentation/explore_map_screen.dart';
import '../features/explore/presentation/place_picker_screen.dart';
import '../features/listings/data/listing_repository.dart';
import '../features/listings/presentation/explore_screen.dart';
import '../features/listings/presentation/favorites_screen.dart';
import '../features/listings/presentation/listing_detail_screen.dart';
import '../features/listings/presentation/listing_form_screen.dart';
import '../features/listings/presentation/listing_list_controller.dart';
import '../features/listings/presentation/my_listings_screen.dart';
import '../features/moderation/data/moderation_repository.dart';
import '../features/moderation/presentation/moderation_screen.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/notifications/presentation/notification_controllers.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/pro/data/pro_repository.dart';
import '../features/pro/presentation/pro_screen.dart';
import '../features/pro/presentation/professional_profile_screen.dart';
import '../features/pro/presentation/semsar_application_screen.dart';
import '../features/pro/presentation/semsar_page_screen.dart';
import '../features/pro/presentation/verifications_screen.dart';
import '../features/splash/splash_screen.dart';
import 'app_shell.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const welcome = '/welcome';
  static const about = '/about';
  static const explore = '/explore';
  static const listings = '/listings';
  static const aiSearch = '/ai-search';
  static const community = '/community';
  static const favorites = '/favorites';
  static const myListings = '/my-listings';
  static const newListing = '/my-listings/new';
  static const profile = '/profile';
  static const publicProfile = '/public-profile';
  static const session = '/session';
  static const moderation = '/moderation';
  static const messages = '/messages';
  static const notifications = '/notifications';
  static const semsarApplication = '/semsar-application';
  static const verifications = '/admin/verifications';
  static const pro = '/pro';
  static const proProfile = '/pro/profile';

  static String listing(String id) => '/listings/$id';

  static String editListing(String id) => '/my-listings/$id/edit';

  static String communityPosts(String slug) => '/community/$slug';

  static String newPost(String slug) => '/community/$slug/new';

  static String post(String id) => '/posts/$id';

  static String editPost(String id) => '/posts/$id/edit';

  static String conversation(String id) => '$messages/$id';

  static String semsar(String userId) => '/semsars/$userId';
}

bool _isPublisherRoute(String location) =>
    location == AppRoutes.myListings ||
    location.startsWith('${AppRoutes.myListings}/');

bool _isProRoute(String location) =>
    location == AppRoutes.pro || location.startsWith('${AppRoutes.pro}/');

bool _isAdminRoute(String location) =>
    location == AppRoutes.moderation || location == AppRoutes.verifications;

bool _isPostFormRoute(String location) =>
    (location.startsWith('${AppRoutes.community}/') &&
        location.endsWith('/new')) ||
    (location.startsWith('/posts/') && location.endsWith('/edit'));

bool _isProtectedRoute(String location) =>
    location == AppRoutes.profile ||
    location == AppRoutes.publicProfile ||
    location == AppRoutes.session ||
    location == AppRoutes.notifications ||
    location == AppRoutes.aiSearch ||
    location == AppRoutes.semsarApplication ||
    location == AppRoutes.messages ||
    location.startsWith('${AppRoutes.messages}/') ||
    _isPostFormRoute(location) ||
    _isPublisherRoute(location) ||
    _isProRoute(location) ||
    _isAdminRoute(location);

bool _isPublicAuthRoute(String location) =>
    location == AppRoutes.splash ||
    location == AppRoutes.welcome ||
    location == AppRoutes.about;

GoRouter createAppRouter({
  required AuthController authController,
  required ListingRepository listingRepository,
  required CommunityRepository communityRepository,
  required ModerationRepository moderationRepository,
  required DealRepository dealRepository,
  required NotificationRepository notificationRepository,
  required ProRepository proRepository,
  required AiRepository aiRepository,
  required ExploreController exploreController,
  required ExploreMapController exploreMapController,
  required ExploreSources exploreSources,
  required UnreadCountController unreadController,
}) {
  Future<ChosenPlace?> pickPlace(
    BuildContext context, {
    LatLng? current,
    required String city,
    required String district,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlacePickerScreen(
            sources: exploreSources,
            current: current,
            city: city,
            district: district,
          ),
        ),
      );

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
          // A suspended member first sees the status of the account.
          return authState.profile!.isSuspended
              ? AppRoutes.profile
              : AppRoutes.explore;
        }
        if (_isPublisherRoute(location) &&
            !authState.profile!.canPublishListings) {
          return AppRoutes.profile;
        }
        if (_isAdminRoute(location) && !authState.profile!.canModerate) {
          return AppRoutes.profile;
        }
        if (_isProRoute(location) && !authState.profile!.isSemsar) {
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
      GoRoute(
        path: AppRoutes.explore,
        builder: (context, state) => ExploreMapScreen(
          controller: exploreMapController,
          places: exploreSources.places,
          actions: ExploreActions(
            authController: authController,
            listingRepository: listingRepository,
            dealRepository: dealRepository,
            mapController: exploreMapController,
            listController: exploreController,
          ),
          authController: authController,
          unreadController: unreadController,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          currentLocation: state.matchedLocation,
          authController: authController,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.listings,
            builder: (context, state) => ExploreScreen(
              controller: exploreController,
              repository: listingRepository,
              authController: authController,
              unreadController: unreadController,
            ),
          ),
          GoRoute(
            path: AppRoutes.community,
            builder: (context, state) =>
                CommunitiesScreen(repository: communityRepository),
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
          pickPlace: pickPlace,
        ),
      ),
      GoRoute(
        path: '${AppRoutes.myListings}/:id/edit',
        builder: (context, state) => ListingFormScreen(
          listingId: state.pathParameters['id']!,
          repository: listingRepository,
          exploreController: exploreController,
          pickPlace: pickPlace,
        ),
      ),
      GoRoute(
        path: '/listings/:id',
        builder: (context, state) => ListingDetailScreen(
          listingId: state.pathParameters['id']!,
          repository: listingRepository,
          exploreController: exploreController,
          authController: authController,
          moderationRepository: moderationRepository,
          dealRepository: dealRepository,
        ),
      ),
      GoRoute(
        path: '${AppRoutes.community}/:slug',
        builder: (context, state) => CommunityPostsScreen(
          slug: state.pathParameters['slug']!,
          repository: communityRepository,
          authController: authController,
        ),
      ),
      GoRoute(
        path: '${AppRoutes.community}/:slug/new',
        builder: (context, state) => PostFormScreen.create(
          slug: state.pathParameters['slug']!,
          repository: communityRepository,
        ),
      ),
      GoRoute(
        path: '/posts/:id',
        builder: (context, state) => PostDetailScreen(
          postId: state.pathParameters['id']!,
          repository: communityRepository,
          moderationRepository: moderationRepository,
          authController: authController,
        ),
      ),
      GoRoute(
        path: '/posts/:id/edit',
        builder: (context, state) => PostFormScreen.edit(
          postId: state.pathParameters['id']!,
          repository: communityRepository,
        ),
      ),
      GoRoute(
        path: AppRoutes.moderation,
        builder: (context, state) =>
            ModerationScreen(repository: moderationRepository),
      ),
      GoRoute(
        path: AppRoutes.messages,
        builder: (context, state) =>
            ConversationsScreen(repository: dealRepository),
      ),
      GoRoute(
        path: '${AppRoutes.messages}/:id',
        builder: (context, state) => ChatScreen(
          key: ValueKey(state.pathParameters['id']),
          conversationId: state.pathParameters['id']!,
          repository: dealRepository,
          unreadController: unreadController,
        ),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => NotificationsScreen(
          repository: notificationRepository,
          unreadController: unreadController,
        ),
      ),
      GoRoute(
        path: AppRoutes.semsarApplication,
        builder: (context, state) => SemsarApplicationScreen(
          repository: proRepository,
          authController: authController,
        ),
      ),
      GoRoute(
        path: AppRoutes.verifications,
        builder: (context, state) =>
            VerificationsScreen(repository: proRepository),
      ),
      GoRoute(
        path: AppRoutes.pro,
        builder: (context, state) => ProScreen(
          repository: proRepository,
          listingRepository: listingRepository,
          dealRepository: dealRepository,
        ),
      ),
      GoRoute(
        path: AppRoutes.proProfile,
        builder: (context, state) =>
            ProfessionalProfileScreen(repository: proRepository),
      ),
      GoRoute(
        path: '/semsars/:id',
        builder: (context, state) => SemsarPageScreen(
          key: ValueKey(state.pathParameters['id']),
          userId: state.pathParameters['id']!,
          repository: proRepository,
        ),
      ),
      GoRoute(
        path: AppRoutes.aiSearch,
        builder: (context, state) => AiSearchScreen(
          repository: aiRepository,
          listingRepository: listingRepository,
          authController: authController,
          exploreController: exploreController,
        ),
      ),
    ],
  );
}
