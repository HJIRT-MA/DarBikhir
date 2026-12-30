import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/ai/data/ai_repository.dart';
import 'package:darbikhir_front/features/ai/models/ai_search.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/assistant/data/assistant_repository.dart';
import 'package:darbikhir_front/features/assistant/models/assistant.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/community/data/community_repository.dart';
import 'package:darbikhir_front/features/community/models/community.dart';
import 'package:darbikhir_front/features/community/models/post.dart';
import 'package:darbikhir_front/features/deal/data/deal_repository.dart';
import 'package:darbikhir_front/features/deal/models/deal.dart';
import 'package:darbikhir_front/features/explore/data/explore_repository.dart';
import 'package:darbikhir_front/features/explore/data/explore_sources.dart';
import 'package:darbikhir_front/features/explore/data/location_source.dart';
import 'package:darbikhir_front/features/explore/data/place_repository.dart';
import 'package:darbikhir_front/features/explore/data/recent_places.dart';
import 'package:darbikhir_front/features/explore/data/route_source.dart';
import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/explore/models/travel_route.dart';
import 'package:darbikhir_front/features/listings/data/listing_repository.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';
import 'package:darbikhir_front/features/moderation/data/moderation_repository.dart';
import 'package:darbikhir_front/features/moderation/models/hidden_content.dart';
import 'package:darbikhir_front/features/moderation/models/report.dart';
import 'package:darbikhir_front/features/notifications/data/notification_repository.dart';
import 'package:darbikhir_front/features/notifications/models/app_notification.dart';
import 'package:darbikhir_front/features/pro/data/pro_repository.dart';
import 'package:darbikhir_front/features/pro/models/prospect.dart';
import 'package:darbikhir_front/features/pro/models/semsar_application.dart';
import 'package:darbikhir_front/features/pro/models/semsar_page.dart';
import 'package:darbikhir_front/shared/paging/result_page.dart';

UserProfile testProfile({List<String> roles = const ['USER']}) => UserProfile(
      id: '11111111-1111-1111-1111-111111111111',
      keycloakId: 'kc-1',
      fullName: 'Amina El Fassi',
      email: 'amina@darbikhir.ma',
      status: 'ACTIVE',
      roles: roles,
    );

Listing testListing({
  LatLng? position,
  String id = 'listing-1',
  String ownerId = 'someone-else',
  String title = 'Appartement à Maârif',
  ListingStatus status = ListingStatus.published,
  List<ListingImage> images = const [],
  bool isHidden = false,
  String? hiddenReason,
  bool isOwnerVerified = false,
}) =>
    Listing(
      id: id,
      ownerId: ownerId,
      ownerName: 'Salma Idrissi',
      isOwnerVerified: isOwnerVerified,
      title: title,
      description: 'Proche du tramway et des commerces.',
      city: 'Casablanca',
      district: 'Maârif',
      position: position,
      price: 4500,
      propertyType: PropertyType.apartment,
      rentalType: RentalType.longTerm,
      bedrooms: 2,
      bathrooms: 1,
      area: 80,
      furnished: false,
      features: const {ListingFeature.wifi},
      status: status,
      images: images,
      isHidden: isHidden,
      hiddenReason: hiddenReason,
    );

Post testPost({
  String id = 'post-1',
  String authorId = 'someone-else',
  String title = 'Quel quartier choisir ?',
  String body = 'Je cherche un quartier calme.',
  int commentCount = 0,
  PostTag? tag,
  String? linkUrl,
  AttachedListing? listing,
  bool isPinned = false,
  bool isLocked = false,
  bool canModerate = false,
  bool isHidden = false,
  String? hiddenReason,
}) =>
    Post(
      id: id,
      communitySlug: 'casablanca',
      communityName: 'Casablanca',
      authorId: authorId,
      authorName: 'Salma Idrissi',
      title: title,
      body: body,
      votes: const VoteResult(score: 3, myVote: 0),
      commentCount: commentCount,
      createdAt: DateTime(2027, 1, 20),
      tag: tag,
      linkUrl: linkUrl,
      listing: listing,
      isPinned: isPinned,
      isLocked: isLocked,
      canModerate: canModerate,
      isHidden: isHidden,
      hiddenReason: hiddenReason,
    );

class FakeAuthService implements AuthService {
  @override
  Future<TokenBundle?> completePendingAuth() async => null;

  @override
  Future<TokenBundle> login() => throw UnimplementedError();

  @override
  Future<void> logout({String? idToken}) async {}

  @override
  Future<TokenBundle> refresh(String refreshToken) =>
      throw UnimplementedError();

  @override
  Future<TokenBundle> register() => throw UnimplementedError();
}

class InMemoryTokenStorage implements TokenStorage {
  TokenBundle? _bundle;

  @override
  Future<void> clearTokens() async {
    _bundle = null;
  }

  @override
  Future<TokenBundle?> readTokens() async => _bundle;

  @override
  Future<void> saveTokens(TokenBundle tokens) async {
    _bundle = tokens;
  }
}

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({this.profile})
      : super(
          authService: FakeAuthService(),
          tokenStorage: InMemoryTokenStorage(),
          apiClientProvider: () =>
              throw StateError('ApiClient not used in widget tests'),
        );

  UserProfile? profile;

  @override
  Future<UserProfile?> restoreSession() async => profile;

  @override
  Future<UserProfile> fetchCurrentUser() async => profile!;

  @override
  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final current = profile!;
    return profile = UserProfile(
      id: current.id,
      keycloakId: current.keycloakId,
      fullName: fullName.trim(),
      email: current.email,
      phone: phone?.trim().isNotEmpty == true ? phone!.trim() : null,
      city: city?.trim().isNotEmpty == true ? city!.trim() : null,
      status: current.status,
      roles: current.roles,
    );
  }

  @override
  Future<UserProfile> becomeOwner() async =>
      profile = testProfile(roles: [...profile!.roles, 'OWNER']);
}

