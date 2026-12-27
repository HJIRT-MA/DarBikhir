enum ApplicationStatus {
  draft('DRAFT', 'Brouillon'),
  pending('PENDING', 'En attente'),
  approved('APPROVED', 'Approuvées'),
  refused('REFUSED', 'Refusées'),
  revoked('REVOKED', 'Retirées');

  const ApplicationStatus(this.code, this.listLabel);
  final String code;

  /// Name of the list of applications with this status.
  final String listLabel;
}

enum DocumentKind {
  idFront('ID_FRONT', 'Carte d’identité, recto'),
  idBack('ID_BACK', 'Carte d’identité, verso'),
  professionalProof('PROFESSIONAL_PROOF', 'Justificatif professionnel');

  const DocumentKind(this.code, this.label);
  final String code;
  final String label;
}

enum ProofType {
  tradeRegister('TRADE_REGISTER', 'Registre de commerce'),
  professionalTax('PROFESSIONAL_TAX', 'Attestation de taxe professionnelle'),
  autoEntrepreneur('AUTO_ENTREPRENEUR', 'Carte d’auto-entrepreneur');

  const ProofType(this.code, this.label);
  final String code;
  final String label;

  static ProofType? fromCode(Object? code) =>
      values.where((type) => type.code == code).firstOrNull;
}

DateTime? _readDate(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toLocal();

class ApplicationDocument {
  const ApplicationDocument({
    required this.id,
    required this.kind,
    required this.contentType,
    required this.isAvailable,
  });

  factory ApplicationDocument.fromJson(Map<String, dynamic> json) =>
      ApplicationDocument(
        id: json['id'] as String,
        kind: DocumentKind.values.firstWhere((kind) => kind.code == json['kind']),
        contentType: json['contentType'] as String,
        isAvailable: json['available'] == true,
      );

  final String id;
  final DocumentKind kind;
  final String contentType;

  /// False once the server deleted the file.
  final bool isAvailable;

  bool get isPdf => contentType == 'application/pdf';
}

class SemsarApplication {
  const SemsarApplication({
    required this.id,
    required this.status,
    this.proofType,
    this.reason,
    this.submittedAt,
    this.decidedAt,
    this.documentsDeletedAt,
    this.documents = const [],
  });

  factory SemsarApplication.fromJson(Map<String, dynamic> json) =>
      SemsarApplication(
        id: json['id'] as String,
        status: ApplicationStatus.values
            .firstWhere((status) => status.code == json['status']),
        proofType: ProofType.fromCode(json['proofType']),
        reason: json['reason'] as String?,
        submittedAt: _readDate(json['submittedAt']),
        decidedAt: _readDate(json['decidedAt']),
        documentsDeletedAt: _readDate(json['documentsDeletedAt']),
        documents: (json['documents'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ApplicationDocument.fromJson)
            .toList(growable: false),
      );

  final String id;
  final ApplicationStatus status;
  final ProofType? proofType;

  /// Why it was refused, or the approval withdrawn.
  final String? reason;
  final DateTime? submittedAt;
  final DateTime? decidedAt;
  final DateTime? documentsDeletedAt;
  final List<ApplicationDocument> documents;

  bool get isComplete => documents.length == DocumentKind.values.length;

  ApplicationDocument? documentOf(DocumentKind kind) =>
      documents.where((document) => document.kind == kind).firstOrNull;
}

/// The member's open application, or the latest one.
class MyApplication {
  const MyApplication({
    required this.application,
    required this.canApply,
    required this.retentionDays,
  });

  factory MyApplication.fromJson(Map<String, dynamic> json) {
    final application = json['application'];
    return MyApplication(
      application: application is Map<String, dynamic>
          ? SemsarApplication.fromJson(application)
          : null,
      canApply: json['canApply'] == true,
      retentionDays: (json['retentionDays'] as num).toInt(),
    );
  }

  final SemsarApplication? application;
  final bool canApply;
  final int retentionDays;
}

/// An application as administrators see it.
class ReviewedApplication {
  const ReviewedApplication({
    required this.application,
    required this.applicantName,
    required this.applicantEmail,
    required this.isApplicantSuspended,
  });

  factory ReviewedApplication.fromJson(Map<String, dynamic> json) =>
      ReviewedApplication(
        application: SemsarApplication.fromJson(
          json['application'] as Map<String, dynamic>,
        ),
        applicantName: json['applicantName'] as String,
        applicantEmail: json['applicantEmail'] as String?,
        isApplicantSuspended: json['applicantSuspended'] == true,
      );

  final SemsarApplication application;
  final String applicantName;
  final String? applicantEmail;
  final bool isApplicantSuspended;
}
