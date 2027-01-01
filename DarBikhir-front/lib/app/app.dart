import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_token_storage.dart';
import '../features/dar_ai/data/dar_ai_repository.dart';
import '../features/dar_ai/presentation/dar_ai_controller.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/auth_service_factory.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/community/data/community_repository.dart';
import '../features/deal/data/deal_repository.dart';
import '../features/explore/data/explore_repository.dart';
import '../features/explore/data/explore_sources.dart';
import '../features/explore/data/location_source.dart';
import '../features/explore/data/place_repository.dart';
import '../features/explore/data/recent_places.dart';
import '../features/explore/data/route_source.dart';
import '../features/explore/presentation/explore_map_controller.dart';
import '../features/listings/data/listing_repository.dart';
import '../features/listings/presentation/listing_list_controller.dart';
import '../features/moderation/data/moderation_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/notifications/presentation/notification_controllers.dart';
import '../features/pro/data/pro_repository.dart';
import 'router.dart';
import 'theme.dart';

class DarBikhirApp extends StatefulWidget {
  /// Tests inject all the dependencies; the real app builds them from its configuration.
  const DarBikhirApp({
    super.key,
    this.authController,
    this.listingRepository,
    this.communityRepository,
    this.moderationRepository,
    this.dealRepository,
    this.notificationRepository,
    this.proRepository,
    this.darAiRepository,
    this.exploreSources,
  }) : assert(
          (authController == null) == (listingRepository == null) &&
              (authController == null) == (communityRepository == null) &&
              (authController == null) == (moderationRepository == null) &&
              (authController == null) == (dealRepository == null) &&
              (authController == null) == (notificationRepository == null) &&
              (authController == null) == (proRepository == null) &&
              (authController == null) == (darAiRepository == null) &&
              (authController == null) == (exploreSources == null),
          'Provide all the dependencies or none',
        );

  final AuthController? authController;
  final ListingRepository? listingRepository;
  final CommunityRepository? communityRepository;
  final ModerationRepository? moderationRepository;
  final DealRepository? dealRepository;
  final NotificationRepository? notificationRepository;
  final ProRepository? proRepository;
  final DarAiRepository? darAiRepository;
  final ExploreSources? exploreSources;

  @override
  State<DarBikhirApp> createState() => _DarBikhirAppState();
}

class _DarBikhirAppState extends State<DarBikhirApp> {
  late final AuthController _authController;
  late final ListingRepository _listingRepository;
  late final CommunityRepository _communityRepository;
  late final ModerationRepository _moderationRepository;
  late final DealRepository _dealRepository;
  late final NotificationRepository _notificationRepository;
  late final ProRepository _proRepository;
  late final DarAiRepository _darAiRepository;
  late final ExploreSources _exploreSources;
  late final ExploreController _exploreController;
  late final ExploreMapController _exploreMapController;
  late final DarAiController _darAiController;
  late final UnreadCountController _unreadController;
  late final GoRouter _router;

  /// The tabs stay alive: they read their lists again after a change made in another tab.
  final _changes = ValueNotifier(0);
  bool _ownsController = false;
  String? _signedInUserId;

  @override
  void initState() {
    super.initState();
    if (widget.authController != null) {
      _authController = widget.authController!;
      _listingRepository = widget.listingRepository!;
      _communityRepository = widget.communityRepository!;
      _moderationRepository = widget.moderationRepository!;
      _dealRepository = widget.dealRepository!;
      _notificationRepository = widget.notificationRepository!;
      _proRepository = widget.proRepository!;
      _darAiRepository = widget.darAiRepository!;
      _exploreSources = widget.exploreSources!;
    } else {
      _ownsController = true;
      _buildDefaultDependencies();
    }
    _exploreController = ExploreController(repository: _listingRepository);
    _exploreMapController = ExploreMapController(sources: _exploreSources);
    _darAiController = DarAiController(
      repository: _darAiRepository,
      listings: _listingRepository,
      isSignedIn: () => _authController.state.isAuthenticated,
      onActionDone: _onDarAiAction,
    );
    _unreadController =
        UnreadCountController(repository: _notificationRepository);
    _router = createAppRouter(
      authController: _authController,
      listingRepository: _listingRepository,
      communityRepository: _communityRepository,
      moderationRepository: _moderationRepository,
      dealRepository: _dealRepository,
      notificationRepository: _notificationRepository,
      proRepository: _proRepository,
      darAiController: _darAiController,
      exploreController: _exploreController,
      exploreMapController: _exploreMapController,
      exploreSources: _exploreSources,
      unreadController: _unreadController,
      changes: _changes,
    );
    _authController.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authController.initialize();
    });
  }

  void _buildDefaultDependencies() {
    final config = AppConfig.fromEnvironment()..validate();
    final tokenStorage = SecureTokenStorage();
    final authService = createAuthService(config);

    late final ApiClient apiClient;
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: tokenStorage,
      apiClientProvider: () => apiClient,
    );
    apiClient = ApiClient(
      config: config,
      tokenStorage: tokenStorage,
      onRefreshToken: repository.refreshSession,
      onChanged: () => _changes.value++,
    );
    _authController = AuthController(repository: repository);
    _listingRepository = ListingRepository(apiClient: apiClient);
    _communityRepository = CommunityRepository(apiClient: apiClient);
    _moderationRepository = ModerationRepository(apiClient: apiClient);
    _dealRepository = DealRepository(apiClient: apiClient);
    _notificationRepository = NotificationRepository(apiClient: apiClient);
    _proRepository = ProRepository(apiClient: apiClient);
    _darAiRepository = DarAiRepository(apiClient: apiClient);
    _exploreSources = ExploreSources(
      repository: ExploreRepository(apiClient: apiClient),
      places: PlaceRepository(apiClient: apiClient),
      location: const DeviceLocationSource(),
      recentPlaces: StoredRecentPlaces(),
      routes: OsrmRouteSource(),
    );
  }

  /// DarAI acts through the server, so the app reads again what changed.
  void _onDarAiAction(String action) {
    _changes.value++;
    if (action == 'BECOME_OWNER' || action == 'EDIT_PROFILE') {
      _authController.refreshProfile();
    } else if (action.endsWith('_LISTING') ||
        action.endsWith('_DRAFT') ||
        action.endsWith('_FAVORITE')) {
      _exploreController.markStale();
    }
  }

  void _onAuthChanged() {
    final userId = _authController.state.profile?.id;
    if (userId != _signedInUserId) {
      final wasSignedIn = _signedInUserId != null;
      _signedInUserId = userId;
      _exploreController.onSessionChanged();
      _darAiController.onSessionChanged();
      _exploreMapController.onSessionChanged(wasSignedIn: wasSignedIn);
      _unreadController.onSessionChanged(isSignedIn: userId != null);
    }
  }

  @override
  void dispose() {
    _authController.removeListener(_onAuthChanged);
    _router.dispose();
    _exploreController.dispose();
    _exploreMapController.dispose();
    _darAiController.dispose();
    _unreadController.dispose();
    _changes.dispose();
    if (_ownsController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'DarBikhir',
      debugShowCheckedModeBanner: false,
      theme: DarBikhirTheme.light(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _router,
      // Dark clock and icons, except on the screens that ask for light ones.
      builder: (context, child) => AnnotatedRegion(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: child!,
      ),
    );
  }
}