/// Keeps the listings in memory and applies the rules that the screens rely on.
class FakeListingRepository implements ListingRepository {
  FakeListingRepository([List<Listing> listings = const []])
      : listings = [...listings];

  final List<Listing> listings;
  final List<ListingFilter> searches = [];
  ListingDraft? lastDraft;
  bool isOffline = false;

  Listing _find(String id) =>
      listings.firstWhere((listing) => listing.id == id);

  Listing _store(Listing updated) {
    listings.removeWhere((listing) => listing.id == updated.id);
    listings.add(updated);
    return updated;
  }

  ListingPage _page(Iterable<Listing> content) => ListingPage(
        listings: content.toList(),
        page: 0,
        total: content.length,
        isLast: true,
      );

  @override
  Future<ListingPage> search(ListingFilter filter, {int page = 0}) async {
    searches.add(filter);
    if (isOffline) {
      throw AppException.network();
    }
    return _page(
      listings.where(
        (listing) =>
            listing.isPublished &&
            (filter.propertyType == null ||
                listing.propertyType == filter.propertyType),
      ),
    );
  }

  @override
  Future<ListingPage> fetchMine({int page = 0}) async => _page(listings);

  @override
  Future<ListingPage> fetchFavorites({int page = 0}) async =>
      _page(listings.where((listing) => listing.isFavorite));

  @override
  Future<Listing> fetch(String id) async => _find(id);

  @override
  Future<Listing> create(ListingDraft draft) async {
    lastDraft = draft;
    return _store(
      testListing(
        id: 'created',
        ownerId: testProfile().id,
        title: draft.title,
        status: ListingStatus.draft,
      ),
    );
  }

  @override
  Future<Listing> update(String id, ListingDraft draft) async {
    lastDraft = draft;
    return _find(id);
  }

  @override
  Future<Listing> publish(String id) async =>
      _withStatus(id, ListingStatus.published);

  @override
  Future<Listing> archive(String id) async =>
      _withStatus(id, ListingStatus.archived);

  Listing _withStatus(String id, ListingStatus status) {
    final current = _find(id);
    return _store(
      testListing(
        id: id,
        ownerId: current.ownerId,
        title: current.title,
        status: status,
        images: current.images,
      ),
    );
  }

  @override
  Future<Listing> addPhoto(String id, Uint8List bytes, String filename) async {
    final current = _find(id);
    return _store(
      testListing(
        id: id,
        ownerId: current.ownerId,
        title: current.title,
        status: current.status,
        images: [
          ...current.images,
          ListingImage(id: filename, url: '/photos/$filename'),
        ],
      ),
    );
  }

  @override
  Future<Listing> removePhoto(String id, String imageId) =>
      throw UnimplementedError();

  @override
  Future<void> setFavorite(String id, {required bool favorite}) async {
    _store(_find(id).withFavorite(favorite));
  }

  @override
  String publicPhotoUrl(ListingImage image) => 'http://localhost${image.url}';

  @override
  Future<Uint8List> fetchPrivatePhoto(ListingImage image) async =>
      transparentPng;
}

final Uint8List transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Keeps one community in memory; the signed-in member is [testProfile].
const testCommunity = Community(
  slug: 'casablanca',
  kind: CommunityKind.city,
  name: 'Casablanca',
  description: 'Vivre à Casablanca',
  rules: 'Restez courtois\nPas de publicité',
  memberCount: 12,
);

Community _changed(Community community, {bool? isJoined, String? description}) =>
    Community(
      slug: community.slug,
      kind: community.kind,
      name: community.name,
      description: description ?? community.description,
      rules: community.rules,
      memberCount: community.memberCount,
      isJoined: isJoined ?? community.isJoined,
      canModerate: community.canModerate,
      isBanned: community.isBanned,
    );

class FakeCommunityRepository implements CommunityRepository {
  FakeCommunityRepository({
    List<Post> posts = const [],
    List<Comment> comments = const [],
    Community community = testCommunity,
  })  : posts = [...posts],
        comments = [...comments],
        communities = [
          community,
          const Community(
            slug: 'arnaques',
            kind: CommunityKind.theme,
            name: 'Arnaques',
            description: 'Reconnaître les fausses annonces',
          ),
        ];

  final List<Post> posts;
  final List<Comment> comments;
  final List<Community> communities;
  final List<PostSort> postSorts = [];
  final List<TopPeriod> periods = [];
  final List<PostTag?> tags = [];
  final List<String> searches = [];
  final List<String> votes = [];

  /// What the moderators and the personal lists asked for.
  final List<String> actions = [];
  final List<CommunityMember> members = [
    const CommunityMember(userId: 'm1', name: 'Youssef Alami', isModerator: false),
  ];
  final List<CommunityBan> bans = [];
  final List<String> uploads = [];
  PostDraft? lastDraft;
  bool isBlocked = false;
  AppException? nextError;
  AppException? nextUploadError;

  void _failIfAsked() {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
  }

  ResultPage<T> _page<T>(List<T> items) => ResultPage(
        items: [...items],
        page: 0,
        total: items.length,
        isLast: true,
      );

  ResultPage<Post> _posts(PostSort sort, TopPeriod period) {
    _failIfAsked();
    postSorts.add(sort);
    periods.add(period);
    return _page(posts);
  }

