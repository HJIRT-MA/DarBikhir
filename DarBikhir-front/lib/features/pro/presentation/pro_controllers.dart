import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../data/pro_repository.dart';
import '../models/prospect.dart';
import '../models/semsar_application.dart';

/// Runs a change and returns the message to show when it fails, or null.
/// [onConflict] and [onInvalid] replace the general messages (409, then 400 and 422).
Future<String?> errorOf(
  Future<void> Function() change, {
  String? onConflict,
  String? onInvalid,
}) async {
  try {
    await change();
    return null;
  } on AppException catch (e) {
    return switch (e.type) {
      AppErrorType.conflict => onConflict ?? e.message,
      AppErrorType.unknown => onInvalid ?? e.message,
      _ => e.message,
    };
  } catch (_) {
    return 'Une erreur inattendue est survenue.';
  }
}

class SemsarApplicationController extends ChangeNotifier {
  SemsarApplicationController({required this._repository});

  final ProRepository _repository;
  MyApplication? _data;
  String? _errorMessage;
  bool _isBusy = false;
  bool _isDisposed = false;

  MyApplication? get data => _data;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _isBusy;

  Future<void> load() => _run(() async {});

  Future<void> start() => _run(_repository.startApplication);

  Future<void> addDocument(
    String applicationId,
    DocumentKind kind,
    Uint8List bytes,
    String filename,
  ) =>
      _run(
        () => _repository.addDocument(applicationId, kind, bytes, filename),
        onInvalid: 'Fichier refusé. Envoyez un PDF sans script ni pièce jointe, '
            'ou une image JPEG ou PNG, de 5 Mo au plus.',
      );

  Future<void> submit(String applicationId, ProofType proofType) =>
      _run(() => _repository.submitApplication(applicationId, proofType));

  Future<void> delete(String applicationId) => _run(
        () => _repository.deleteApplication(applicationId),
        onConflict: 'Cette demande a déjà été traitée.',
      );

  void showError(String message) {
    _errorMessage = message;
    _notify();
  }

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  /// The state is read again even after a failure: it may have changed on the server.
  Future<void> _run(
    Future<void> Function() change, {
    String? onConflict,
    String? onInvalid,
  }) async {
    if (_isBusy) return;
    _isBusy = true;
    _errorMessage = null;
    _notify();
    final changeError =
        await errorOf(change, onConflict: onConflict, onInvalid: onInvalid);
    final loadError = await errorOf(
      () async => _data = await _repository.fetchMyApplication(),
    );
    _errorMessage = changeError ?? loadError;
    _isBusy = false;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

class VerificationQueueController
    extends PagedListController<ReviewedApplication> {
  VerificationQueueController({required this._repository});

  final ProRepository _repository;
  ApplicationStatus _status = ApplicationStatus.pending;

  ApplicationStatus get status => _status;

  Future<void> show(ApplicationStatus status) {
    _status = status;
    return refresh();
  }

  @override
  Future<ResultPage<ReviewedApplication>> fetchPage(int page) =>
      _repository.fetchApplications(_status, page: page);

  @override
  String idOf(ReviewedApplication item) => item.application.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les demandes.';
}

/// The prospects of one stage, with the numbers of the dashboard.
class ProspectBoardController extends PagedListController<Prospect> {
  ProspectBoardController({required this._repository});

  final ProRepository _repository;
  ProspectStage _stage = ProspectStage.isNew;
  ProDashboard? _dashboard;

  ProspectStage get stage => _stage;
  ProDashboard? get dashboard => _dashboard;

  Future<void> show(ProspectStage stage) {
    _stage = stage;
    return refresh();
  }

  @override
  Future<ResultPage<Prospect>> fetchPage(int page) async {
    if (page > 0) {
      return _repository.fetchProspects(_stage, page: page);
    }
    late final ProDashboard dashboard;
    late final ResultPage<Prospect> prospects;
    await Future.wait([
      _repository.fetchDashboard().then((value) => dashboard = value),
      _repository.fetchProspects(_stage).then((value) => prospects = value),
    ]);
    _dashboard = dashboard;
    return prospects;
  }

  @override
  String idOf(Prospect item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les prospects.';
}
