import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/document_files.dart';
import '../data/pro_repository.dart';
import '../models/semsar_application.dart';
import 'pro_controllers.dart';
import 'widgets/open_document.dart';

class SemsarApplicationScreen extends StatefulWidget {
  const SemsarApplicationScreen({
    super.key,
    required this.repository,
    required this.authController,
    this.pickFile = pickDocument,
  });

  static const maxFileSize = 5 * 1024 * 1024;

  final ProRepository repository;
  final AuthController authController;
  final DocumentPicker pickFile;

  @override
  State<SemsarApplicationScreen> createState() =>
      _SemsarApplicationScreenState();
}

class _SemsarApplicationScreenState extends State<SemsarApplicationScreen> {
  late final _controller =
      SemsarApplicationController(repository: widget.repository);
  ProofType? _proofType;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _controller.load();
    if (!mounted) return;
    // The decision changed the roles since the profile was read.
    final isSemsar = widget.authController.state.profile?.isSemsar ?? false;
    final status = _controller.data?.application?.status;
    if ((status == ApplicationStatus.approved && !isSemsar) ||
        (status == ApplicationStatus.revoked && isSemsar)) {
      await widget.authController.refreshProfile();
    }
  }

  Future<void> _addDocument(String applicationId, DocumentKind kind) async {
    final PickedDocument? file;
    try {
      file = await widget.pickFile();
    } catch (_) {
      _controller.showError('Impossible d’ouvrir vos fichiers.');
      return;
    }
    if (file == null || !mounted) return;
    if (file.bytes.length > SemsarApplicationScreen.maxFileSize) {
      _controller.showError('Le fichier dépasse la taille maximale de 5 Mo.');
      return;
    }
    await _controller.addDocument(applicationId, kind, file.bytes, file.name);
  }

  Future<void> _delete(String applicationId) async {
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer la demande ?',
      message: 'Vos documents seront supprimés du serveur tout de suite.',
      action: 'Supprimer',
    );
    if (confirmed && mounted) {
      await _controller.delete(applicationId);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Semsar vérifié'),
          leading: backOrHomeButton(
            context,
            route: AppRoutes.profile,
            tooltip: 'Mon profil',
          ),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => RefreshIndicator(
              onRefresh: _load,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: _buildContent(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  List<Widget> _buildContent(BuildContext context) {
    final data = _controller.data;
    final errorMessage = _controller.errorMessage;
    final application = data?.application;
    return [
      if (errorMessage != null) ...[
        ErrorMessage(message: errorMessage, onDismiss: _controller.clearError),
        const SizedBox(height: 12),
      ],
      if (data == null) ...[
        if (_controller.isBusy)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Réessayer'),
          ),
      ] else ...[
        if (application != null) ..._buildStatus(context, application),
        if (data.canApply) ..._buildStart(context, data),
      ],
    ];
  }

  List<Widget> _buildStart(BuildContext context, MyApplication data) => [
        _InfoCard(
          icon: Icons.verified_outlined,
          title: 'Obtenir le badge',
          text: 'Un administrateur contrôle votre carte d’identité et un '
              'justificatif professionnel. Vous recevez ensuite un badge, une '
              'page publique et un espace pour suivre vos prospects.',
        ),
        const SizedBox(height: 12),
        _InfoCard(
          icon: Icons.lock_outline_rounded,
          title: 'Vos documents restent privés',
          text: 'Seuls vous et les administrateurs peuvent les lire. Ils sont '
              'supprimés ${data.retentionDays} jours après la décision. Projet '
              'académique : n’envoyez que de faux documents.',
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: data.application == null
              ? 'Commencer ma demande'
              : 'Faire une nouvelle demande',
          isLoading: _controller.isBusy,
          onPressed: _controller.start,
        ),
      ];

  List<Widget> _buildStatus(
    BuildContext context,
    SemsarApplication application,
  ) =>
      switch (application.status) {
        ApplicationStatus.draft => _buildDraft(context, application),
        ApplicationStatus.pending => [
            const _InfoCard(
              icon: Icons.hourglass_top_rounded,
              title: 'Demande en cours d’examen',
              text: 'Vous recevrez une notification après la décision.',
            ),
            const SizedBox(height: 12),
            for (final kind in DocumentKind.values)
              _buildDocument(context, application, kind, canChange: false),
            const SizedBox(height: 12),
            _deleteButton(application),
          ],
        ApplicationStatus.approved => [
            _InfoCard(
              icon: Icons.verified_rounded,
              title: 'Vous êtes un semsar vérifié',
              text: 'Contrôle effectué le '
                  '${formatDate(application.decidedAt!)}. Vos documents sont '
                  'supprimés le ${formatDate(application.documentsDeletedAt!)}.',
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Ouvrir mon espace pro',
              icon: Icons.work_outline_rounded,
              onPressed: () => context.push(AppRoutes.pro),
            ),
          ],
        ApplicationStatus.refused || ApplicationStatus.revoked => [
            _InfoCard(
              icon: Icons.info_outline_rounded,
              title: application.status == ApplicationStatus.refused
                  ? 'Demande refusée'
                  : 'Vérification retirée',
              text: 'Motif : ${application.reason}',
            ),
            const SizedBox(height: 12),
          ],
      };

  List<Widget> _buildDraft(
    BuildContext context,
    SemsarApplication application,
  ) {
    final proofType = _proofType;
    return [
      const Text(
        canUsePdf
            ? 'Ajoutez trois documents : PDF, JPEG ou PNG, 5 Mo au plus. '
                'N’envoyez que de faux documents.'
            : 'Ajoutez trois photos de 5 Mo au plus. Pour un PDF, utilisez la '
                'version Web. N’envoyez que de faux documents.',
      ),
      const SizedBox(height: 12),
      for (final kind in DocumentKind.values)
        _buildDocument(context, application, kind, canChange: true),
      const SizedBox(height: 12),
      DropdownButtonFormField<ProofType>(
        initialValue: proofType,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Type de justificatif professionnel',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final type in ProofType.values)
            DropdownMenuItem(value: type, child: Text(type.label)),
        ],
        onChanged: (type) => setState(() => _proofType = type),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: 'Envoyer la demande',
        icon: Icons.send_outlined,
        isLoading: _controller.isBusy,
        onPressed: application.isComplete && proofType != null
            ? () => _controller.submit(application.id, proofType)
            : null,
      ),
      const SizedBox(height: 8),
      _deleteButton(application),
    ];
  }

  Widget _deleteButton(SemsarApplication application) => TextButton(
        onPressed:
            _controller.isBusy ? null : () => _delete(application.id),
        child: const Text('Supprimer la demande et les documents'),
      );

  Widget _buildDocument(
    BuildContext context,
    SemsarApplication application,
    DocumentKind kind, {
    required bool canChange,
  }) {
    final document = application.documentOf(kind);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  document == null
                      ? Icons.upload_file_outlined
                      : Icons.check_circle_outline_rounded,
                  color: DarBikhirColors.primaryGreen,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(kind.label)),
              ],
            ),
            Wrap(
              children: [
                if (canChange)
                  TextButton(
                    key: ValueKey(kind),
                    onPressed: _controller.isBusy
                        ? null
                        : () => _addDocument(application.id, kind),
                    child: Text(document == null ? 'Ajouter' : 'Remplacer'),
                  ),
                if (document != null)
                  TextButton(
                    onPressed: () => openDocument(
                      context,
                      document,
                      () => widget.repository
                          .readOwnDocument(application.id, document.id),
                    ),
                    child: const Text('Voir'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: DarBikhirColors.primaryGreen),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: DarBikhirColors.darkGreen,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(text),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