  void _act(String action) {
    _failIfAsked();
    actions.add(action);
  }

  @override
  Future<List<Community>> fetchCommunities({String query = ''}) async {
    _failIfAsked();
    return [
      for (final community in communities)
        if (community.name.toLowerCase().contains(query.toLowerCase()))
          community,
    ];
  }

  @override
  Future<Community> fetchCommunity(String slug) async =>
      communities.firstWhere((community) => community.slug == slug);

  @override
  Future<Community> createCommunity({
    required CommunityKind kind,
    required String name,
    required String description,
    required String rules,
  }) async {
    _failIfAsked();
    final community = Community(
      slug: 'created',
      kind: kind,
      name: name,
      description: description,
      rules: rules,
      memberCount: 1,
      isJoined: true,
      canModerate: true,
    );
    communities.add(community);
    return community;
  }

  @override
  Future<Community> updateCommunity(
    String slug, {
    required String description,
    required String rules,
  }) async {
    _failIfAsked();
    return _store(
      _changed(await fetchCommunity(slug), description: description),
    );
  }

  Community _store(Community updated) {
    final position =
        communities.indexWhere((community) => community.slug == updated.slug);
    return communities[position] = updated;
  }

  @override
  Future<Community> setMembership(String slug, {required bool joined}) async {
    _act('$slug:${joined ? 'JOIN' : 'LEAVE'}');
    return _store(_changed(await fetchCommunity(slug), isJoined: joined));
  }

  @override
  Future<List<CommunityMember>> fetchModerators(String slug) async =>
      members.where((member) => member.isModerator).toList();

  @override
  Future<ResultPage<Post>> fetchPosts(
    String slug, {
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    PostTag? tag,
    int page = 0,
  }) async {
    tags.add(tag);
    return _posts(sort, period);
  }

  @override
  Future<ResultPage<Post>> searchPosts({
    String query = '',
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    int page = 0,
  }) async {
    searches.add(query);
    return _posts(sort, period);
  }

  @override
  Future<ResultPage<Post>> fetchHome({
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    int page = 0,
  }) async =>
      _page(
        communities.any((community) => community.isJoined) ? posts : const [],
      );

  @override
  Future<ResultPage<Post>> fetchSaved({int page = 0}) async =>
      _page(posts.where((post) => post.isSaved).toList());

  @override
  Future<Post> fetchPost(String id) async => posts.firstWhere(
        (post) => post.id == id,
        orElse: () => throw AppException.notFound(),
      );

  @override
  Future<Post> createPost(String slug, PostDraft draft) async {
    _failIfAsked();
    lastDraft = draft;
    final post = testPost(
      id: 'created',
      authorId: testProfile().id,
      title: draft.title,
      body: draft.body,
    );
    posts.add(post);
    return post;
  }

  @override
  Future<Post> updatePost(String id, PostDraft draft) async {
    lastDraft = draft;
    final updated = testPost(
      id: id,
      authorId: testProfile().id,
      title: draft.title,
      body: draft.body,
    );
    posts[posts.indexWhere((post) => post.id == id)] = updated;
    return updated;
  }

  @override
  Future<void> deletePost(String id) async =>
      posts.removeWhere((post) => post.id == id);

  @override
  Future<Post> addPhoto(String postId, Uint8List bytes, String name) async {
    final error = nextUploadError;
    nextUploadError = null;
    if (error != null) throw error;
    uploads.add('$postId:$name');
    return fetchPost(postId);
  }

  @override
  Future<Post> removePhoto(String postId, String imageId) =>
      fetchPost(postId);

  @override
  String photoUrl(String path) => 'http://localhost$path';

  @override
  Future<void> setSaved(String id, {required bool saved}) async {
    _failIfAsked();
    final position = posts.indexWhere((post) => post.id == id);
    posts[position] = posts[position].copyWith(isSaved: saved);
  }

  @override
  Future<VoteResult> votePost(String id, int direction) async {
    _failIfAsked();
    votes.add('$id:$direction');
    return VoteResult(score: 3 + direction, myVote: direction);
  }

  @override
  Future<ResultPage<Comment>> fetchComments(
    String postId, {
    required ContributionSort sort,
    int page = 0,
  }) async =>
      _page(comments);

  @override
  Future<Comment> createComment(
    String postId,
    String body, {
    String? parentId,
  }) async {
    _failIfAsked();
    final comment = Comment(
      id: 'comment-${comments.length + 1}-$body',
      authorId: testProfile().id,
      authorName: testProfile().fullName,
      body: body,
      createdAt: DateTime(2027, 1, 21),
    );
    if (parentId == null) {
      comments.add(comment);
      return comment;
    }
    Comment answer(Comment other) => other.copyWith(
          replies: [
            ...other.replies.map(answer),
            if (other.id == parentId) comment,
          ],
        );
    for (final (position, other) in [...comments].indexed) {
      comments[position] = answer(other);
    }
    return comment;
  }

  @override
  Future<Comment> updateComment(String id, String body) async {
    final position = comments.indexWhere((comment) => comment.id == id);
    return comments[position] = Comment(
      id: id,
      authorId: comments[position].authorId,
      authorName: comments[position].authorName,
      body: body,
      createdAt: comments[position].createdAt,
      isEdited: true,
    );
  }

  @override
  Future<void> deleteComment(String id) async =>
      comments.removeWhere((comment) => comment.id == id);

  @override
  Future<VoteResult> voteComment(String id, int direction) async {
    votes.add('$id:$direction');
    return VoteResult(score: direction, myVote: direction);
  }

