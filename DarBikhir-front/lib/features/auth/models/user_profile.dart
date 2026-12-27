class UserProfile {
  const UserProfile({
    required this.id,
    required this.keycloakId,
    required this.fullName,
    this.email,
    this.phone,
    this.city,
    required this.status,
    required this.roles,
    this.createdAt,
    this.updatedAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    final parsedRoles = rawRoles is List
        ? rawRoles.map((e) => e.toString().toUpperCase()).toList(growable: false)
        : const <String>[];

    return UserProfile(
      id: json['id']?.toString() ?? '',
      keycloakId: json['keycloakId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      city: json['city']?.toString(),
      status: json['status']?.toString().toUpperCase() ?? 'ACTIVE',
      roles: parsedRoles,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  final String id;
  final String keycloakId;
  final String fullName;
  final String? email;
  final String? phone;
  final String? city;
  final String status;
  final List<String> roles;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get primaryRoleCode {
    if (roles.contains('ADMIN')) return 'ADMIN';
    if (roles.contains('SEMSAR')) return 'SEMSAR';
    if (roles.contains('OWNER')) return 'OWNER';
    if (roles.contains('USER')) return 'USER';
    return roles.isNotEmpty ? roles.first : 'USER';
  }

  String get primaryRoleLabel => roleLabelFor(primaryRoleCode);

  static String roleLabelFor(String roleCode) {
    switch (roleCode.toUpperCase()) {
      case 'ADMIN':
        return 'Administrateur';
      case 'SEMSAR':
        return 'Professionnel';
      case 'OWNER':
        return 'Propriétaire';
      case 'USER':
      default:
        return 'Utilisateur';
    }
  }

  String get statusLabel {
    switch (status.toUpperCase()) {
      case 'SUSPENDED':
        return 'Suspendu';
      case 'ACTIVE':
      default:
        return 'Actif';
    }
  }

  bool get canPublishListings =>
      !isSuspended && (roles.contains('OWNER') || roles.contains('SEMSAR'));

  bool get isSemsar => !isSuspended && roles.contains('SEMSAR');

  bool get canModerate => !isSuspended && roles.contains('ADMIN');

  bool get isSuspended => status.toUpperCase() == 'SUSPENDED';
}
