import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/paged_list_view.dart';
import '../../../shared/widgets/text_prompt_dialog.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/pro_repository.dart';
import '../models/semsar_application.dart';
import 'pro_controllers.dart';
import 'widgets/open_document.dart';

/// Where administrators decide on the applications of the semsars.
class VerificationsScreen extends StatefulWidget {
  const VerificationsScreen({super.key, required this.repository});

  final ProRepository repository;

  @override
  State<VerificationsScreen> createState() => _VerificationsScreenState();
}

class _VerificationsScreenState extends State<VerificationsScreen> {
  late final _controller =
      VerificationQueueController(repository: widget.repository);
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

  Future<void> _approve(ReviewedApplication item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Approuver cette demande ?',
      message: '${item.applicantName} recevra le badge et l’espace pro.',
      action: 'Approuver',
    );
    if (confirmed) {
      await _decide(
        () => widget.repository.approve(item.application.id),
        done: 'Demande approuvée.',
      );
    }
  }

  Future<void> _refuse(ReviewedApplication item) async {
    final reason = await askForText(
      context,
      title: 'Refuser cette demande ?',
      message: 'Le membre lira ce motif et pourra faire une nouvelle demande.',
      label: 'Motif du refus',
      action: 'Refuser',
    );
    if (reason != null) {
      await _decide(
        () => widget.repository.refuse(item.application.id, reason),
        done: 'Demande refusée.',
      );
    }
  }

  Future<void> _revoke(ReviewedApplication item) async {
    final reason = await askForText(
      context,
      title: 'Retirer la vérification ?',
      message: 'Le badge, la page publique et l’espace pro seront fermés.',
      label: 'Motif du retrait',
      action: 'Retirer',
    );
    if (reason != null) {
      await _decide(
        () => widget.repository.revoke(item.application.id, reason),
        done: 'Vérification retirée.',
      );
    }
  }

  Future<void> _decide(
    Future<void> Function() decision, {
    required String done,
  }) async {
    if (!mounted) return;
    setState(() => _isDeciding = true);
    final error = await errorOf(
      decision,
      onConflict: 'Cette demande a déjà été traitée.',
      onInvalid: 'Impossible de décider sur votre propre demande, ou '
          'd’approuver un compte suspendu.',
    );
    if (!mounted) return;
    setState(() => _isDeciding = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? done)));
    await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Vérifications'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.profile,
            tooltip: 'Mon profil',
          ),
        ),
        body: SafeArea(
          child: PagedListView<ReviewedApplication>(
            controller: _controller,
            moreLabel: 'Afficher plus de demandes',
            header: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => Wrap(
                  spacing: 8,
                  children: [
                    // Drafts are private.
                    for (final status in ApplicationStatus.values.skip(1))
                      ChoiceChip(
                        label: Text(status.listLabel),
                        selected: status == _controller.status,
                        onSelected: (_) => _controller.show(status),
                        selectedColor: DarBikhirColors.lightGreen,
                      ),
                  ],
                ),
              ),
            ),
            emptyState: const EmptyState(
              icon: Icons.verified_outlined,
              title: 'Aucune demande',
              message: 'Les demandes des semsars apparaîtront ici.',
            ),
            itemBuilder: _buildItem,
          ),
        ),
      );

  Widget _buildItem(BuildContext context, ReviewedApplication item) {
    final theme = Theme.of(context);
    final application = item.application;
    final submittedAt = application.submittedAt;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.applicantName,
              style: theme.textTheme.titleMedium?.copyWith(
                color: DarBikhirColors.darkGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (item.applicantEmail case final email?) Text(email),
            if (submittedAt != null)
              Text(
                'Demande du ${formatDate(submittedAt)}',
                style: theme.textTheme.bodySmall,
              ),
            if (item.isApplicantSuspended)
              Text(
                'Compte suspendu',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            const SizedBox(height: 6),
            Text('Justificatif : ${application.proofType?.label ?? 'inconnu'}'),
            if (application.reason case final reason?) Text('Motif : $reason'),
            const SizedBox(height: 4),
            for (final document in application.documents)
              if (document.isAvailable)
                TextButton.icon(
                  onPressed: () => openDocument(
                    context,
                    document,
                    () => widget.repository
                        .readDocumentAsAdmin(application.id, document.id),
                  ),
                  icon: Icon(
                    document.isPdf
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    size: 18,
                  ),
                  label: Text(document.kind.label),
                ),
            if (!application.documents.any((document) => document.isAvailable))
              Text('Documents supprimés', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (application.status == ApplicationStatus.pending) ...[
                  FilledButton(
                    onPressed: _isDeciding ? null : () => _approve(item),
                    child: const Text('Approuver'),
                  ),
                  TextButton(
                    onPressed: _isDeciding ? null : () => _refuse(item),
                    child: const Text('Refuser'),
                  ),
                ],
                if (application.status == ApplicationStatus.approved)
                  TextButton(
                    onPressed: _isDeciding ? null : () => _revoke(item),
                    child: const Text('Retirer la vérification'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