  @override
  Future<MemberProfile> fetchMember(String id) async => MemberProfile(
        id: id,
        name: 'Salma Idrissi',
        memberSince: DateTime(2026, 9, 3),
        karma: 42,
        postCount: posts.length,
        isBlocked: isBlocked,
      );

  @override
  Future<ResultPage<Post>> fetchMemberPosts(
    String id, {
    required PostSort sort,
    int page = 0,
  }) async =>
      _page(posts);

  @override
  Future<ResultPage<MemberComment>> fetchMemberComments(
    String id, {
    int page = 0,
  }) async =>
      _page(const []);

  @override
  Future<ResultPage<BlockedMember>> fetchBlocked({int page = 0}) async => _page([
        if (isBlocked)
          const BlockedMember(id: 'someone-else', name: 'Salma Idrissi'),
      ]);

  @override
  Future<void> setBlocked(String id, {required bool blocked}) async {
    _act('$id:${blocked ? 'BLOCK' : 'UNBLOCK'}');
    isBlocked = blocked;
  }

  @override
  Future<void> setPinned(String postId, {required bool pinned}) async =>
      _act('$postId:${pinned ? 'PIN' : 'UNPIN'}');

  @override
  Future<void> setLocked(String postId, {required bool locked}) async =>
      _act('$postId:${locked ? 'LOCK' : 'UNLOCK'}');

  @override
  Future<void> hidePost(String postId, String reason) async {
    _act('$postId:REMOVE:$reason');
    posts.removeWhere((post) => post.id == postId);
  }

  @override
  Future<void> hideComment(String commentId, String reason) async =>
      _act('$commentId:REMOVE:$reason');

  @override
  Future<ResultPage<CommunityMember>> fetchMembers(
    String slug, {
    int page = 0,
  }) async =>
      _page(members);

  @override
  Future<void> setModerator(
    String slug,
    String userId, {
    required bool moderator,
  }) async =>
      _act('$slug:$userId:${moderator ? 'PROMOTE' : 'DEMOTE'}');

  @override
  Future<ResultPage<CommunityBan>> fetchBans(String slug, {int page = 0}) async =>
      _page(bans);

  @override
  Future<void> ban(String slug, String userId, String reason) async {
    _act('$slug:$userId:BAN:$reason');
    bans.add(
      CommunityBan(
        userId: userId,
        name: 'Youssef Alami',
        reason: reason,
        createdAt: DateTime(2027, 1, 22),
      ),
    );
    members.removeWhere((member) => member.userId == userId);
  }

  @override
  Future<void> unban(String slug, String userId) async {
    _act('$slug:$userId:UNBAN');
    bans.removeWhere((ban) => ban.userId == userId);
  }
}

class FakeModerationRepository implements ModerationRepository {
  FakeModerationRepository([
    List<Report> reports = const [],
    List<HiddenContent> hidden = const [],
  ])  : openReports = [...reports],
        hiddenContents = [...hidden];

  final List<HiddenContent> hiddenContents;

  final List<Report> openReports;
  final List<String> sentReports = [];
  final List<String> decisions = [];

  /// The communities whose moderators opened this queue.
  final List<String> openedCommunities = [];
  AppException? nextError;

  @override
  ModerationRepository ofCommunity(String slug) {
    openedCommunities.add(slug);
    return this;
  }

  void _failIfAsked() {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
  }

  @override
  Future<void> report({
    required ReportTargetType targetType,
    required String targetId,
    required ReportReason reason,
    required String details,
  }) async {
    _failIfAsked();
    sentReports.add('${targetType.code}:$targetId:${reason.code}:$details');
  }

  @override
  Future<ResultPage<Report>> fetchOpenReports({int page = 0}) async =>
      ResultPage(
        items: [...openReports],
        page: 0,
        total: openReports.length,
        isLast: true,
      );

  @override
  Future<void> decide(
    String reportId, {
    required bool hide,
    required String note,
  }) async {
    final report = openReports.firstWhere((report) => report.id == reportId);
    openReports.removeWhere((other) => other.targetId == report.targetId);
    _failIfAsked();
    decisions.add('$reportId:${hide ? 'HIDE' : 'DISMISS'}:$note');
  }

  @override
  Future<ResultPage<HiddenContent>> fetchHidden(
    ReportTargetType type, {
    int page = 0,
  }) async {
    final items =
        hiddenContents.where((content) => content.type == type).toList();
    return ResultPage(items: items, page: 0, total: items.length, isLast: true);
  }

  @override
  Future<void> restore(ReportTargetType type, String id) async {
    hiddenContents.removeWhere((content) => content.id == id);
    _failIfAsked();
    decisions.add('${type.code}:$id:RESTORE');
  }
}

const conversationId = 'conversation-1';

/// Keeps one conversation in memory. The test plays the other member.
class FakeDealRepository implements DealRepository {
  FakeDealRepository({
    List<ThreadEntry> entries = const [],
    this.isStarted = true,
    this.isOwner = false,
  }) : entries = [...entries];

  final List<ThreadEntry> entries;
  final bool isOwner;

  /// False before the first message.
  bool isStarted;
  bool isBlockedByMe = false;
  bool isClosed = false;
  bool isListingPublished = true;
  int pageSize = 50;
  int readNumber = 0;
  int threadRequests = 0;
  final List<String> actions = [];
  AppException? nextError;

  int get _lastNumber => entries.isEmpty ? 0 : entries.last.number;

  int get _unread => entries
      .whereType<Message>()
      .where((message) => !message.isMine && message.number > readNumber)
      .length;

