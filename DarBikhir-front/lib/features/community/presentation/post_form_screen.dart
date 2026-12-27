import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/community_repository.dart';
import '../models/community.dart';

/// Writes a new post in a community, or edits an existing post.
class PostFormScreen extends StatefulWidget {
  const PostFormScreen.create({
    super.key,
    required String this.slug,
    required this.repository,
  }) : postId = null;

  const PostFormScreen.edit({
    super.key,
    required String this.postId,
    required this.repository,
  }) : slug = null;

  final String? slug;
  final String? postId;
  final CommunityRepository repository;

  @override
  State<PostFormScreen> createState() => _PostFormScreenState();
}

class _PostFormScreenState extends State<PostFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  late bool _isReady = widget.postId == null;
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
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    Post? post;
    String? error;
    try {
      post = await widget.repository.fetchPost(widget.postId!);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette publication.';
    }
    if (!mounted) return;
    setState(() {
      if (post != null) {
        _titleController.text = post.title;
        _bodyController.text = post.body;
        _isReady = true;
      }
      _errorMessage = error;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    Post? saved;
    String? error;
    try {
      saved = widget.postId == null
          ? await widget.repository.createPost(widget.slug!, title, body)
          : await widget.repository.updatePost(widget.postId!, title, body);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    if (saved == null) {
      setState(() {
        _isSaving = false;
        _errorMessage = error;
      });
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.post(saved.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorMessage = _errorMessage;
    final isEditing = widget.postId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Modifier la publication' : 'Nouvelle publication'),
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
                    if (errorMessage != null) ...[
                      ErrorMessage(message: errorMessage),
                      const SizedBox(height: 16),
                    ],
                    if (!_isReady && errorMessage == null)
                      const Center(child: CircularProgressIndicator()),
                    if (_isReady) ...[
                      TextFormField(
                        controller: _titleController,
                        maxLength: 180,
                        decoration: const InputDecoration(
                          labelText: 'Titre',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().length < 5
                            ? '5 caractères au minimum'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bodyController,
                        minLines: 6,
                        maxLines: 14,
                        maxLength: 5000,
                        decoration: const InputDecoration(
                          labelText: 'Votre message',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Champ obligatoire'
                            : null,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Votre publication est visible par tous. N’indiquez ni adresse exacte, ni numéro de téléphone.',
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: isEditing ? 'Enregistrer' : 'Publier',
                        isLoading: _isSaving,
                        onPressed: _save,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
