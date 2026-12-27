import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../shared/paging/result_page.dart';
import '../models/prospect.dart';
import '../models/semsar_application.dart';
import '../models/semsar_page.dart';

/// Verification of the semsars, professional pages and prospects.
class ProRepository {
  ProRepository({required this._apiClient});

  static const _applications = '/api/v1/semsar-applications';
  static const _reviews = '/api/v1/admin/semsar-applications';
  static const _semsars = '/api/v1/semsars';
  static const _prospects = '/api/v1/crm/prospects';

  final ApiClient _apiClient;

  // --- Application of the member ---

  Future<MyApplication> fetchMyApplication() async =>
      MyApplication.fromJson(await _apiClient.getJson('$_applications/mine'));

  Future<void> startApplication() => _apiClient.postJson(_applications);

  Future<void> addDocument(
    String applicationId,
    DocumentKind kind,
    Uint8List bytes,
    String filename,
  ) =>
      _apiClient.uploadFile(
        '$_applications/$applicationId/documents?kind=${kind.code}',
        bytes,
        filename,
      );

  Future<Uint8List> readOwnDocument(String applicationId, String documentId) =>
      _apiClient
          .getBytes('$_applications/$applicationId/documents/$documentId');

  Future<void> submitApplication(String applicationId, ProofType proofType) =>
      _apiClient.postJson(
        '$_applications/$applicationId/submit',
        {'proofType': proofType.code},
      );

  Future<void> deleteApplication(String applicationId) =>
      _apiClient.sendWithoutBody('DELETE', '$_applications/$applicationId');

  // --- Administrators ---

  Future<ResultPage<ReviewedApplication>> fetchApplications(
    ApplicationStatus status, {
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(
          _reviews,
          query: {'status': status.code, 'page': page},
        ),
        ReviewedApplication.fromJson,
      );

  /// Each call is written in the audit log of the server.
  Future<Uint8List> readDocumentAsAdmin(
    String applicationId,
    String documentId,
  ) =>
      _apiClient.getBytes('$_reviews/$applicationId/documents/$documentId');

  Future<void> approve(String applicationId) => _apiClient
      .postJson('$_reviews/$applicationId/decision', {'approved': true});

  Future<void> refuse(String applicationId, String reason) =>
      _apiClient.postJson(
        '$_reviews/$applicationId/decision',
        {'approved': false, 'reason': reason},
      );

  Future<void> revoke(String applicationId, String reason) => _apiClient
      .postJson('$_reviews/$applicationId/revocation', {'reason': reason});

  // --- Professional page ---

  Future<SemsarPage> fetchSemsarPage(String userId) async =>
      SemsarPage.fromJson(await _apiClient.getJson('$_semsars/$userId'));

  Future<ProfessionalProfile> fetchMyProfile() async =>
      ProfessionalProfile.fromJson(await _apiClient.getJson('$_semsars/me'));

  Future<ProfessionalProfile> updateMyProfile({
    required String agencyName,
    required String activityZone,
    required String presentation,
  }) async =>
      ProfessionalProfile.fromJson(
        await _apiClient.putJson('$_semsars/me', {
          'agencyName': agencyName,
          'activityZone': activityZone,
          'presentation': presentation,
        }),
      );

  // --- Prospects ---

  Future<ProDashboard> fetchDashboard() async =>
      ProDashboard.fromJson(await _apiClient.getJson('/api/v1/crm/dashboard'));

  Future<ResultPage<Prospect>> fetchProspects(
    ProspectStage stage, {
    int page = 0,
  }) async =>
      ResultPage.fromJson(
        await _apiClient.getJson(
          _prospects,
          query: {'stage': stage.code, 'page': page},
        ),
        Prospect.fromJson,
      );

  Future<void> addProspect(ProspectDraft draft) =>
      _apiClient.postJson(_prospects, draft.toJson());

  Future<void> updateProspect(String id, ProspectDraft draft) =>
      _apiClient.putJson('$_prospects/$id', draft.toJson());

  Future<void> moveProspect(String id, ProspectStage stage) =>
      _apiClient.putJson('$_prospects/$id/stage', {'stage': stage.code});

  Future<void> deleteProspect(String id) =>
      _apiClient.sendWithoutBody('DELETE', '$_prospects/$id');
}
