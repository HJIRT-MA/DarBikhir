import 'dart:typed_data';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/community.dart';
import '../models/post.dart';

class CommunityRepository {
  CommunityRepository({required this._apiClient});

  static const _communities = '/api/v1/communities';
  static const _posts = '/api/v1/posts';
  static const _comments = '/api/v1/comments';
  static const _members = '/api/v1/members';

  final ApiClient _apiClient;

  // --- Communities ---

  /// The largest first.
  Future<List<Community>> fetchCommunities({String query = ''}) async =>
      (await _apiClient.getJsonList(_communities, query: {'q': query}))
          .map(Community.fromJson)
          .toList(growable: false);

  Future<Community> fetchCommunity(String slug) async =>
      Community.fromJson(await _apiClient.getJson('$_communities/$slug'));

  Future<Community> createCommunity({
    required CommunityKind kind,
    required String name,
    required String description,
    required String rules,
  }) async {
    try {
      return Community.fromJson(
        await _apiClient.postJson(_communities, {
          'kind': kind.code,
          'name': name.trim(),
          'description': description.trim(),
          'rules': rules.trim(),
        }),
      );
    } on AppException catch (e) {
      if (e.type != AppErrorType.conflict) rethrow;
      throw const AppException(
        type: AppErrorType.conflict,
        message: 'Une communauté porte déjà ce nom.',
      );
    }
  }

  Future<Community> updateCommunity(
    String slug, {
    required String description,
    required String rules,
  }) async =>
      Community.fromJson(
        await _apiClient.putJson('$_communities/$slug', {
          'description': description.trim(),
          'rules': rules.trim(),
        }),
      );

  Future<Community> setMembership(String slug, {required bool joined}) async {
    final path = '$_communities/$slug/membership';
    return Community.fromJson(
      joined
          ? await _apiClient.putJson(path, const {})
          : await _apiClient.deleteJson(path),
    );
  }

  Future<List<CommunityMember>> fetchModerators(String slug) async =>
      (await _apiClient.getJsonList('$_communities/$slug/moderators'))
          .map(CommunityMember.fromJson)
          .toList(growable: false);

  // --- Posts ---

  Future<ResultPage<Post>> fetchPosts(
    String slug, {
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    PostTag? tag,
    int page = 0,
  }) =>
      _fetchPosts('$_communities/$slug/posts', page, {
        'sort': sort.code,
        'period': period.code,
        'tag': ?tag?.code,
      });

  /// Posts of every community.
  Future<ResultPage<Post>> searchPosts({
    String query = '',
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    int page = 0,
  }) =>
      _fetchPosts(_posts, page, {
        'q': query,
        'sort': sort.code,
        'period': period.code,
      });

  /// Posts of the communities that the member joined.
  Future<ResultPage<Post>> fetchHome({
    required PostSort sort,
    TopPeriod period = TopPeriod.all,
    int page = 0,
  }) =>
      _fetchPosts(
        '$_posts/home',
        page,
        {'sort': sort.code, 'period': period.code},
      );

  Future<ResultPage<Post>> fetchSaved({int page = 0}) =>
      _fetchPosts('$_posts/saved', page, const {});

  Future<Post> fetchPost(String id) async =>
      Post.fromJson(await _apiClient.getJson('$_posts/$id'));

  Future<Post> createPost(String slug, PostDraft draft) async => Post.fromJson(
        await _apiClient.postJson('$_communities/$slug/posts', draft.toJson()),
      );

  Future<Post> updatePost(String id, PostDraft draft) async =>
      Post.fromJson(await _apiClient.putJson('$_posts/$id', draft.toJson()));

  Future<void> deletePost(String id) =>
      _apiClient.sendWithoutBody('DELETE', '$_posts/$id');

  Future<Post> addPhoto(String postId, Uint8List bytes, String name) async =>
      Post.fromJson(
        await _apiClient.uploadFile('$_posts/$postId/images', bytes, name),
      );

  Future<Post> removePhoto(String postId, String imageId) async =>
      Post.fromJson(
        await _apiClient.deleteJson('$_posts/$postId/images/$imageId'),
      );

  /// [path] comes from a post or from its listing.
  String photoUrl(String path) => _apiClient.absoluteUrl(path);

  Future<void> setSaved(String id, {required bool saved}) =>
      _apiClient.sendWithoutBody(saved ? 'PUT' : 'DELETE', '$_posts/$id/saved');

