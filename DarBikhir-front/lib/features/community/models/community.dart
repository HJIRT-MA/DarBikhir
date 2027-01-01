enum CommunityKind {
  city('CITY', 'Villes', 'Ville'),
  district('DISTRICT', 'Quartiers', 'Quartier'),
  theme('THEME', 'Thèmes', 'Thème');

  const CommunityKind(this.code, this.label, this.singular);
  final String code;
  final String label;
  final String singular;
}

/// The details of a community that does not exist yet.
typedef CommunityDraft = ({
  CommunityKind kind,
  String name,
  String description,
  String rules,
});

class Community {
  const Community({
    required this.slug,
    required this.kind,
    required this.name,
    required this.description,
    this.rules = '',
    this.memberCount = 0,
    this.isJoined = false,
    this.canModerate = false,
    this.isBanned = false,
  });

  factory Community.fromJson(Map<String, dynamic> json) => Community(
        slug: json['slug'].toString(),
        kind: CommunityKind.values
            .firstWhere((kind) => kind.code == json['kind']),
        name: json['name'].toString(),
        description: json['description'].toString(),
        rules: json['rules']?.toString() ?? '',
        memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
        isJoined: json['joined'] == true,
        canModerate: json['moderator'] == true,
        isBanned: json['banned'] == true,
      );

  final String slug;
  final CommunityKind kind;
  final String name;
  final String description;

  /// One rule per line; empty when there is none.
  final String rules;
  final int memberCount;
  final bool isJoined;

  /// True for a moderator of the community and for an administrator.
  final bool canModerate;

  /// The member can still read, but no longer take part.
  final bool isBanned;

  String get memberLabel =>
      memberCount < 2 ? '$memberCount membre' : '$memberCount membres';
}

class CommunityMember {
  const CommunityMember({
    required this.userId,
    required this.name,
    required this.isModerator,
  });

  factory CommunityMember.fromJson(Map<String, dynamic> json) =>
      CommunityMember(
        userId: json['userId'].toString(),
        name: json['name'].toString(),
        isModerator: json['role'] == 'MODERATOR',
      );

  final String userId;
  final String name;
  final bool isModerator;
}

class CommunityBan {
  const CommunityBan({
    required this.userId,
    required this.name,
    required this.reason,
    required this.createdAt,
  });

  factory CommunityBan.fromJson(Map<String, dynamic> json) => CommunityBan(
        userId: json['userId'].toString(),
        name: json['name'].toString(),
        reason: json['reason'].toString(),
        createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
      );

  final String userId;
  final String name;
  final String reason;
  final DateTime createdAt;
}

/// What a member did in the communities.
class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.name,
    this.isVerifiedSemsar = false,
    required this.memberSince,
    this.karma = 0,
    this.postCount = 0,
    this.commentCount = 0,
    this.isBlocked = false,
  });

  factory MemberProfile.fromJson(Map<String, dynamic> json) => MemberProfile(
        id: json['id'].toString(),
        name: json['name'].toString(),
        isVerifiedSemsar: json['verifiedSemsar'] == true,
        memberSince: DateTime.parse(json['memberSince'].toString()).toLocal(),
        karma: (json['karma'] as num).toInt(),
        postCount: (json['postCount'] as num).toInt(),
        commentCount: (json['commentCount'] as num).toInt(),
        isBlocked: json['blocked'] == true,
      );

  final String id;
  final String name;
  final bool isVerifiedSemsar;
  final DateTime memberSince;

  /// Votes received by the posts and the comments.
  final int karma;
  final int postCount;
  final int commentCount;

  /// True when the reader blocked this member.
  final bool isBlocked;
}

/// A comment in the profile of its author.
class MemberComment {
  const MemberComment({
    required this.id,
    required this.postId,
    required this.postTitle,
    required this.communityName,
    required this.body,
    required this.score,
    required this.createdAt,
  });

  factory MemberComment.fromJson(Map<String, dynamic> json) => MemberComment(
        id: json['id'].toString(),
        postId: json['postId'].toString(),
        postTitle: json['postTitle'].toString(),
        communityName: json['communityName'].toString(),
        body: json['body'].toString(),
        score: (json['score'] as num).toInt(),
        createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
      );

  final String id;
  final String postId;
  final String postTitle;
  final String communityName;
  final String body;
  final int score;
  final DateTime createdAt;
}

class BlockedMember {
  const BlockedMember({required this.id, required this.name});

  factory BlockedMember.fromJson(Map<String, dynamic> json) =>
      BlockedMember(id: json['id'].toString(), name: json['name'].toString());

  final String id;
  final String name;
}
