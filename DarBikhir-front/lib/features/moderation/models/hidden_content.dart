import 'report.dart';

/// A hidden content, as administrators see it.
class HiddenContent {
  const HiddenContent({
    required this.type,
    required this.id,
    required this.title,
    required this.text,
    required this.authorName,
    required this.hiddenReason,
    required this.hiddenAt,
    required this.isAutomatic,
  });

  factory HiddenContent.fromJson(Map<String, dynamic> json) => HiddenContent(
        type: ReportTargetType.values
            .firstWhere((type) => type.code == json['type']),
        id: json['id'].toString(),
        title: json['title'].toString(),
        text: json['text'].toString(),
        authorName: json['authorName'].toString(),
        hiddenReason: json['hiddenReason'].toString(),
        hiddenAt: DateTime.parse(json['hiddenAt'].toString()).toLocal(),
        isAutomatic: json['automatic'] == true,
      );

  final ReportTargetType type;
  final String id;

  /// For a comment, the title of its post.
  final String title;
  final String text;
  final String authorName;
  final String hiddenReason;
  final DateTime hiddenAt;

  /// Hidden because of its number of reports, without a decision yet.
  final bool isAutomatic;
}
