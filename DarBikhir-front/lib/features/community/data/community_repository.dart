import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/community.dart';

class CommunityRepository {
  CommunityRepository({required this._apiClient});

  static const _communities = '/api/v1/communities';
  static const _posts = '/api/v1/posts';
  static const _comments = '/api/v1/comments';

  final ApiClient _apiClient;

  Future<List<Community>> fetchCommunities() async =>
      (await _apiClient.getJsonList(_communities))
          .map(Community.fromJson)
          .toList(growable: false);

  Future<Community> fetchCommunity(String slug) async =>
      Community.fromJson(await _apiClient.getJson('$_communities/$slug'));

  Future<ResultPage<Post>> fetchPosts(
    String slug, {
    required ContributionSort sort,
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(
          '$_communities/$slug/posts',
          query: {'sort': sort.code, 'page': page},
        ),
        Post.fromJson,
      );

  Future<Post> fetchPost(String id) async =>
      Post.fromJson(await _apiClient.getJson('$_posts/$id'));

  Future<Post> createPost(String slug, String title, String body) async =>
      Post.fromJson(
        await _apiClient.postJson(
          '$_communities/$slug/posts',
          {'title': title, 'body': body},
        ),
      );

  Future<Post> updatePost(String id, String title, String body) async =>
      Post.fromJson(
        await _apiClient.putJson('$_posts/$id', {'title': title, 'body': body}),
      );

  Future<void> deletePost(String id) =>
      _apiClient.sendWithoutBody('DELETE', '$_posts/$id');

  /// [direction] is 1, -1, or 0 to cancel the vote.
  Future<VoteResult> votePost(String id, int direction) =>
      _vote('$_posts/$id/vote', direction);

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

  Future<VoteResult> _vote(String path, int direction) async =>
      VoteResult.fromJson(
        direction == 0
            ? await _apiClient.deleteJson(path)
            : await _apiClient
                .putJson(path, {'direction': direction > 0 ? 'UP' : 'DOWN'}),
      );
}
