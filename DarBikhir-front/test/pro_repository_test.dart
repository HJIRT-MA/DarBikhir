import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/features/pro/data/pro_repository.dart';
import 'package:darbikhir_front/features/pro/models/prospect.dart';
import 'package:darbikhir_front/features/pro/models/semsar_application.dart';

import 'fakes.dart';
import 'scripted_api.dart';

const _application = {
  'id': 'a1',
  'status': 'REFUSED',
  'proofType': 'AUTO_ENTREPRENEUR',
  'reason': 'Carte illisible',
  'submittedAt': '2027-03-01T10:00:00Z',
  'decidedAt': '2027-03-02T10:00:00Z',
  'documentsDeletedAt': '2027-04-01T10:00:00Z',
  'documents': [
    {
      'id': 'd1',
      'kind': 'ID_FRONT',
      'contentType': 'application/pdf',
      'available': false,
    },
  ],
};

(ProRepository, ScriptedAdapter) _repository(Object? body, [int status = 200]) {
  final adapter = ScriptedAdapter([status], body);
  return (ProRepository(apiClient: apiClientWith(adapter)), adapter);
}

void main() {
  test('reads the application of the member', () async {
    final (repository, adapter) = _repository(
      {'application': _application, 'canApply': true, 'retentionDays': 30},
    );
    final mine = await repository.fetchMyApplication();
    final application = mine.application!;
    expect(adapter.requests.single.path, '/api/v1/semsar-applications/mine');
    expect(mine.canApply, isTrue);
    expect(application.status, ApplicationStatus.refused);
    expect(application.proofType, ProofType.autoEntrepreneur);
    expect(application.isComplete, isFalse);
    expect(application.documentOf(DocumentKind.idFront)!.isPdf, isTrue);
    expect(application.documentOf(DocumentKind.idFront)!.isAvailable, isFalse);
    expect(application.documentOf(DocumentKind.idBack), isNull);
  });

  test('a member without application has none', () async {
    final (repository, _) = _repository(
      {'application': null, 'canApply': true, 'retentionDays': 30},
    );
    expect((await repository.fetchMyApplication()).application, isNull);
  });

  test('sends a document as a file, with its kind', () async {
    final (repository, adapter) = _repository(_application, 201);
    await repository.addDocument(
      'a1',
      DocumentKind.professionalProof,
      transparentPng,
      'rc.png',
    );
    expect(
      adapter.requests.single.path,
      '/api/v1/semsar-applications/a1/documents?kind=PROFESSIONAL_PROOF',
    );
    expect(adapter.contentTypes.single, startsWith('multipart/form-data'));
  });

  test('a refusal carries its reason', () async {
    final (repository, adapter) = _repository(const <String, dynamic>{});
    await repository.refuse('a1', 'Carte illisible');
    final request = adapter.requests.single;
    expect(request.path, '/api/v1/admin/semsar-applications/a1/decision');
    expect(request.data, {'approved': false, 'reason': 'Carte illisible'});
  });

  test('reads the dashboard, zero included', () async {
    final (repository, _) = _repository({
      'prospects': {'NEW': 2, 'WON': 1},
      'publishedListings': 4,
    });
    final dashboard = await repository.fetchDashboard();
    expect(dashboard.prospects[ProspectStage.isNew], 2);
    expect(dashboard.prospects[ProspectStage.lost], 0);
    expect(dashboard.publishedListings, 4);
  });

  test('lists the prospects of a stage', () async {
    final (repository, adapter) = _repository({
      'content': [
        {
          'id': 'p1',
          'name': 'Yassine',
          'phone': null,
          'notes': null,
          'stage': 'VISIT',
          'listingId': 'l1',
          'listingTitle': 'Studio',
          'conversationId': null,
          'updatedAt': '2027-03-01T10:00:00Z',
        },
      ],
      'page': 0,
      'totalElements': 1,
      'last': true,
    });
    final page = await repository.fetchProspects(ProspectStage.visit);
    expect(adapter.requests.single.queryParameters['stage'], 'VISIT');
    expect(page.items.single.listingTitle, 'Studio');
    expect(page.items.single.stage, ProspectStage.visit);
  });
}
