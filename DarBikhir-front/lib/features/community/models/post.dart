import '../../listings/models/listing.dart';

/// A choice of a list order, with the text of its chip.
abstract interface class SortOption {
  String get code;
  String get label;
}

/// Order of the comments.
enum ContributionSort implements SortOption {
  newest('NEWEST', 'Récents'),
  top('TOP', 'Mieux notés');

  const ContributionSort(this.code, this.label);
  @override
  final String code;
  @override
  final String label;
}

enum PostSort implements SortOption {
  hot('HOT', 'Tendances'),
  newest('NEWEST', 'Récents'),
  top('TOP', 'Mieux notés');

  const PostSort(this.code, this.label);
  @override
  final String code;
  @override
  final String label;
}

/// Age of the posts in the [PostSort.top] order.
enum TopPeriod implements SortOption {
  day('DAY', 'Aujourd’hui'),
  week('WEEK', 'Semaine'),
  month('MONTH', 'Mois'),
  all('ALL', 'Toujours');

  const TopPeriod(this.code, this.label);
  @override
  final String code;
  @override
  final String label;
}

enum PostTag {
  question('QUESTION', 'Question'),
  advice('ADVICE', 'Conseil'),
  review('REVIEW', 'Avis'),
  lookingFor('LOOKING_FOR', 'Recherche'),
  warning('WARNING', 'Alerte');

  const PostTag(this.code, this.label);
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

class PostImage {
  const PostImage({required this.id, required this.url});

  factory PostImage.fromJson(Map<String, dynamic> json) =>
      PostImage(id: json['id'].toString(), url: json['url'].toString());

  final String id;

  /// Path on the API server.
  final String url;
}

/// The listing shown under a post.
class AttachedListing {
  const AttachedListing({
    required this.id,
    this.isAvailable = true,
    this.title = '',
    this.place = '',
    this.priceLabel = '',
    this.coverUrl,
  });

  factory AttachedListing.fromJson(Map<String, dynamic> json) {
    if (json['available'] != true) {
      return AttachedListing(id: json['id'].toString(), isAvailable: false);
    }
    final rentalType = RentalType.values
        .firstWhere((type) => type.code == json['rentalType']);
    return AttachedListing(
      id: json['id'].toString(),
      title: json['title'].toString(),
      place: '${json['district']}, ${json['city']}',
      priceLabel: '${formatPrice((json['price'] as num).toDouble())}'
          ' / ${rentalType.priceUnit}',
      coverUrl: json['coverUrl']?.toString(),
    );
  }

  /// A listing that the member has just chosen.
  factory AttachedListing.of(Listing listing) => AttachedListing(
        id: listing.id,
        isAvailable: listing.isPublished,
        title: listing.title,
        place: '${listing.district}, ${listing.city}',
        priceLabel: '${formatPrice(listing.price)}'
            ' / ${listing.rentalType.priceUnit}',
        coverUrl: listing.images.firstOrNull?.url,
      );

  final String id;

  /// False once the listing is no longer online; the other fields are then empty.
  final bool isAvailable;
  final String title;
  final String place;
  final String priceLabel;

  /// Path on the API server.
  final String? coverUrl;
}

/// What the author types; the photos are sent separately.
class PostDraft {
  const PostDraft({
    required this.title,
    required this.body,
    this.tag,
    this.linkUrl = '',
    this.listingId,
  });

  final String title;
  final String body;
  final PostTag? tag;
  final String linkUrl;
  final String? listingId;

  Map<String, dynamic> toJson() => {
        'title': title.trim(),
        'body': body.trim(),
        'tag': tag?.code,
        'linkUrl': linkUrl.trim(),
        'listingId': listingId,
      };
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
    this.tag,
    this.linkUrl,
    this.listing,
    this.images = const [],
    required this.votes,
    required this.commentCount,
    required this.createdAt,
    this.isEdited = false,
    this.isSaved = false,
    this.isPinned = false,
    this.isLocked = false,
    this.canModerate = false,
    this.isHidden = false,
    this.hiddenReason,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    final listing = json['listing'];
    return Post(
      id: json['id'].toString(),
      communitySlug: json['communitySlug'].toString(),
      communityName: json['communityName'].toString(),
      authorId: json['authorId'].toString(),
      authorName: json['authorName']?.toString() ?? '',
      title: json['title'].toString(),
      body: json['body'].toString(),
      tag: PostTag.values.where((tag) => tag.code == json['tag']).firstOrNull,
      linkUrl: json['linkUrl']?.toString(),
      listing: listing is Map<String, dynamic>
          ? AttachedListing.fromJson(listing)
          : null,
      images: (json['images'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PostImage.fromJson)
          .toList(growable: false),
      votes: VoteResult.fromJson(json),
      commentCount: (json['commentCount'] as num).toInt(),
      createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
      isEdited: json['editedAt'] != null,
      isSaved: json['saved'] == true,
      isPinned: json['pinned'] == true,
      isLocked: json['locked'] == true,
      canModerate: json['canModerate'] == true,
      isHidden: json['hidden'] == true,
      hiddenReason: json['hiddenReason']?.toString(),
    );
  }

  final String id;
  final String communitySlug;
  final String communityName;
  final String authorId;
  final String authorName;
  final String title;
  final String body;
  final PostTag? tag;
  final String? linkUrl;
  final AttachedListing? listing;
  final List<PostImage> images;
  final VoteResult votes;
  final int commentCount;
  final DateTime createdAt;
  final bool isEdited;
  final bool isSaved;

  /// Shown first in its community.
  final bool isPinned;

  /// Nobody can comment any more.
  final bool isLocked;

  /// True when the reader moderates the community of the post.
  final bool canModerate;

  /// Hidden by a moderator; only the author still receives the post, with the reason.
  final bool isHidden;
  final String? hiddenReason;

  Post copyWith({VoteResult? votes, bool? isSaved}) => Post(
        id: id,
        communitySlug: communitySlug,
        communityName: communityName,
        authorId: authorId,
        authorName: authorName,
        title: title,
        body: body,
        tag: tag,
        linkUrl: linkUrl,
        listing: listing,
        images: images,
        votes: votes ?? this.votes,
        commentCount: commentCount,
        createdAt: createdAt,
        isEdited: isEdited,
        isSaved: isSaved ?? this.isSaved,
        isPinned: isPinned,
        isLocked: isLocked,
        canModerate: canModerate,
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

  /// Replies at every depth.
  int get replyCount =>
      replies.fold(0, (total, reply) => total + 1 + reply.replyCount);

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
