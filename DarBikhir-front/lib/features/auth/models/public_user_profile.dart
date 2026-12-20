class PublicUserProfile {
  const PublicUserProfile({
    required this.id,
    required this.fullName,
    this.city,
    this.createdAt,
  });

  factory PublicUserProfile.fromJson(Map<String, dynamic> json) {
    return PublicUserProfile(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      city: json['city']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  final String id;
  final String fullName;
  final String? city;
  final DateTime? createdAt;
}