  Conversation get _conversation {
    final canWrite = !isBlockedByMe && !isClosed;
    return Conversation(
      id: conversationId,
      listingId: 'listing-1',
      listingTitle: 'Appartement à Maârif',
      rentalType: RentalType.longTerm,
      isOwner: isOwner,
      otherName: 'Salma Idrissi',
      isBlockedByMe: isBlockedByMe,
      canWrite: canWrite,
      canPropose: canWrite && isListingPublished,
      lastMessage: entries.whereType<Message>().lastOrNull,
      unreadCount: _unread,
      hasNews: _unread > 0,
      lastNumber: _lastNumber,
      lastActivityAt: DateTime(2027, 2, 1),
    );
  }

  void _act(String action) {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
    actions.add(action);
  }

  void addMessage(String body, {bool isMine = false}) => entries.add(
        Message(
          id: 'message-${_lastNumber + 1}',
          number: _lastNumber + 1,
          isMine: isMine,
          createdAt: DateTime(2027, 2, 1, 9, 30),
          body: body,
        ),
      );

  void addOffer(OfferDraft draft, {bool isMine = false, String? previousId}) =>
      entries.add(
        Offer(
          id: 'offer-${_lastNumber + 1}',
          number: _lastNumber + 1,
          isMine: isMine,
          createdAt: DateTime(2027, 2, 1),
          previousId: previousId,
          amount: draft.amount,
          moveInDate: draft.moveInDate,
          status: OfferStatus.pending,
          expiresAt: DateTime(2027, 2, 4),
        ),
      );

  void addVisit(DateTime scheduledAt, {bool isMine = false}) => entries.add(
        Visit(
          id: 'visit-${_lastNumber + 1}',
          number: _lastNumber + 1,
          isMine: isMine,
          createdAt: DateTime(2027, 2, 1),
          scheduledAt: scheduledAt,
          status: VisitStatus.proposed,
        ),
      );

  void settle(String offerId, OfferStatus status) {
    final position = entries.indexWhere((entry) => entry.id == offerId);
    final offer = entries[position] as Offer;
    entries[position] = Offer(
      id: offer.id,
      number: offer.number,
      isMine: offer.isMine,
      createdAt: offer.createdAt,
      previousId: offer.previousId,
      amount: offer.amount,
      moveInDate: offer.moveInDate,
      status: status,
      expiresAt: offer.expiresAt,
    );
  }

  void _setVisitStatus(String visitId, VisitStatus status) {
    final position = entries.indexWhere((entry) => entry.id == visitId);
    final visit = entries[position] as Visit;
    entries[position] = Visit(
      id: visit.id,
      number: visit.number,
      isMine: visit.isMine,
      createdAt: visit.createdAt,
      scheduledAt: visit.scheduledAt,
      status: status,
    );
  }

  @override
  Future<ResultPage<Conversation>> fetchConversations({
    String? listingId,
    int page = 0,
  }) async {
    final items = [if (isStarted) _conversation];
    return ResultPage(items: items, page: 0, total: items.length, isLast: true);
  }

  @override
  Future<String> contact(String listingId, String message) async {
    _act('contact:$listingId');
    isStarted = true;
    addMessage(message, isMine: true);
    return conversationId;
  }

  MessagePage _messagesBefore(int before) {
    final messages = entries
        .whereType<Message>()
        .where((message) => message.number < before)
        .toList();
    final hasOlder = messages.length > pageSize;
    return MessagePage(
      messages: hasOlder
          ? messages.sublist(messages.length - pageSize)
          : messages,
      hasOlder: hasOlder,
    );
  }

  @override
  Future<ConversationThread> fetchThread(String id, {int? after}) async {
    threadRequests++;
    if (id != conversationId) throw AppException.notFound();
    return ConversationThread(
      conversation: _conversation,
      page: after == null
          ? _messagesBefore(_lastNumber + 1)
          : MessagePage(
              messages: entries
                  .whereType<Message>()
                  .where((message) => message.number > after)
                  .toList(),
              hasOlder: false,
            ),
      offers: entries.whereType<Offer>().toList(),
      visits: entries.whereType<Visit>().toList(),
    );
  }

  @override
  Future<MessagePage> fetchOlderMessages(
    String id, {
    required int before,
  }) async =>
      _messagesBefore(before);

  @override
  Future<void> send(String id, String body) async {
    _act('send:$body');
    addMessage(body, isMine: true);
  }

  @override
  Future<void> markRead(String id, int number) async => readNumber = number;

  @override
  Future<void> setBlocked(String id, {required bool blocked}) async {
    _act('blocked:$blocked');
    isBlockedByMe = blocked;
  }

  @override
  Future<void> proposeOffer(String id, OfferDraft draft) async {
    _act('offer:${draft.amount}');
    addOffer(draft, isMine: true);
  }

  @override
  Future<void> counterOffer(String id, String offerId, OfferDraft draft) async {
    _act('counter:$offerId:${draft.amount}');
    settle(offerId, OfferStatus.countered);
    addOffer(draft, isMine: true, previousId: offerId);
  }

  @override
  Future<void> answerOffer(String id, String offerId, OfferAnswer answer) async {
    _act('${answer.path}:$offerId');
    settle(offerId, switch (answer) {
      OfferAnswer.accept => OfferStatus.accepted,
      OfferAnswer.refuse => OfferStatus.refused,
      OfferAnswer.cancel => OfferStatus.cancelled,
    });
  }

  @override
  Future<void> proposeVisit(String id, DateTime scheduledAt) async {
    _act('visit');
    addVisit(scheduledAt, isMine: true);
  }

