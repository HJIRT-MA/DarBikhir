import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../data/community_repository.dart';
import '../models/community.dart';

class PostListController extends PagedListController<Post> {
  PostListController({required this._repository, required this._slug});

  final CommunityRepository _repository;
  final String _slug;
  ContributionSort _sort = ContributionSort.newest;

  ContributionSort get sort => _sort;

  Future<void> sortBy(ContributionSort sort) {
    _sort = sort;
    return refresh();
  }

  @override
  Future<ResultPage<Post>> fetchPage(int page) =>
      _repository.fetchPosts(_slug, sort: _sort, page: page);

  @override
  String idOf(Post item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les publications.';
}

class CommentListController extends PagedListController<Comment> {
  CommentListController({required this._repository, required this._postId});

  final CommunityRepository _repository;
  final String _postId;
  ContributionSort _sort = ContributionSort.newest;

  ContributionSort get sort => _sort;

  Future<void> sortBy(ContributionSort sort) {
    _sort = sort;
    return refresh();
  }

  /// Updates a comment or a reply in place.
  void showVotes(String commentId, VoteResult votes) {
    Comment update(Comment comment) =>
        comment.id == commentId ? comment.copyWith(votes: votes) : comment;
    replaceAll(
      (comment) => update(comment)
          .copyWith(replies: comment.replies.map(update).toList(growable: false)),
    );
  }

  @override
  Future<ResultPage<Comment>> fetchPage(int page) =>
      _repository.fetchComments(_postId, sort: _sort, page: page);

  @override
  String idOf(Comment item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les commentaires.';
}
