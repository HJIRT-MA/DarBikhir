import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../../shared/widgets/text_prompt_dialog.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/moderation_repository.dart';
import '../models/report.dart';

class ReportQueueController extends PagedListController<Report> {
  ReportQueueController({required this._repository});

  final ModerationRepository _repository;

  @override
  Future<ResultPage<Report>> fetchPage(int page) =>
      _repository.fetchOpenReports(page: page);

  @override
  String idOf(Report item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les signalements.';
}

class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key, required this.repository});

  final ModerationRepository repository;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  late final _controller = ReportQueueController(repository: widget.repository);
  bool _isDeciding = false;

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _decide(Report report, {required bool hide}) async {
    final note = await askForText(
      context,
      title: hide ? 'Masquer ce contenu ?' : 'Classer sans suite ?',
      message: hide
          ? 'Il disparaîtra pour tout le monde, sans retour possible. Son auteur verra votre motif.'
          : 'Le contenu restera en ligne.',
      label: 'Motif de la décision',
      action: hide ? 'Masquer' : 'Classer',
    );
    if (note == null || !mounted) return;

    setState(() => _isDeciding = true);
    String message;
    try {
      await widget.repository.decide(report.id, hide: hide, note: note);
      message = hide ? 'Contenu masqué.' : 'Signalement classé sans suite.';
    } on AppException catch (e) {
      message = e.type == AppErrorType.conflict
          ? 'Ce signalement a déjà été traité.'
          : e.message;
    } catch (_) {
      message = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    setState(() => _isDeciding = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    // The decision also settles the other reports about the same content.
    await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Modération'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.profile,
            tooltip: 'Mon profil',
          ),
        ),
        body: SafeArea(
          child: PagedListView<Report>(
            controller: _controller,
            moreLabel: 'Afficher plus de signalements',
            emptyState: const EmptyState(
              icon: Icons.verified_user_outlined,
              title: 'Aucun signalement en attente',
              message: 'Les nouveaux signalements apparaîtront ici.',
            ),
            itemBuilder: (context, report) => _buildReport(context, report),
          ),
        ),
      );

  Widget _buildReport(BuildContext context, Report report) {
    final theme = Theme.of(context);
    final details = report.details;
    final contentRoute = switch (report.targetType) {
      ReportTargetType.post => AppRoutes.post(report.targetId),
      ReportTargetType.listing => AppRoutes.listing(report.targetId),
      ReportTargetType.comment => null,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${report.targetType.label} · ${report.reason.label}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: DarBikhirColors.darkGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Signalé par ${report.reporterName} le ${formatDate(report.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),
            if (details != null) ...[
              const SizedBox(height: 6),
              Text('« $details »'),
            ],
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DarBikhirColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.targetTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Par ${report.targetAuthorName}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(report.targetText),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed:
                      _isDeciding ? null : () => _decide(report, hide: true),
                  icon: const Icon(Icons.visibility_off_outlined, size: 18),
                  label: const Text('Masquer'),
                ),
                TextButton(
                  onPressed:
                      _isDeciding ? null : () => _decide(report, hide: false),
                  child: const Text('Classer sans suite'),
                ),
                if (contentRoute != null)
                  TextButton(
                    onPressed: () => context.push(contentRoute),
                    child: const Text('Voir le contenu'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