  @override
  Future<void> confirmVisit(String id, String visitId) async {
    _act('confirm:$visitId');
    _setVisitStatus(visitId, VisitStatus.confirmed);
  }

  @override
  Future<void> cancelVisit(String id, String visitId) async {
    _act('cancel:$visitId');
    _setVisitStatus(visitId, VisitStatus.cancelled);
  }
}

AppNotification testNotification(
  NotificationType type, {
  String id = 'notification-1',
  String? conversationId,
  String? postId,
}) =>
    AppNotification(
      id: id,
      type: type,
      actorName: conversationId == null ? null : 'Salma Idrissi',
      listingTitle: conversationId == null ? null : 'Appartement à Maârif',
      conversationId: conversationId,
      listingId: null,
      postId: postId,
      isRead: false,
      createdAt: DateTime(2027, 2, 1),
    );

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification> notifications = const []])
      : notifications = [...notifications];

  final List<AppNotification> notifications;
  int countRequests = 0;

  @override
  Future<ResultPage<AppNotification>> fetchPage({int page = 0}) async =>
      ResultPage(
        items: [...notifications],
        page: 0,
        total: notifications.length,
        isLast: true,
      );

  @override
  Future<int> countUnread() async {
    countRequests++;
    return notifications.where((notification) => !notification.isRead).length;
  }

  @override
  Future<void> markRead(String id) async {
    final position = notifications.indexWhere((item) => item.id == id);
    notifications[position] = notifications[position].asRead();
  }

  @override
  Future<void> markAllRead() async {
    for (final notification in [...notifications]) {
      await markRead(notification.id);
    }
  }
}

SemsarApplication testApplication(
  ApplicationStatus status, {
  List<DocumentKind> documents = DocumentKind.values,
  String contentType = 'image/jpeg',
  String? reason,
}) =>
    SemsarApplication(
      id: 'application-1',
      status: status,
      proofType: ProofType.tradeRegister,
      reason: reason,
      submittedAt: DateTime(2027, 3, 1),
      decidedAt: DateTime(2027, 3, 2),
      documentsDeletedAt: DateTime(2027, 4, 1),
      documents: [
        for (final kind in documents)
          ApplicationDocument(
            id: kind.code,
            kind: kind,
            contentType: contentType,
            isAvailable: true,
          ),
      ],
    );

/// Keeps one application and the prospects in memory, and records the changes.
class FakeProRepository implements ProRepository {
  FakeProRepository({this.application, List<Prospect> prospects = const []})
      : prospects = [...prospects];

  SemsarApplication? application;
  final List<Prospect> prospects;
  final List<String> actions = [];
  AppException? nextError;
  ProspectDraft? lastDraft;
  String? presentation;
  bool isPublished = true;

  void _act(String action) {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
    actions.add(action);
  }

  static ResultPage<T> _page<T>(List<T> items) =>
      ResultPage(items: items, page: 0, total: items.length, isLast: true);

  @override
  Future<MyApplication> fetchMyApplication() async => MyApplication(
        application: application,
        canApply: application == null ||
            application!.status == ApplicationStatus.refused ||
            application!.status == ApplicationStatus.revoked,
        retentionDays: 30,
      );

  @override
  Future<void> startApplication() async {
    _act('start');
    application = testApplication(ApplicationStatus.draft, documents: []);
  }

  @override
  Future<void> addDocument(
    String applicationId,
    DocumentKind kind,
    Uint8List bytes,
    String filename,
  ) async {
    _act('document:${kind.code}');
    application = testApplication(
      ApplicationStatus.draft,
      documents: [
        for (final document in application!.documents) document.kind,
        kind,
      ],
    );
  }

  @override
  Future<Uint8List> readOwnDocument(
    String applicationId,
    String documentId,
  ) async {
    _act('read:$documentId');
    return transparentPng;
  }

  @override
  Future<void> submitApplication(
    String applicationId,
    ProofType proofType,
  ) async {
    _act('submit:${proofType.code}');
    application = testApplication(ApplicationStatus.pending);
  }

  @override
  Future<void> deleteApplication(String applicationId) async {
    _act('delete');
    application = null;
  }

  @override
  Future<ResultPage<ReviewedApplication>> fetchApplications(
    ApplicationStatus status, {
    int page = 0,
  }) async =>
      _page([
        if (application?.status == status)
          ReviewedApplication(
            application: application!,
            applicantName: 'Hicham Alaoui',
            applicantEmail: 'hicham@darbikhir.ma',
            isApplicantSuspended: false,
          ),
      ]);

  @override
  Future<Uint8List> readDocumentAsAdmin(
    String applicationId,
    String documentId,
  ) async {
    _act('admin-read:$documentId');
    return transparentPng;
  }

  @override
  Future<void> approve(String applicationId) async {
    _act('approve');
    application = testApplication(ApplicationStatus.approved);
  }

  @override
  Future<void> refuse(String applicationId, String reason) async {
    _act('refuse:$reason');
    application = testApplication(ApplicationStatus.refused, reason: reason);
  }

  @override
  Future<void> revoke(String applicationId, String reason) async {
    _act('revoke:$reason');
    application = testApplication(ApplicationStatus.revoked, reason: reason);
  }

  @override
  Future<SemsarPage> fetchSemsarPage(String userId) async {
    if (!isPublished) throw AppException.notFound();
    return SemsarPage(
      fullName: 'Salma Idrissi',
      presentation: presentation,
      verifiedAt: DateTime(2027, 3, 2),
      proofType: ProofType.tradeRegister,
      publishedListings: 4,
    );
  }