  /// [direction] is 1, -1, or 0 to cancel the vote.
  Future<VoteResult> votePost(String id, int direction) =>
      _vote('$_posts/$id/vote', direction);

  // --- Comments ---

  Future<ResultPage<Comment>> fetchComments(
    String postId, {
    required ContributionSort sort,
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(
          '$_posts/$postId/comments',
          query: {'sort': sort.code, 'page': page},
        ),
        Comment.fromJson,
      );

  Future<Comment> createComment(
    String postId,
    String body, {
    String? parentId,
  }) async =>
      Comment.fromJson(
        await _apiClient.postJson(
          '$_posts/$postId/comments',
          {'body': body, 'parentId': parentId},
        ),
      );

  Future<Comment> updateComment(String id, String body) async =>
      Comment.fromJson(await _apiClient.putJson('$_comments/$id', {'body': body}));

  Future<void> deleteComment(String id) =>
      _apiClient.sendWithoutBody('DELETE', '$_comments/$id');

  /// [direction] is 1, -1, or 0 to cancel the vote.
  Future<VoteResult> voteComment(String id, int direction) =>
      _vote('$_comments/$id/vote', direction);

  // --- Members ---

  Future<MemberProfile> fetchMember(String id) async =>
      MemberProfile.fromJson(await _apiClient.getJson('$_members/$id'));

  Future<ResultPage<Post>> fetchMemberPosts(
    String id, {
    required PostSort sort,
    int page = 0,
  }) =>
      _fetchPosts('$_members/$id/posts', page, {'sort': sort.code});

  Future<ResultPage<MemberComment>> fetchMemberComments(
    String id, {
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient
            .getJson('$_members/$id/comments', query: {'page': page}),
        MemberComment.fromJson,
      );

  Future<ResultPage<BlockedMember>> fetchBlocked({int page = 0}) async =>
      ResultPage.fromJson(
        await _apiClient.getJson('$_members/blocked', query: {'page': page}),
        BlockedMember.fromJson,
      );

  Future<void> setBlocked(String id, {required bool blocked}) =>
      _apiClient.sendWithoutBody(
        blocked ? 'PUT' : 'DELETE',
        '$_members/$id/block',
      );

  // --- Moderators of a community ---

  Future<void> setPinned(String postId, {required bool pinned}) =>
      _apiClient.sendWithoutBody(pinned ? 'PUT' : 'DELETE', '$_posts/$postId/pin');

  Future<void> setLocked(String postId, {required bool locked}) => _apiClient
      .sendWithoutBody(locked ? 'PUT' : 'DELETE', '$_posts/$postId/lock');

  Future<void> hidePost(String postId, String reason) => _apiClient
      .sendWithoutBody('PUT', '$_posts/$postId/removal', {'reason': reason});

  Future<void> hideComment(String commentId, String reason) =>
      _apiClient.sendWithoutBody(
        'PUT',
        '$_comments/$commentId/removal',
        {'reason': reason},
      );

  Future<ResultPage<CommunityMember>> fetchMembers(
    String slug, {
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient
            .getJson('$_communities/$slug/members', query: {'page': page}),
        CommunityMember.fromJson,
      );

  Future<void> setModerator(
    String slug,
    String userId, {
    required bool moderator,
  }) =>
      _apiClient.sendWithoutBody(
        moderator ? 'PUT' : 'DELETE',
        '$_communities/$slug/moderators/$userId',
      );

  Future<ResultPage<CommunityBan>> fetchBans(String slug, {int page = 0}) async =>
      ResultPage.fromJson(
        await _apiClient
            .getJson('$_communities/$slug/bans', query: {'page': page}),
        CommunityBan.fromJson,
      );

  Future<void> ban(String slug, String userId, String reason) =>
      _apiClient.sendWithoutBody(
        'PUT',
        '$_communities/$slug/bans/$userId',
        {'reason': reason},
      );

  Future<void> unban(String slug, String userId) =>
      _apiClient.sendWithoutBody('DELETE', '$_communities/$slug/bans/$userId');

  // --- Helpers ---

  Future<ResultPage<Post>> _fetchPosts(
    String path,
    int page,
    Map<String, dynamic> query,
  ) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(path, query: {...query, 'page': page}),
        Post.fromJson,
      );

  Future<VoteResult> _vote(String path, int direction) async =>
      VoteResult.fromJson(
        direction == 0
            ? await _apiClient.deleteJson(path)
            : await _apiClient
                .putJson(path, {'direction': direction > 0 ? 'UP' : 'DOWN'}),
      );
}
