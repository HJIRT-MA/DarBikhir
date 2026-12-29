enum ReportTargetType {
  post('POST', 'Publication'),
  comment('COMMENT', 'Commentaire'),
  listing('LISTING', 'Annonce');

  const ReportTargetType(this.code, this.label);
  final String code;
  final String label;
}

enum ReportReason {
  spam('SPAM', 'Publicité ou spam'),
  fraud('FRAUD', 'Arnaque ou fraude'),
  offensive('OFFENSIVE', 'Propos injurieux ou haineux'),
  misleading('MISLEADING', 'Informations trompeuses'),
  other('OTHER', 'Autre raison');

  const ReportReason(this.code, this.label);
  final String code;
  final String label;
}

/// An open report, as moderators see it.
class Report {
  const Report({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.targetText,
    required this.targetAuthorName,
    this.isTargetHidden = false,
    required this.reason,
    this.details,
    this.reporterName,
    required this.createdAt,
  });

  factory Report.fromJson(Map<String, dynamic> json) => Report(
        id: json['id'].toString(),
        targetType: ReportTargetType.values
            .firstWhere((type) => type.code == json['targetType']),
        targetId: json['targetId'].toString(),
        targetTitle: json['targetTitle'].toString(),
        targetText: json['targetText'].toString(),
        targetAuthorName: json['targetAuthorName'].toString(),
        isTargetHidden: json['targetHiddenAutomatically'] == true,
        reason: ReportReason.values
            .firstWhere((reason) => reason.code == json['reason']),
        details: json['details']?.toString(),
        reporterName: json['reporterName']?.toString(),
        createdAt: DateTime.parse(json['createdAt'].toString()).toLocal(),
      );

  final String id;
  final ReportTargetType targetType;
  final String targetId;

  /// For a comment, the title of its post.
  final String targetTitle;
  final String targetText;
  final String targetAuthorName;

  /// Already hidden because of its number of reports, until a moderator decides.
  final bool isTargetHidden;
  final ReportReason reason;
  final String? details;

  /// Null for the moderators of a community, who do not learn who reported.
  final String? reporterName;
  final DateTime createdAt;
}
