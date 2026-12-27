import 'dart:convert';
import 'dart:typed_data';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/community/data/community_repository.dart';
import 'package:darbikhir_front/features/community/models/community.dart';
import 'package:darbikhir_front/features/listings/data/listing_repository.dart';
import 'package:darbikhir_front/features/listings/models/listing.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';
import 'package:darbikhir_front/features/moderation/data/moderation_repository.dart';
import 'package:darbikhir_front/features/moderation/models/hidden_content.dart';
import 'package:darbikhir_front/features/moderation/models/report.dart';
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
  String id = 'listing-1',
  String ownerId = 'someone-else',
  String title = 'Appartement à Maârif',
  ListingStatus status = ListingStatus.published,
  List<ListingImage> images = const [],
  bool isHidden = false,
  String? hiddenReason,
}) =>
    Listing(
      id: id,
      ownerId: ownerId,
      ownerName: 'Salma Idrissi',
      title: title,
      description: 'Proche du tramway et des commerces.',
      city: 'Casablanca',
      district: 'Maârif',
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
class FakeCommunityRepository implements CommunityRepository {
  FakeCommunityRepository({
    List<Post> posts = const [],
    List<Comment> comments = const [],
  })  : posts = [...posts],
        comments = [...comments];

  final List<Post> posts;
  final List<Comment> comments;
  final List<ContributionSort> postSorts = [];
  final List<String> votes = [];
  AppException? nextError;

  static const _casablanca = Community(
    slug: 'casablanca',
    kind: CommunityKind.city,
    name: 'Casablanca',
    description: 'Vivre à Casablanca',
  );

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

  @override
  Future<List<Community>> fetchCommunities() async {
    _failIfAsked();
    return const [
      _casablanca,
      Community(
        slug: 'arnaques',
        kind: CommunityKind.theme,
        name: 'Arnaques',
        description: 'Reconnaître les fausses annonces',
      ),
    ];
  }

  @override
  Future<Community> fetchCommunity(String slug) async => _casablanca;

  @override
  Future<ResultPage<Post>> fetchPosts(
    String slug, {
    required ContributionSort sort,
    int page = 0,
  }) async {
    postSorts.add(sort);
    return _page(posts);
  }

  @override
  Future<Post> fetchPost(String id) async => posts.firstWhere(
        (post) => post.id == id,
        orElse: () => throw AppException.notFound(),
      );

  @override
  Future<Post> createPost(String slug, String title, String body) async {
    _failIfAsked();
    final post = testPost(
      id: 'created',
      authorId: testProfile().id,
      title: title,
      body: body,
    );
    posts.add(post);
    return post;
  }

  @override
  Future<Post> updatePost(String id, String title, String body) async {
    final updated = testPost(
      id: id,
      authorId: testProfile().id,
      title: title,
      body: body,
    );
    posts[posts.indexWhere((post) => post.id == id)] = updated;
    return updated;
  }

  @override
  Future<void> deletePost(String id) async =>
      posts.removeWhere((post) => post.id == id);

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
      id: 'comment-${comments.length + 1}-new',
      authorId: testProfile().id,
      authorName: testProfile().fullName,
      body: body,
      createdAt: DateTime(2027, 1, 21),
    );
    final parent = comments.indexWhere((comment) => comment.id == parentId);
    if (parent < 0) {
      comments.add(comment);
    } else {
      comments[parent] = comments[parent]
          .copyWith(replies: [...comments[parent].replies, comment]);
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
  AppException? nextError;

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