  @override
  Future<ProfessionalProfile> fetchMyProfile() async => ProfessionalProfile(
        userId: 'semsar-1',
        activityZone: 'Casablanca',
        presentation: presentation,
        isPublished: isPublished,
      );

  @override
  Future<ProfessionalProfile> updateMyProfile({
    required String agencyName,
    required String activityZone,
    required String presentation,
  }) {
    _act('profile:$activityZone');
    this.presentation = presentation;
    return fetchMyProfile();
  }

  @override
  Future<ProDashboard> fetchDashboard() async => ProDashboard(
        prospects: {
          for (final stage in ProspectStage.values)
            stage: prospects.where((item) => item.stage == stage).length,
        },
        publishedListings: 4,
      );

  @override
  Future<ResultPage<Prospect>> fetchProspects(
    ProspectStage stage, {
    int page = 0,
  }) async {
    _act('list:${stage.code}');
    return _page(prospects.where((item) => item.stage == stage).toList());
  }

  Prospect _describe(String id, ProspectDraft draft, ProspectStage stage) =>
      Prospect(
        id: id,
        name: draft.name,
        phone: draft.phone,
        notes: draft.notes,
        stage: stage,
        listingId: draft.listingId,
        listingTitle: draft.listingId == null ? null : 'Appartement à Maârif',
        conversationId: draft.conversationId,
        updatedAt: DateTime(2027, 3, 1),
      );

  void _replace(String id, Prospect Function(Prospect current) change) {
    final position = prospects.indexWhere((item) => item.id == id);
    prospects[position] = change(prospects[position]);
  }

  @override
  Future<void> addProspect(ProspectDraft draft) async {
    _act('add');
    lastDraft = draft;
    prospects.add(
      _describe('prospect-${prospects.length + 1}', draft, ProspectStage.isNew),
    );
  }

  @override
  Future<void> updateProspect(String id, ProspectDraft draft) async {
    _act('update:$id');
    lastDraft = draft;
    _replace(id, (current) => _describe(id, draft, current.stage));
  }

  @override
  Future<void> moveProspect(String id, ProspectStage stage) async {
    _act('move:$id:${stage.code}');
    _replace(
      id,
      (current) => _describe(
        id,
        ProspectDraft(name: current.name, listingId: current.listingId),
        stage,
      ),
    );
  }

  @override
  Future<void> deleteProspect(String id) async {
    _act('delete:$id');
    prospects.removeWhere((item) => item.id == id);
  }
}

class FakeAiRepository implements AiRepository {
  FakeAiRepository({
    List<Listing>? listings,
    AiCriteria? criteria,
    this.engine = AiEngine.ruleBased,
    this.fallbackUsed = false,
    this.ignoredWords = const [],
  })  : listings = listings ?? [testListing()],
        criteria = criteria ??
            const AiCriteria(
              city: 'Casablanca',
              propertyType: PropertyType.apartment,
              maxPrice: 5000,
              furnished: true,
              features: [ListingFeature.wifi],
            );

  final List<Listing> listings;
  final AiCriteria criteria;
  final AiEngine engine;
  final bool fallbackUsed;
  final List<String> ignoredWords;
  final List<String> queries = [];
  AiCriteria? lastCriteriaSearch;
  Object? error;

  @override
  Future<AiSearchResult> search(String query, {int page = 0}) async {
    queries.add(query);
    final pendingError = error;
    if (pendingError != null) {
      throw pendingError;
    }
    return AiSearchResult(
      criteria: criteria,
      engine: engine,
      fallbackUsed: fallbackUsed,
      ignoredWords: ignoredWords,
      results: ListingPage(
        listings: listings,
        page: page,
        total: listings.length,
        isLast: true,
      ),
    );
  }

  @override
  Future<ListingPage> searchWithCriteria(
    AiCriteria criteria, {
    int page = 0,
  }) async {
    lastCriteriaSearch = criteria;
    final pendingError = error;
    if (pendingError != null) {
      throw pendingError;
    }
    final filtered = listings.where((listing) {
      if (criteria.city != null &&
          listing.city.toLowerCase() != criteria.city!.toLowerCase()) {
        return false;
      }
      if (criteria.maxPrice != null && listing.price > criteria.maxPrice!) {
        return false;
      }
      return true;
    }).toList(growable: false);
    return ListingPage(
      listings: filtered,
      page: page,
      total: filtered.length,
      isLast: true,
    );
  }
}

ExplorePin testPin({
  String id = 'listing-1',
  String title = 'Appartement à Maârif',
  LatLng position = const LatLng(33.5790, -7.5960),
  double price = 4500,
  RentalType rentalType = RentalType.longTerm,
  int distanceMeters = 450,
  String? semsarId,
  bool isPrimary = true,
  bool isMine = false,
  bool isDistrictKnown = true,
}) =>
    ExplorePin(
      id: id,
      title: title,
      position: position,
      isDistrictKnown: isDistrictKnown,
      city: 'Casablanca',
      district: 'Maârif',
      price: price,
      propertyType: PropertyType.apartment,
      rentalType: rentalType,
      bedrooms: 2,
      area: 80,
      distanceMeters: distanceMeters,
      semsarId: semsarId,
      isPrimary: isPrimary,
      isMine: isMine,
    );

/// What the map asked to the server.
class ExploreRequest {
  const ExploreRequest(
    this.anchor,
    this.radiusKm,
    this.visibleArea,
    this.filter,
    this.page,
    this.cancelToken,
  );

