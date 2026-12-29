import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../listings/data/listing_repository.dart';
import '../../listings/data/photo_picker.dart';
import '../data/community_repository.dart';
import '../models/community.dart';
import '../models/post.dart';
import 'community_actions.dart';
import 'widgets/listing_chooser.dart';
import 'widgets/post_parts.dart';

/// Writes a new post, or edits an existing post.
class PostFormScreen extends StatefulWidget {
  /// Without a [slug], the member chooses the community.
  const PostFormScreen.create({
    super.key,
    this.slug,
    this.listingId,
    required this.repository,
    required this.listingRepository,
    this.pickPhotos = pickPhotosFromGallery,
  }) : postId = null;

  const PostFormScreen.edit({
    super.key,
    required String this.postId,
    required this.repository,
    required this.listingRepository,
    this.pickPhotos = pickPhotosFromGallery,
  })  : slug = null,
        listingId = null;

  static const int maxPhotos = 6;

  final String? slug;
  final String? postId;

  /// The listing that the member wants to talk about.
  final String? listingId;
  final CommunityRepository repository;
  final ListingRepository listingRepository;
  final PhotoPicker pickPhotos;

  @override
  State<PostFormScreen> createState() => _PostFormScreenState();
}

class _PostFormScreenState extends State<PostFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _linkController = TextEditingController();
  late String? _slug = widget.slug;
  late String? _postId = widget.postId;
  List<Community> _communities = const [];
  PostTag? _tag;
  AttachedListing? _listing;

  /// Already on the server.
  List<PostImage> _photos = const [];
  final List<PostImage> _removedPhotos = [];

  /// Sent once the post is saved.
  final List<PickedPhoto> _newPhotos = [];
  bool _isReady = false;
  bool _isSaving = false;
  String? _errorMessage;

  int get _photoCount => _photos.length + _newPhotos.length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final postId = widget.postId;
    final listingId = widget.listingId;
    String? error;
    try {
      if (postId != null) {
        _fill(await widget.repository.fetchPost(postId));
      } else if (widget.slug == null) {
        final communities = await widget.repository.fetchCommunities();
        // Those of the member come first.
        _communities = [
          ...communities.where((c) => c.isJoined && !c.isBanned),
          ...communities.where((c) => !c.isJoined && !c.isBanned),
        ];
      }
      if (listingId != null) {
        _listing = AttachedListing.of(
          await widget.listingRepository.fetch(listingId),
        );
      }
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette publication.';
    }
    if (!mounted) return;
    setState(() {
      _isReady = error == null;
      _errorMessage = error;
    });
  }

  void _fill(Post post) {
    _titleController.text = post.title;
    _bodyController.text = post.body;
    _linkController.text = post.linkUrl ?? '';
    _tag = post.tag;
    _listing = post.listing;
    _photos = post.images;
  }

  Future<void> _addPhotos() async {
    final photos = <PickedPhoto>[];
    await runAction(context, () async => photos.addAll(await widget.pickPhotos()));
    if (!mounted) return;
    final free = PostFormScreen.maxPhotos - _photoCount;
    setState(() => _newPhotos.addAll(photos.take(free)));
    if (photos.length > free) {
      showMessage(
        context,
        'Une publication contient au maximum ${PostFormScreen.maxPhotos} photos.',
      );
    }
  }

  Future<void> _chooseListing() async {
    final listing =
        await chooseListing(context, repository: widget.listingRepository);
    if (listing != null && mounted) {
      setState(() => _listing = AttachedListing.of(listing));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final wasNew = _postId == null;
    String? error;
    try {
      await _send();
    } on AppException catch (e) {
      error = communityErrorMessage(e);
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _isSaving = false;
        // The text is online: only the photos are left to send.
        _errorMessage = wasNew && _postId != null
            ? 'Votre publication est en ligne, mais une photo n’a pas été '
                'ajoutée. $error'
            : error;
      });
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.post(_postId!));
    }
  }

  Future<void> _send() async {
    final draft = PostDraft(
      title: _titleController.text,
      body: _bodyController.text,
      tag: _tag,
      linkUrl: _completeLink(_linkController.text),
      listingId: _listing?.id,
    );
    final id = _postId;
    final saved = id == null
        ? await widget.repository.createPost(_slug!, draft)
        : await widget.repository.updatePost(id, draft);
    _postId = saved.id;
    // Each photo leaves its list once it is done, so another try never sends it twice.
    while (_removedPhotos.isNotEmpty) {
      await widget.repository.removePhoto(saved.id, _removedPhotos.first.id);
      _removedPhotos.removeAt(0);
    }
    while (_newPhotos.isNotEmpty) {
      final photo = _newPhotos.first;
      final updated =
          await widget.repository.addPhoto(saved.id, photo.bytes, photo.name);
      _newPhotos.removeAt(0);
      _photos = updated.images;
    }
  }

  /// People often type an address without its beginning.
  static String _completeLink(String text) {
    final link = text.trim();
    return link.isEmpty || link.contains('://') ? link : 'https://$link';
  }

  static String? _checkLink(String? value) {
    final link = _completeLink(value ?? '');
    if (link.isEmpty) return null;
    final uri = Uri.tryParse(link);
    final isValid = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.contains('.');
    return isValid ? null : 'Adresse de site invalide';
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
                    if (!_isReady && errorMessage == null)
                      const Center(child: CircularProgressIndicator()),
                    if (_isReady) ..._buildFields(),
                    // Next to the button, where the member is looking.
                    if (errorMessage != null) ...[
                      ErrorMessage(message: errorMessage),
                      const SizedBox(height: 16),
                    ],
                    if (_isReady)
                      PrimaryButton(
                        label: isEditing ? 'Enregistrer' : 'Publier',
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

  List<Widget> _buildFields() {
    final theme = Theme.of(context);
    final listing = _listing;
    return [
      if (widget.slug == null && widget.postId == null) ...[
        DropdownButtonFormField<String>(
          initialValue: _slug,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Communauté',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final community in _communities)
              DropdownMenuItem(
                value: community.slug,
                child: Text(community.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (slug) => _slug = slug,
          validator: (slug) => slug == null ? 'Choisissez une communauté' : null,
        ),
        const SizedBox(height: 16),
      ],
      Text('Étiquette (facultatif)', style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final tag in PostTag.values)
            ChoiceChip(
              label: Text(tag.label),
              selected: tag == _tag,
              onSelected: (selected) =>
                  setState(() => _tag = selected ? tag : null),
              selectedColor: DarBikhirColors.lightGreen,
            ),
        ],
      ),
      const SizedBox(height: 16),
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
        validator: (value) =>
            (value ?? '').trim().isEmpty ? 'Champ obligatoire' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _linkController,
        maxLength: 500,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: 'Lien (facultatif)',
          counterText: '',
          border: OutlineInputBorder(),
        ),
        validator: _checkLink,
      ),
      const SizedBox(height: 16),
      _buildPhotos(),
      const SizedBox(height: 12),
      if (listing == null)
        OutlinedButton.icon(
          onPressed: _isSaving ? null : _chooseListing,
          icon: const Icon(Icons.home_work_outlined),
          label: const Text('Joindre une annonce'),
        )
      else
        AttachedListingCard(
          listing: listing,
          repository: widget.repository,
          onRemove: () => setState(() => _listing = null),
        ),
      const SizedBox(height: 12),
      const Text(
        'Votre publication est visible par tous. N’indiquez ni adresse exacte, ni numéro de téléphone.',
      ),
      const SizedBox(height: 16),
    ];
  }

  Widget _buildPhotos() => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final photo in _photos)
            _PhotoTile(
              onRemove: () => setState(() {
                _photos = [
                  for (final other in _photos)
                    if (other.id != photo.id) other,
                ];
                _removedPhotos.add(photo);
              }),
              child: CommunityPhoto(
                repository: widget.repository,
                path: photo.url,
                label: 'Photo de la publication',
              ),
            ),
          for (final photo in _newPhotos)
            _PhotoTile(
              onRemove: () => setState(() => _newPhotos.remove(photo)),
              child: Image.memory(
                photo.bytes,
                fit: BoxFit.cover,
                semanticLabel: 'Photo à ajouter',
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
          if (_photoCount < PostFormScreen.maxPhotos)
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _addPhotos,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Ajouter des photos'),
            ),
        ],
      );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.child, required this.onRemove});

  final Widget child;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 96,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: IconButton.filled(
                  onPressed: onRemove,
                  tooltip: 'Supprimer la photo',
                  iconSize: 16,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      );
}
