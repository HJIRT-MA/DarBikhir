import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../features/dar_ai/presentation/dar_ai_controller.dart';
import '../features/dar_ai/presentation/dar_ai_screen.dart';
import '../features/auth/models/auth_state.dart';
import '../features/auth/presentation/about_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/public_profile_screen.dart';
import '../features/auth/presentation/session_security_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/community/data/community_repository.dart';
import '../features/community/models/community.dart';
import '../features/community/presentation/blocked_members_screen.dart';
import '../features/community/presentation/communities_screen.dart';
import '../features/community/presentation/community_form_screen.dart';
import '../features/community/presentation/community_moderation_screen.dart';
import '../features/community/presentation/community_posts_screen.dart';
import '../features/community/presentation/community_search_screen.dart';
import '../features/community/presentation/member_screen.dart';
import '../features/community/presentation/post_detail_screen.dart';
import '../features/community/presentation/post_form_screen.dart';
import '../features/community/presentation/saved_posts_screen.dart';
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
  static const darAi = '/dar-ai';
  static const community = '/community';
  static const communitySearch = '/community-search';
  static const newCommunity = '/new-community';
  static const newPostAnywhere = '/new-post';
  static const savedPosts = '/saved-posts';
  static const blockedMembers = '/blocked-members';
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

  /// Signs in, then opens [next] instead of the first screen.
  static String signIn(String next) =>
      Uri(path: welcome, queryParameters: {'next': next}).toString();

  static String listing(String id) => '/listings/$id';

  static String editListing(String id) => '/my-listings/$id/edit';

  static String communityPosts(String slug) => '/community/$slug';

  static String editCommunity(String slug) => '/community/$slug/edit';

  static String moderateCommunity(String slug) => '/community/$slug/moderation';

  static String newPost(String slug) => '/community/$slug/new';

  static String newPostAbout(String listingId) =>
      '$newPostAnywhere?listing=$listingId';

  static String member(String id) => '/members/$id';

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

/// Writing, moderating and personal lists. The rest of the communities is public.
bool _isCommunityMemberRoute(String location) =>
    location == AppRoutes.newCommunity ||
    location == AppRoutes.newPostAnywhere ||
    location == AppRoutes.savedPosts ||
    location == AppRoutes.blockedMembers ||
    // Everything under a community, except the community itself.
    (location.startsWith('${AppRoutes.community}/') &&
        location.split('/').length > 3) ||
    (location.startsWith('/posts/') && location.endsWith('/edit'));

bool _isProtectedRoute(String location) =>
    location == AppRoutes.profile ||
    location == AppRoutes.publicProfile ||
    location == AppRoutes.session ||
    location == AppRoutes.notifications ||
    location == AppRoutes.semsarApplication ||
    location == AppRoutes.messages ||
    location.startsWith('${AppRoutes.messages}/') ||
    _isCommunityMemberRoute(location) ||
    _isPublisherRoute(location) ||
    _isProRoute(location) ||
    _isAdminRoute(location);

bool _isPublicAuthRoute(String location) =>
    location == AppRoutes.splash ||
    location == AppRoutes.welcome ||
    location == AppRoutes.about;

/// Only a page of the app that is not about signing in.
String? _nextOf(Uri uri) {
  final next = uri.queryParameters['next'];
  if (next == null || !next.startsWith('/') || next.startsWith('//')) {
    return null;
  }
  return _isPublicAuthRoute(Uri.parse(next).path) ? null : next;
}

