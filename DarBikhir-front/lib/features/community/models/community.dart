enum CommunityKind {
  city('CITY', 'Villes'),
  theme('THEME', 'Thèmes');

  const CommunityKind(this.code, this.label);
  final String code;
  final String label;
}

class Community {
  const Community({
    required this.slug,
    required this.kind,
    required this.name,
    required this.description,
  });

  factory Community.fromJson(Map<String, dynamic> json) => Community(
        slug: json['slug'].toString(),
        kind: CommunityKind.values
            .firstWhere((kind) => kind.code == json['kind']),
        name: json['name'].toString(),
        description: json['description'].toString(),
      );

  final String slug;
  final CommunityKind kind;
  final String name;
  final String description;
}

enum ContributionSort {
  newest('NEWEST', 'Récents'),
  top('TOP', 'Mieux notés');

  const ContributionSort(this.code, this.label);
  final String code;
  final String label;
}

/// The score of a content, and the vote of the reader: 1, -1, or 0 without a vote.
class VoteResult {
  const VoteResult({required this.score, required this.myVote});

  factory VoteResult.fromJson(Map<String, dynamic> json) => VoteResult(
        score: (json['score'] as num).toInt(),
        myVote: (json['myVote'] as num).toInt(),
      );

  final int score;
  final int myVote;
}

class Post {
  const Post({
    required this.id,
    required this.communitySlug,
    required this.communityName,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.body,
    required this.votes,
    required this.commentCount,
    required this.createdAt,
    this.isEdited = false,
    this.isHidden = false,
    this.hiddenReason,
  });

  factory Post.fromJson(Map<String, dynamic> json) => Post(
        id: json['id'].toString(),
        communitySlug: json['communitySlug'].toString(),
        communityName: json['communityName'].toString(),
        authorId: json['authorId'].toString(),
        authorName: json['authorName']?.toString() ?? '',
        title: json['title'].toString(),
        body: json['body'].toString(),
        votes: VoteResult.fromJson(json),
        commentCount: (json['commentCount'] as num).toInt(),
        createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
        isEdited: json['editedAt'] != null,
        isHidden: json['hidden'] == true,
        hiddenReason: json['hiddenReason']?.toString(),
      );

  final String id;
  final String communitySlug;
  final String communityName;
  final String authorId;
  final String authorName;
  final String title;
  final String body;
  final VoteResult votes;
  final int commentCount;
  final DateTime createdAt;
  final bool isEdited;

  /// Hidden by a moderator; only the author still receives the post, with the reason.
  final bool isHidden;
  final String? hiddenReason;

  Post withVotes(VoteResult value) => Post(
        id: id,
        communitySlug: communitySlug,
        communityName: communityName,
        authorId: authorId,
        authorName: authorName,
        title: title,
        body: body,
        votes: value,
        commentCount: commentCount,
        createdAt: createdAt,
        isEdited: isEdited,
        isHidden: isHidden,
        hiddenReason: hiddenReason,
      );
}

class Comment {
  const Comment({
    required this.id,
    this.authorId,
    this.authorName = '',
    this.body = '',
    this.votes = const VoteResult(score: 0, myVote: 0),
    required this.createdAt,
    this.isEdited = false,
    this.isRemoved = false,
    this.isHidden = false,
    this.hiddenReason,
    this.replies = const [],
  });

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
        id: json['id'].toString(),
        authorId: json['authorId']?.toString(),
        authorName: json['authorName']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        votes: VoteResult.fromJson(json),
        createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
        isEdited: json['editedAt'] != null,
        isRemoved: json['removed'] == true,
        isHidden: json['hidden'] == true,
        hiddenReason: json['hiddenReason']?.toString(),
        replies: (json['replies'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Comment.fromJson)
            .toList(growable: false),
      );

  final String id;

  /// Null for a removed comment.
  final String? authorId;
  final String authorName;
  final String body;
  final VoteResult votes;
  final DateTime createdAt;
  final bool isEdited;

  /// Placeholder of a comment that is gone, kept because it has replies.
  final bool isRemoved;

  /// Hidden by a moderator; only the author still receives the text, with the reason.
  final bool isHidden;
  final String? hiddenReason;
  final List<Comment> replies;

  Comment copyWith({VoteResult? votes, List<Comment>? replies}) => Comment(
        id: id,
        authorId: authorId,
        authorName: authorName,
        body: body,
        votes: votes ?? this.votes,
        createdAt: createdAt,
        isEdited: isEdited,
        isRemoved: isRemoved,
        isHidden: isHidden,
        hiddenReason: hiddenReason,
        replies: replies ?? this.replies,
      );
}