  final LatLng anchor;
  final double radiusKm;
  final LatLngBounds? visibleArea;
  final ListingFilter filter;
  final int page;
  final CancelToken? cancelToken;
}

class FakeExploreRepository implements ExploreRepository {
  FakeExploreRepository({
    this.primary = const [],
    this.nearby = const [],
    this.zones = const [],
    this.total,
  });

  List<ExplorePin> primary;
  List<ExplorePin> nearby;
  List<ExploreZone> zones;
  int? total;
  AppException? error;

  /// Replaces the answers above, for example to answer late.
  Future<ExploreResult> Function(ExploreRequest request)? answer;
  final List<ExploreRequest> requests = [];

  @override
  Future<ExploreResult> explore({
    required LatLng anchor,
    required double radiusKm,
    LatLngBounds? visibleArea,
    required ListingFilter filter,
    int page = 0,
    CancelToken? cancelToken,
  }) async {
    final request = ExploreRequest(
      anchor,
      radiusKm,
      visibleArea,
      filter,
      page,
      cancelToken,
    );
    requests.add(request);
    final error = this.error;
    if (error != null) throw error;
    final answer = this.answer;
    if (answer != null) return answer(request);
    return ExploreResult(
      primary: primary,
      nearby: nearby,
      totalInZone: total ?? primary.length,
      zoneName: 'Maârif',
    );
  }

  @override
  Future<List<ExploreZone>> fetchZones() async => zones;
}

/// Without a position, the member has refused to share it.
class FakeLocationSource implements LocationSource {
  FakeLocationSource([this.position]);

  LatLng? position;
  LocationProblem problem = LocationProblem.denied;
  int requests = 0;

  @override
  Future<LatLng> currentPosition() async {
    requests++;
    return position ?? (throw LocationException(problem));
  }
}

class FakeRecentPlaces implements RecentPlaces {
  FakeRecentPlaces([this.keys = const []]);

  List<String> keys;

  @override
  Future<List<String>> read() async => keys;

  @override
  Future<void> write(List<String> zoneKeys) async => keys = zoneKeys;
}

class FakeRouteSource implements RouteSource {
  FakeRouteSource({this.error});

  AppException? error;

  /// Replaces the answer, for example to answer late.
  Future<TravelRoute> Function()? answer;
  final List<({LatLng from, LatLng to, TravelMode mode, CancelToken? token})>
      requests = [];

  @override
  Future<TravelRoute> fetch({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
    CancelToken? cancelToken,
  }) async {
    requests.add((from: from, to: to, mode: mode, token: cancelToken));
    final error = this.error;
    if (error != null) throw error;
    final answer = this.answer;
    if (answer != null) return answer();
    return TravelRoute(
      points: [from, to],
      distanceMeters: 6100,
      duration: Duration(minutes: mode == TravelMode.car ? 9 : 74),
    );
  }
}

class FakePlaceRepository implements PlaceRepository {
  FakePlaceRepository([this.result = const PlaceSearchResult()]);

  PlaceSearchResult result;
  AppException? error;

  /// Replaces the answer, for example to answer late.
  Future<PlaceSearchResult> Function(String text)? answer;
  final List<({String text, LatLng near, CancelToken? token})> requests = [];

  @override
  Future<PlaceSearchResult> search(
    String text, {
    required LatLng near,
    CancelToken? cancelToken,
  }) async {
    requests.add((text: text, near: near, token: cancelToken));
    final error = this.error;
    if (error != null) throw error;
    return answer?.call(text) ?? result;
  }
}

ExploreSources fakeExploreSources({
  FakeExploreRepository? repository,
  LocationSource? location,
  FakeRecentPlaces? recentPlaces,
  RouteSource? routes,
  PlaceRepository? places,
}) =>
    ExploreSources(
      repository: repository ?? FakeExploreRepository(),
      location: location ?? FakeLocationSource(),
      places: places ?? FakePlaceRepository(),
      recentPlaces: recentPlaces ?? FakeRecentPlaces(),
      routes: routes ?? FakeRouteSource(),
    );

typedef AssistantQuestion = ({
  String text,
  String? conversationId,
  bool isSuggested,
});

/// The conversation with the owner, once a message was sent.
const dealConversationId = conversationId;

/// Plays the prepared answers in order, one per question.
class FakeAssistantRepository implements AssistantRepository {
  FakeAssistantRepository([List<Stream<AssistantEvent>> answers = const []])
      : answers = [...answers];

  final List<Stream<AssistantEvent>> answers;
  final List<AssistantQuestion> questions = [];
  final List<({String confirmationId, bool isAccepted, String? message})>
      decisions = [];
  final List<String> forgotten = [];
  CancelToken? lastCancelToken;
  AppException? decisionError;

  @override
  Stream<AssistantEvent> ask(
    String text, {
    String? conversationId,
    bool isSuggested = false,
    CancelToken? cancelToken,
  }) {
    lastCancelToken = cancelToken;
    questions.add(
      (text: text, conversationId: conversationId, isSuggested: isSuggested),
    );
    return answers.isEmpty
        ? Stream.fromIterable(const [AnswerFinished()])
        : answers.removeAt(0);
  }

  @override
  Future<String?> decide(
    String conversationId,
    String confirmationId, {
    required bool isAccepted,
    String? message,
  }) async {
    final error = decisionError;
    if (error != null) throw error;
    decisions.add(
      (
        confirmationId: confirmationId,
        isAccepted: isAccepted,
        message: message,
      ),
    );
    return isAccepted && message != null ? dealConversationId : null;
  }

  @override
  Future<void> forget(String conversationId) async =>
      forgotten.add(conversationId);
}