GoRouter createAppRouter({
  required AuthController authController,
  required ListingRepository listingRepository,
  required CommunityRepository communityRepository,
  required ModerationRepository moderationRepository,
  required DealRepository dealRepository,
  required NotificationRepository notificationRepository,
  required ProRepository proRepository,
  required DarAiController darAiController,
  required ExploreController exploreController,
  required ExploreMapController exploreMapController,
  required ExploreSources exploreSources,
  required UnreadCountController unreadController,
  required ValueListenable<int> changes,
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

  // The page to open once the session is known: a shared link, or what the member wanted before signing in.
  String? wantedLocation;

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authController,
    redirect: (context, state) {
      final authState = authController.state;
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.initial ||
          authState.status == AuthStatus.loading) {
        if (!_isPublicAuthRoute(location)) {
          wantedLocation = state.uri.toString();
        } else if (location == AppRoutes.welcome) {
          wantedLocation = _nextOf(state.uri);
        }
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      final wanted = wantedLocation;
      wantedLocation = null;
      if (location == AppRoutes.splash &&
          wanted != null &&
          !(authState.profile?.isSuspended ?? false)) {
        // The rules below are then applied to this page.
        return wanted;
      }

      if (authState.isAuthenticated) {
        if (_isPublicAuthRoute(location)) {
          // A suspended member first sees the status of the account.
          return authState.profile!.isSuspended
              ? AppRoutes.profile
              : _nextOf(state.uri) ?? AppRoutes.explore;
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

      if (location == AppRoutes.splash) return AppRoutes.welcome;
      if (_isProtectedRoute(location)) {
        return AppRoutes.signIn(state.uri.toString());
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
        builder: (context, state) => PopScope(
          // A visitor who does not sign in goes back to the map, not out of the app.
          canPop: _nextOf(state.uri) == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) context.go(AppRoutes.explore);
          },
          child: WelcomeScreen(controller: authController),
        ),
      ),
      GoRoute(
        path: AppRoutes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      // A page opened from another one stays in the tab where it was opened.
      StatefulShellRoute(
        builder: (context, state, navigation) => AppShell(
          location: state.uri.path,
          navigation: navigation,
          authController: authController,
          unreadController: unreadController,
        ),
        navigatorContainerBuilder: (context, navigation, children) => AppTabs(
          currentIndex: navigation.currentIndex,
          changes: changes,
          children: children,
        ),
        branches: [
          // Explorer
          StatefulShellBranch(
            routes: [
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
                path: '/semsars/:id',
                builder: (context, state) => SemsarPageScreen(
                  key: ValueKey(state.pathParameters['id']),
                  userId: state.pathParameters['id']!,
                  repository: proRepository,
                ),
              ),
            ],
          ),
          // Communautés
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.community,
                builder: (context, state) => CommunitiesScreen(
                  repository: communityRepository,
                  authController: authController,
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
                  listingRepository: listingRepository,
                ),
              ),
              GoRoute(
                path: '${AppRoutes.community}/:slug/edit',
                builder: (context, state) => CommunityFormScreen(
                  slug: state.pathParameters['slug']!,
                  repository: communityRepository,
                ),
              ),
              GoRoute(
                path: '${AppRoutes.community}/:slug/moderation',
                builder: (context, state) => CommunityModerationScreen(
                  slug: state.pathParameters['slug']!,
                  repository: communityRepository,
                  moderationRepository: moderationRepository,
                ),
              ),
              GoRoute(
                path: AppRoutes.newCommunity,
                builder: (context, state) => CommunityFormScreen(
                  draft: state.extra as CommunityDraft?,
                  repository: communityRepository,
                ),
              ),
              GoRoute(
                path: AppRoutes.newPostAnywhere,
                builder: (context, state) => PostFormScreen.create(
                  listingId: state.uri.queryParameters['listing'],
                  repository: communityRepository,
                  listingRepository: listingRepository,
                ),
              ),
              GoRoute(
                path: AppRoutes.communitySearch,
                builder: (context, state) => CommunitySearchScreen(
                  repository: communityRepository,
                  authController: authController,
                ),
              ),
              GoRoute(
                path: AppRoutes.savedPosts,
                builder: (context, state) => SavedPostsScreen(
                  repository: communityRepository,
                  authController: authController,
                ),
              ),
              GoRoute(
                path: AppRoutes.blockedMembers,
                builder: (context, state) =>
                    BlockedMembersScreen(repository: communityRepository),
              ),
              GoRoute(
                path: '/members/:id',
                builder: (context, state) => MemberScreen(
                  // Opening another member from this screen starts a new one.
                  key: ValueKey(state.pathParameters['id']),
                  memberId: state.pathParameters['id']!,
                  repository: communityRepository,
                  authController: authController,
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
                  listingRepository: listingRepository,
                ),
              ),
            ],
          ),
          // DarAI
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.darAi,
                builder: (context, state) => DarAiScreen(
                  controller: darAiController,
                  firstQuestion: state.extra as String?,
                  listingRepository: listingRepository,
                  mapController: exploreMapController,
                  pickPlace: pickPlace,
                ),
              ),
            ],
          ),
          // Messages
          StatefulShellBranch(
            routes: [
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
            ],
          ),
          // Compte
          StatefulShellBranch(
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
              GoRoute(
                path: AppRoutes.notifications,
                builder: (context, state) => NotificationsScreen(
                  repository: notificationRepository,
                  unreadController: unreadController,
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
                  authController: authController,
                ),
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
                path: AppRoutes.semsarApplication,
                builder: (context, state) => SemsarApplicationScreen(
                  repository: proRepository,
                  authController: authController,
                ),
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
                path: AppRoutes.moderation,
                builder: (context, state) =>
                    ModerationScreen(repository: moderationRepository),
              ),
              GoRoute(
                path: AppRoutes.verifications,
                builder: (context, state) =>
                    VerificationsScreen(repository: proRepository),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
