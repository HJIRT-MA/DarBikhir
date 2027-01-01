import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../explore/models/explore.dart';
import '../../explore/presentation/place_picker_screen.dart';
import '../data/listing_repository.dart';
import '../data/photo_picker.dart';
import '../models/listing.dart';
import 'listing_list_controller.dart';
import 'widgets/feature_selector.dart';
import 'widgets/listing_photo.dart';
import 'widgets/place_field.dart';

/// Creates a listing, or edits the one identified by [listingId].
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({
    super.key,
    this.listingId,
    required this.repository,
    required this.exploreController,
    required this.pickPlace,
    this.pickPhotos = pickPhotosFromGallery,
  });

  static const int maxPhotos = 8;

  final String? listingId;
  final ListingRepository repository;
  final ExploreController exploreController;
  final PlacePicker pickPlace;
  final PhotoPicker pickPhotos;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _district = TextEditingController();
  final _address = TextEditingController();
  final _price = TextEditingController();
  final _bedrooms = TextEditingController(text: '1');
  final _bathrooms = TextEditingController(text: '1');
  final _area = TextEditingController();
  PropertyType _propertyType = PropertyType.apartment;
  RentalType _rentalType = RentalType.longTerm;
  bool _furnished = false;
  DateTime? _availableFrom;
  Set<ListingFeature> _features = const {};
  LatLng? _place;
  String _placeLabel = placeLabel(null);

  /// Null until the first save.
  Listing? _listing;
  late bool _isLoading = widget.listingId != null;
  bool _isBusy = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.listingId != null) {
      _load(widget.listingId!);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final controller in [
      _title,
      _description,
      _city,
      _district,
      _address,
      _price,
      _bedrooms,
      _bathrooms,
      _area,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load(String id) async {
    Listing? listing;
    String? error;
    try {
      listing = await widget.repository.fetch(id);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette annonce.';
    }
    if (!mounted) return;
    if (listing != null) {
      _fillForm(listing);
    }
    setState(() {
      _listing = listing;
      _errorMessage = error;
      _isLoading = false;
    });
  }

  void _fillForm(Listing listing) {
    _title.text = listing.title;
    _description.text = listing.description;
    _city.text = listing.city;
    _district.text = listing.district;
    _address.text = listing.address ?? '';
    _place = listing.position;
    _price.text = listing.price == listing.price.roundToDouble()
        ? listing.price.toStringAsFixed(0)
        : listing.price.toStringAsFixed(2).replaceAll('.', ',');
    _bedrooms.text = '${listing.bedrooms}';
    _bathrooms.text = '${listing.bathrooms}';
    _area.text = '${listing.area}';
    _propertyType = listing.propertyType;
    _rentalType = listing.rentalType;
    _furnished = listing.furnished;
    _availableFrom = listing.availableFrom;
    _features = listing.features;
  }

  ListingDraft _readForm() => ListingDraft(
        title: _title.text,
        description: _description.text,
        city: _city.text,
        district: _district.text,
        address: _address.text,
        position: _place!,
        price: _parsePrice(_price.text)!,
        propertyType: _propertyType,
        rentalType: _rentalType,
        bedrooms: int.parse(_bedrooms.text),
        bathrooms: int.parse(_bathrooms.text),
        area: int.parse(_area.text),
        furnished: _furnished,
        availableFrom: _availableFrom,
        features: _features,
      );

  /// Runs [action] with the form disabled. Returns false and shows the error when it fails.
  Future<bool> _run(Future<void> Function() action) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    String? error;
    try {
      await action();
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return false;
    setState(() {
      _isBusy = false;
      _errorMessage = error;
    });
    if (error != null) {
      _scrollToTop();
    }
    return error == null;
  }

  Future<void> _saveForm() async {
    final current = _listing;
    final draft = _readForm();
    _listing = current == null
        ? await widget.repository.create(draft)
        : await widget.repository.update(current.id, draft);
    widget.exploreController.markStale();
  }

  bool _validate() {
    if (_formKey.currentState!.validate()) return true;
    setState(() => _errorMessage = 'Corrigez les champs signalés en rouge.');
    _scrollToTop();
    return false;
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _save() async {
    if (!_validate()) return;
    if (await _run(_saveForm) && mounted) {
      _showMessage(
        _listing!.isPublished ? 'Annonce mise à jour.' : 'Brouillon enregistré.',
      );
    }
  }

  Future<void> _publish() async {
    if (!_validate()) return;
    final published = await _run(() async {
      await _saveForm();
      _listing = await widget.repository.publish(_listing!.id);
    });
    if (published && mounted) {
      _showMessage('Votre annonce est en ligne.');
      if (context.canPop()) {
        context.pop();
      }
    }
  }

  Future<void> _addPhotos() async {
    // The photos are attached to a saved listing.
    if (_listing == null) {
      if (!_validate() || !await _run(_saveForm) || !mounted) return;
    }
    await _run(() async {
      final photos = await widget.pickPhotos();
      final free = ListingFormScreen.maxPhotos - _listing!.images.length;
      for (final photo in photos.take(free)) {
        final updated = await widget.repository
            .addPhoto(_listing!.id, photo.bytes, photo.name);
        if (!mounted) return;
        setState(() => _listing = updated);
      }
      if (photos.length > free) {
        throw AppException.unknown(
          'Une annonce contient au maximum ${ListingFormScreen.maxPhotos} photos : certaines n’ont pas été ajoutées.',
        );
      }
    });
    widget.exploreController.markStale();
  }

  Future<void> _removePhoto(ListingImage image) async {
    await _run(() async {
      _listing = await widget.repository.removePhoto(_listing!.id, image.id);
    });
    widget.exploreController.markStale();
  }

  Future<LatLng?> _pickPlace() async {
    final chosen = await widget.pickPlace(
      context,
      current: _place,
      city: _city.text,
      district: _district.text,
    );
    if (chosen == null || !mounted) return null;
    final zone = chosen.zone;
    setState(() {
      _place = chosen.position;
      _placeLabel = placeLabel(zone);
      // Only a help: what the owner typed is never replaced.
      if (zone != null && _city.text.trim().isEmpty) {
        _city.text = zone.city;
        if (zone.kind == ZoneKind.district && _district.text.trim().isEmpty) {
          _district.text = zone.name;
        }
      }
    });
    return chosen.position;
  }

  Future<void> _pickAvailability() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _availableFrom;
    final date = await showDatePicker(
      context: context,
      initialDate: current == null || current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (date != null && mounted) {
      setState(() => _availableFrom = date);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final loadFailed = widget.listingId != null && _listing == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _listing == null ? 'Nouvelle annonce' : 'Modifier l’annonce',
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : loadFailed
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: ErrorMessage(message: _errorMessage ?? ''),
                  )
                : AbsorbPointer(absorbing: _isBusy, child: _buildForm(context)),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final availableFrom = _availableFrom;
    final isPublished = _listing?.isPublished ?? false;
    final hasPhotos = _listing?.images.isNotEmpty ?? false;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null) ...[
                  ErrorMessage(
                    message: _errorMessage!,
                    onDismiss: () => setState(() => _errorMessage = null),
                  ),
                  const SizedBox(height: 16),
                ],
                _textField(
                  _title,
                  'Titre',
                  maxLength: 180,
                  validator: (value) => _lengthError(value, min: 5),
                ),
                _textField(
                  _description,
                  'Description',
                  maxLength: 5000,
                  maxLines: 6,
                  validator: (value) => _lengthError(value, min: 10),
                ),
                _textField(
                  _city,
                  'Ville',
                  maxLength: 100,
                  validator: (value) => _lengthError(value, min: 1),
                ),
                _textField(
                  _district,
                  'Quartier',
                  maxLength: 120,
                  validator: (value) => _lengthError(value, min: 1),
                ),
                PlaceField(
                  place: _place,
                  label: _placeLabel,
                  onPick: _pickPlace,
                ),
                _textField(
                  _address,
                  'Adresse exacte (facultatif)',
                  maxLength: 255,
                  helperText: 'Visible par vous uniquement',
                ),
                _dropdown<PropertyType>(
                  label: 'Type de bien',
                  value: _propertyType,
                  values: PropertyType.values,
                  labelOf: (type) => type.label,
                  onChanged: (type) => _propertyType = type,
                ),
                _dropdown<RentalType>(
                  label: 'Type de location',
                  value: _rentalType,
                  values: RentalType.values,
                  labelOf: (type) => type.label,
                  onChanged: (type) => _rentalType = type,
                ),
                _textField(
                  _price,
                  'Loyer en DH par ${_rentalType.priceUnit}',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) {
                    final price = _parsePrice(value ?? '');
                    return price == null || price < 1 || price >= 1e10
                        ? 'Montant invalide'
                        : null;
                  },
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _integerField(_area, 'Surface m²', 1, 100000),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _integerField(_bedrooms, 'Chambres', 0, 50)),
                    const SizedBox(width: 10),
                    Expanded(child: _integerField(_bathrooms, 'S. de bain', 0, 50)),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Meublé'),
                  value: _furnished,
                  onChanged: (value) => setState(() => _furnished = value),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_available_outlined),
                  title: Text(
                    availableFrom == null
                        ? 'Disponible immédiatement'
                        : 'Disponible à partir du ${formatDate(availableFrom)}',
                  ),
                  subtitle: const Text('Toucher pour choisir une date'),
                  trailing: availableFrom == null
                      ? null
                      : IconButton(
                          onPressed: () => setState(() => _availableFrom = null),
                          tooltip: 'Retirer la date',
                          icon: const Icon(Icons.close_rounded),
                        ),
                  onTap: _pickAvailability,
                ),
                const SizedBox(height: 12),
                Text('Équipements et préférences',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                FeatureSelector(
                  selected: _features,
                  onChanged: (features) => setState(() => _features = features),
                ),
                const SizedBox(height: 20),
                Text('Photos', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'La première photo sert de couverture. 8 photos maximum, JPEG ou PNG.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                _buildPhotos(),
                const SizedBox(height: 24),
                if (!isPublished) ...[
                  PrimaryButton(
                    label: 'Publier l’annonce',
                    icon: Icons.publish_rounded,
                    isLoading: _isBusy,
                    onPressed: hasPhotos ? _publish : null,
                  ),
                  if (!hasPhotos)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Ajoutez au moins une photo pour publier.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  onPressed: _isBusy ? null : _save,
                  child: Text(
                    isPublished
                        ? 'Enregistrer les modifications'
                        : 'Enregistrer le brouillon',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotos() {
    final listing = _listing;
    final images = listing?.images ?? const <ListingImage>[];
    // The server refuses to leave a published listing without any photo.
    final canRemove = listing != null && !(listing.isPublished && images.length == 1);

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final image in images)
          SizedBox.square(
            dimension: 104,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListingPhoto(
                    repository: widget.repository,
                    listing: listing!,
                    image: image,
                  ),
                  if (canRemove)
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton.filled(
                        onPressed: () => _removePhoto(image),
                        tooltip: 'Supprimer la photo',
                        iconSize: 16,
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (images.length < ListingFormScreen.maxPhotos)
          SizedBox.square(
            dimension: 104,
            child: Material(
              color: DarBikhirColors.lightGreen,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: _isBusy ? null : _addPhotos,
                borderRadius: BorderRadius.circular(12),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_a_photo_outlined,
                      color: DarBikhirColors.primaryGreen,
                    ),
                    SizedBox(height: 6),
                    Text('Ajouter'),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    int? maxLength,
    int maxLines = 1,
    String? helperText,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    FormFieldValidator<String>? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          border: const OutlineInputBorder(),
          alignLabelWithHint: maxLines > 1,
          counterText: '',
        ),
      ),
    );
  }

  Widget _integerField(
    TextEditingController controller,
    String label,
    int min,
    int max,
  ) {
    return _textField(
      controller,
      label,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: (value) {
        final number = int.tryParse(value ?? '');
        return number == null || number < min || number > max
            ? 'Invalide'
            : null;
      },
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T value,
    required List<T> values,
    required String Function(T value) labelOf,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final item in values)
            DropdownMenuItem(value: item, child: Text(labelOf(item))),
        ],
        onChanged: (selected) {
          if (selected != null) {
            setState(() => onChanged(selected));
          }
        },
      ),
    );
  }

  static String? _lengthError(String? value, {required int min}) {
    final length = value?.trim().length ?? 0;
    if (length >= min) return null;
    return min == 1 ? 'Champ obligatoire' : '$min caractères minimum';
  }

  /// Accepts `4 500`, `4500,50` and `4500.50`.
  static double? _parsePrice(String value) {
    final normalized = value.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
    return RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)
        ? double.parse(normalized)
        : null;
  }
}
