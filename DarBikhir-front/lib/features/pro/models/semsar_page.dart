import 'semsar_application.dart';

/// What semsars write about themselves.
class ProfessionalProfile {
  const ProfessionalProfile({
    required this.userId,
    this.agencyName,
    this.activityZone,
    this.presentation,
    required this.isPublished,
  });

  factory ProfessionalProfile.fromJson(Map<String, dynamic> json) =>
      ProfessionalProfile(
        userId: json['userId'] as String,
        agencyName: json['agencyName'] as String?,
        activityZone: json['activityZone'] as String?,
        presentation: json['presentation'] as String?,
        isPublished: json['published'] == true,
      );

  final String userId;
  final String? agencyName;
  final String? activityZone;
  final String? presentation;

  /// False when DarBikhir did not verify this semsar: there is no public page.
  final bool isPublished;
}

/// Public page of a verified semsar.
class SemsarPage {
  const SemsarPage({
    required this.fullName,
    this.city,
    this.agencyName,
    this.activityZone,
    this.presentation,
    required this.verifiedAt,
    required this.proofType,
    required this.publishedListings,
  });

  factory SemsarPage.fromJson(Map<String, dynamic> json) => SemsarPage(
        fullName: json['fullName'] as String,
        city: json['city'] as String?,
        agencyName: json['agencyName'] as String?,
        activityZone: json['activityZone'] as String?,
        presentation: json['presentation'] as String?,
        verifiedAt: DateTime.parse(json['verifiedAt'] as String).toLocal(),
        proofType: ProofType.fromCode(json['proofType']),
        publishedListings: (json['publishedListings'] as num).toInt(),
      );

  final String fullName;
  final String? city;
  final String? agencyName;
  final String? activityZone;
  final String? presentation;
  final DateTime verifiedAt;
  final ProofType? proofType;
  final int publishedListings;
}
