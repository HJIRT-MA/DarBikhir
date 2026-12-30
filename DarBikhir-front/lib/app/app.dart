import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_token_storage.dart';
import '../features/ai/data/ai_repository.dart';
import '../features/assistant/data/assistant_repository.dart';
import '../features/assistant/presentation/assistant_controller.dart';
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
    this.aiRepository,
    this.assistantRepository,
    this.exploreSources,
  }) : assert(
          (authController == null) == (listingRepository == null) &&
              (authController == null) == (communityRepository == null) &&
              (authController == null) == (moderationRepository == null) &&
              (authController == null) == (dealRepository == null) &&
              (authController == null) == (notificationRepository == null) &&
              (authController == null) == (proRepository == null) &&
              (authController == null) == (aiRepository == null) &&
              (authController == null) == (assistantRepository == null) &&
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
  final AiRepository? aiRepository;
  final AssistantRepository? assistantRepository;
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
  late final AiRepository _aiRepository;
  late final AssistantRepository _assistantRepository;
  late final ExploreSources _exploreSources;
  late final ExploreController _exploreController;
  late final ExploreMapController _exploreMapController;
  late final AssistantController _assistantController;
  late final UnreadCountController _unreadController;
  late final GoRouter _router;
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
      _aiRepository = widget.aiRepository!;
      _assistantRepository = widget.assistantRepository!;
      _exploreSources = widget.exploreSources!;
    } else {
      _ownsController = true;
      _buildDefaultDependencies();
    }
    _exploreController = ExploreController(repository: _listingRepository);
    _exploreMapController = ExploreMapController(
      sources: _exploreSources,
      aiRepository: _aiRepository,
    );
    _assistantController =
        AssistantController(repository: _assistantRepository);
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
      aiRepository: _aiRepository,
      assistantController: _assistantController,
      exploreController: _exploreController,
      exploreMapController: _exploreMapController,
      exploreSources: _exploreSources,
      unreadController: _unreadController,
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
    );
    _authController = AuthController(repository: repository);
    _listingRepository = ListingRepository(apiClient: apiClient);
    _communityRepository = CommunityRepository(apiClient: apiClient);
    _moderationRepository = ModerationRepository(apiClient: apiClient);
    _dealRepository = DealRepository(apiClient: apiClient);
    _notificationRepository = NotificationRepository(apiClient: apiClient);
    _proRepository = ProRepository(apiClient: apiClient);
    _aiRepository = AiRepository(apiClient: apiClient);
    _assistantRepository = AssistantRepository(apiClient: apiClient);
    _exploreSources = ExploreSources(
      repository: ExploreRepository(apiClient: apiClient),
      places: PlaceRepository(apiClient: apiClient),
      location: const DeviceLocationSource(),
      recentPlaces: StoredRecentPlaces(),
      routes: OsrmRouteSource(),
    );
  }

  void _onAuthChanged() {
    final userId = _authController.state.profile?.id;
    if (userId != _signedInUserId) {
      final wasSignedIn = _signedInUserId != null;
      _signedInUserId = userId;
      _exploreController.onSessionChanged();
      _assistantController.onSessionChanged();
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
    _assistantController.dispose();
    _unreadController.dispose();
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
