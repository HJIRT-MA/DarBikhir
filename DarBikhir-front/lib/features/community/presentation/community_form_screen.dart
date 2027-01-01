import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import 'community_actions.dart';

/// Creates a community, or edits the description and the rules of an existing one.
class CommunityFormScreen extends StatefulWidget {
  const CommunityFormScreen({
    super.key,
    this.slug,
    this.draft,
    required this.repository,
  });

  /// Null to create a community.
  final String? slug;

  /// Prepared by DarAI: the form only returns the changes to its card, which creates the community.
  final CommunityDraft? draft;
  final CommunityRepository repository;

  @override
  State<CommunityFormScreen> createState() => _CommunityFormScreenState();
}

class _CommunityFormScreenState extends State<CommunityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController =
      TextEditingController(text: widget.draft?.name);
  late final _descriptionController =
      TextEditingController(text: widget.draft?.description);
  late final _rulesController =
      TextEditingController(text: widget.draft?.rules);
  late CommunityKind _kind = widget.draft?.kind ?? CommunityKind.theme;
  late bool _isReady = widget.slug == null;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!_isReady) {
      _load();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _rulesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    String? error;
    try {
      final community = await widget.repository.fetchCommunity(widget.slug!);
      _descriptionController.text = community.description;
      _rulesController.text = community.rules;
      if (!community.canModerate) {
        error = 'Seuls les modérateurs peuvent modifier cette communauté.';
      }
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette communauté.';
    }
    if (!mounted) return;
    setState(() {
      _isReady = error == null;
      _errorMessage = error;
    });
  }

  /// Shows the communities with a close name. The server refuses the same name anyway.
  Future<bool> _isStillWanted() async {
    final similar = await widget.repository
        .fetchCommunities(query: _nameController.text.trim());
    if (!mounted) return false;
    if (similar.isEmpty) return true;
    setState(() => _isSaving = false);
    final isWanted = await confirmAction(
      context,
      title: 'Des communautés proches existent',
      message: '${similar.take(5).map((c) => c.name).join('\n')}\n\n'
          'Voulez-vous quand même en créer une nouvelle ?',
      action: 'Créer quand même',
    );
    if (isWanted && mounted) {
      setState(() => _isSaving = true);
    }
    return isWanted;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.draft != null) {
      context.pop<CommunityDraft>(
        (
          kind: _kind,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          rules: _rulesController.text.trim(),
        ),
      );
      return;
    }
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    Community? saved;
    String? error;
    try {
      final slug = widget.slug;
      if (slug != null) {
        saved = await widget.repository.updateCommunity(
          slug,
          description: _descriptionController.text,
          rules: _rulesController.text,
        );
      } else if (await _isStillWanted()) {
        saved = await widget.repository.createCommunity(
          kind: _kind,
          name: _nameController.text,
          description: _descriptionController.text,
          rules: _rulesController.text,
        );
      }
    } on AppException catch (e) {
      error = communityErrorMessage(e);
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    if (saved == null) {
      setState(() {
        _isSaving = false;
        _errorMessage = error;
      });
    } else if (widget.slug == null) {
      context.pushReplacement(AppRoutes.communityPosts(saved.slug));
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.communityPosts(saved.slug));
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorMessage = _errorMessage;
    final isEditing = widget.slug != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? 'Modifier la communauté' : 'Nouvelle communauté',
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_isReady && errorMessage == null)
                      const Center(child: CircularProgressIndicator()),
                    if (_isReady) ...[
                      if (!isEditing) ..._buildIdentity(),
                      TextFormField(
                        controller: _descriptionController,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 255,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().length < 10
                            ? '10 caractères au minimum'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _rulesController,
                        minLines: 4,
                        maxLines: 10,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          labelText: 'Règles (une par ligne, facultatif)',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (!isEditing) ...[
                        const Text(
                          'Vous serez modérateur de cette communauté : à vous de '
                          'traiter les signalements de ses membres.',
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                    if (errorMessage != null) ...[
                      ErrorMessage(message: errorMessage),
                      const SizedBox(height: 16),
                    ],
                    if (_isReady)
                      PrimaryButton(
                        label: isEditing || widget.draft != null
                            ? 'Enregistrer'
                            : 'Créer',
                        isLoading: _isSaving,
                        onPressed: _save,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildIdentity() => [
        Wrap(
          spacing: 8,
          children: [
            for (final kind in CommunityKind.values)
              ChoiceChip(
                label: Text(kind.singular),
                selected: kind == _kind,
                onSelected: (_) => setState(() => _kind = kind),
                selectedColor: DarBikhirColors.lightGreen,
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: 'Nom',
            helperText: _kind == CommunityKind.district
                ? 'Ajoutez la ville, par exemple : Agdal, Rabat'
                : 'Il ne pourra plus être changé.',
            border: const OutlineInputBorder(),
          ),
          validator: (value) => (value ?? '').trim().length < 3
              ? '3 caractères au minimum'
              : null,
        ),
        const SizedBox(height: 12),
      ];
}
