import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import '../models/post.dart';

/// Where a list of posts comes from: a community, the home feed, a search...
typedef PostSource = Future<ResultPage<Post>> Function(
  PostSort sort,
  TopPeriod period,
  PostTag? tag,
  int page,
);

class PostListController extends PagedListController<Post> {
  PostListController({
    required this._repository,
    required this._source,
    this._sort = PostSort.hot,
  });

  final CommunityRepository _repository;
  final PostSource _source;
  PostSort _sort;
  TopPeriod _period = TopPeriod.all;
  PostTag? _tag;

  PostSort get sort => _sort;
  TopPeriod get period => _period;
  PostTag? get tag => _tag;

  Future<void> sortBy(PostSort sort) {
    _sort = sort;
    return refresh();
  }

  Future<void> limitTo(TopPeriod period) {
    _period = period;
    return refresh();
  }

  /// Null shows every tag.
  Future<void> filterBy(PostTag? tag) {
    _tag = tag;
    return refresh();
  }

  Future<void> vote(Post post, int direction) async {
    final votes = await _repository.votePost(post.id, direction);
    replaceAll((item) => item.id == post.id ? item.copyWith(votes: votes) : item);
  }

  Future<void> toggleSaved(Post post) async {
    await _repository.setSaved(post.id, saved: !post.isSaved);
    replaceAll(
      (item) =>
          item.id == post.id ? item.copyWith(isSaved: !post.isSaved) : item,
    );
  }

  @override
  Future<ResultPage<Post>> fetchPage(int page) =>
      _source(_sort, _period, _tag, page);

  @override
  String idOf(Post item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les publications.';
}

class CommentListController extends PagedListController<Comment> {
  CommentListController({required this._repository, required this._postId});

  final CommunityRepository _repository;
  final String _postId;
  final Set<String> _collapsed = {};
  ContributionSort _sort = ContributionSort.newest;

  ContributionSort get sort => _sort;

  Future<void> sortBy(ContributionSort sort) {
    _sort = sort;
    return refresh();
  }

  bool isCollapsed(Comment comment) => _collapsed.contains(comment.id);

  void toggleCollapsed(Comment comment) {
    if (!_collapsed.remove(comment.id)) {
      _collapsed.add(comment.id);
    }
    notifyListeners();
  }

  /// Updates a comment in place, at any depth.
  void showVotes(String commentId, VoteResult votes) {
    Comment update(Comment comment) => comment.id == commentId
        ? comment.copyWith(votes: votes)
        : comment.copyWith(
            replies: comment.replies.map(update).toList(growable: false),
          );
    replaceAll(update);
  }

  @override
  Future<ResultPage<Comment>> fetchPage(int page) =>
      _repository.fetchComments(_postId, sort: _sort, page: page);

  @override
  String idOf(Comment item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les commentaires.';
}

class MemberCommentsController extends PagedListController<MemberComment> {
  MemberCommentsController({required this._repository, required this._memberId});

  final CommunityRepository _repository;
  final String _memberId;

  @override
  Future<ResultPage<MemberComment>> fetchPage(int page) =>
      _repository.fetchMemberComments(_memberId, page: page);

  @override
  String idOf(MemberComment item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les commentaires.';
}

class BlockedMembersController extends PagedListController<BlockedMember> {
  BlockedMembersController({required this._repository});

  final CommunityRepository _repository;

  @override
  Future<ResultPage<BlockedMember>> fetchPage(int page) =>
      _repository.fetchBlocked(page: page);

  @override
  String idOf(BlockedMember item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les membres bloqués.';
}

class CommunityMembersController extends PagedListController<CommunityMember> {
  CommunityMembersController({required this._repository, required this._slug});

  final CommunityRepository _repository;
  final String _slug;

  @override
  Future<ResultPage<CommunityMember>> fetchPage(int page) =>
      _repository.fetchMembers(_slug, page: page);

  @override
  String idOf(CommunityMember item) => item.userId;

  @override
  String get loadErrorMessage => 'Impossible de charger les membres.';
}

class CommunityBansController extends PagedListController<CommunityBan> {
  CommunityBansController({required this._repository, required this._slug});

  final CommunityRepository _repository;
  final String _slug;

  @override
  Future<ResultPage<CommunityBan>> fetchPage(int page) =>
      _repository.fetchBans(_slug, page: page);

  @override
  String idOf(CommunityBan item) => item.userId;

  @override
  String get loadErrorMessage => 'Impossible de charger les membres exclus.';
}
