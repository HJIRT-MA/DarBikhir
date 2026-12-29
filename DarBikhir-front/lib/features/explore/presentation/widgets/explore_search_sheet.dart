import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../listings/models/listing_filter.dart';
import '../../data/place_repository.dart';
import '../../models/explore.dart';
import '../explore_map_controller.dart';
import '../explore_theme.dart';
import '../place_search_controller.dart';
import 'place_suggestions.dart';

enum ExploreSearchOutcome { done, signInNeeded }

/// "Où et pour combien ?": a place with a budget, or a sentence for DarAI, in the same field.
class ExploreSearchSheet extends StatefulWidget {
  const ExploreSearchSheet({
    super.key,
    required this.controller,
    required this.places,
    required this.isSignedIn,
  });

  final ExploreMapController controller;
  final PlaceRepository places;

  /// DarAI and the search of every place are for members.
  final bool isSignedIn;

  @override
  State<ExploreSearchSheet> createState() => _ExploreSearchSheetState();
}

class _ExploreSearchSheetState extends State<ExploreSearchSheet> {
  static const _radiusChoices = ExploreMapController.radiusChoices;
  static const _examples = [
    'studio Maârif 4000 DH',
    'chi appartement f Lissasfa b 3500 dh',
    'furnished flat in Gauthier under 8000 dh',
  ];

  final _textController = TextEditingController();
  late final _places = PlaceSearchController(
    repository: widget.places,
    directory: () => widget.controller.directory,
    near: () => widget.controller.shownCenter,
    isSignedIn: widget.isSignedIn,
  );
  late final _minController =
      TextEditingController(text: _amount(widget.controller.filter.minPrice));
  late final _maxController =
      TextEditingController(text: _amount(widget.controller.filter.maxPrice));
  late int _radiusIndex = _closestRadius(widget.controller.radiusKm);
  String? _error;
  bool _isBusy = false;
  bool _isThinking = false;

  static String _amount(int? value) => value == null ? '' : '$value';

  static int _closestRadius(double radiusKm) {
    var closest = 0;
    for (var i = 1; i < _radiusChoices.length; i++) {
      if ((_radiusChoices[i] - radiusKm).abs() <
          (_radiusChoices[closest] - radiusKm).abs()) {
        closest = i;
      }
    }
    return closest;
  }

  int? get _minPrice => int.tryParse(_minController.text);
  int? get _maxPrice => int.tryParse(_maxController.text);
  String get _text => _textController.text.trim();

  @override
  void dispose() {
    _places.dispose();
    _textController.dispose();
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  bool _isBudgetValid() {
    final min = _minPrice;
    final max = _maxPrice;
    if (min != null && max != null && min > max) {
      setState(
        () => _error = 'Le budget minimum dépasse le budget maximum.',
      );
      return false;
    }
    return true;
  }

  /// A known place is a place; anything else is a sentence for DarAI.
  Future<void> _submit() async {
    if (_isBusy || !_isBudgetValid()) return;
    if (_text.isEmpty) {
      _show(null);
      return;
    }
    setState(() => _isBusy = true);
    final zone = await _places.exactMatch();
    if (!mounted) return;
    setState(() => _isBusy = false);
    zone == null ? await _askDarAi(_text) : _show(zone);
  }

  void _show(ExploreZone? zone) {
    if (_isBusy || !_isBudgetValid()) return;
    final filter = widget.controller.filter;
    widget.controller.search(
      zone: zone,
      radiusKm: _radiusChoices[_radiusIndex],
      filter: ListingFilter(
        propertyType: filter.propertyType,
        rentalType: filter.rentalType,
        minBedrooms: filter.minBedrooms,
        furnished: filter.furnished,
        availableOn: filter.availableOn,
        features: filter.features,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
      ),
    );
    Navigator.of(context).pop(ExploreSearchOutcome.done);
  }

  Future<void> _askDarAi(String sentence) async {
    if (_isBusy || !_isBudgetValid()) return;
    if (!widget.isSignedIn) {
      Navigator.of(context).pop(ExploreSearchOutcome.signInNeeded);
      return;
    }
    _textController.text = sentence;
    setState(() {
      _isBusy = true;
      _isThinking = true;
      _error = null;
    });
    final error = await widget.controller.askDarAi(
      sentence,
      minPrice: _minPrice,
      maxPrice: _maxPrice,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(ExploreSearchOutcome.done);
    } else {
      setState(() {
        _isBusy = false;
        _isThinking = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _buildForm()),
          // Always visible, above the keyboard and the suggestions.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: Text(
                  _isThinking
                      ? 'DarAI réfléchit…'
                      : _isBusy
                          ? 'Recherche du lieu…'
                          : 'Voir les offres',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final error = _error;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Où et pour combien ?',
                style: TextStyle(
                  color: ExploreColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Fermer la recherche',
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _textController,
          autofocus: true,
          enabled: !_isBusy,
          maxLength: 300,
          textInputAction: TextInputAction.search,
          onChanged: (text) {
            setState(() => _error = null);
            _places.change(text);
          },
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            hintText: 'Quartier, école, adresse, ou une phrase',
            helperText: 'Français, darija ou anglais',
            counterText: '',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error,
              style: const TextStyle(color: ExploreColors.alert),
            ),
          ),
        if (_text.isNotEmpty) ..._buildAnswers(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildAmount(_minController, 'Budget min')),
            const SizedBox(width: 10),
            Expanded(child: _buildAmount(_maxController, 'Budget max')),
          ],
        ),
        const SizedBox(height: 8),
        _buildRadius(),
        if (_text.isEmpty) ..._buildIdeas(),
      ],
    );
  }

  Widget _buildAmount(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        enabled: !_isBusy,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(9),
        ],
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: label, suffixText: 'DH'),
      );

  Widget _buildRadius() {
    final radius = formatDistance(_radiusChoices[_radiusIndex] * 1000);
    return Row(
      children: [
        Text(
          'Rayon : $radius',
          style: const TextStyle(color: ExploreColors.text),
        ),
        Expanded(
          child: Slider(
            value: _radiusIndex.toDouble(),
            max: _radiusChoices.length - 1,
            divisions: _radiusChoices.length - 1,
            label: radius,
            semanticFormatterCallback: (value) =>
                formatDistance(_radiusChoices[value.round()] * 1000),
            onChanged: _isBusy
                ? null
                : (value) => setState(() => _radiusIndex = value.round()),
          ),
        ),
      ],
    );
  }

  /// What the typed text may be: a place, or a sentence.
  List<Widget> _buildAnswers() => [
        PlaceSuggestions(controller: _places, onChoose: _show),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          enabled: !_isBusy,
          leading: const Icon(
            Icons.auto_awesome_rounded,
            color: ExploreColors.accent,
          ),
          title: const Text('Demander à DarAI'),
          subtitle: Text('« $_text »', maxLines: 2),
          onTap: () => _askDarAi(_text),
        ),
      ];

  List<Widget> _buildIdeas() => [
        const _SuggestionTitle('Ou décrivez votre logement à DarAI'),
        for (final example in _examples)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            enabled: !_isBusy,
            leading: const Icon(
              Icons.auto_awesome_rounded,
              color: ExploreColors.accent,
            ),
            title: Text(example, style: const TextStyle(fontSize: 15)),
            onTap: () => _askDarAi(example),
          ),
        const _SuggestionTitle('Lieux récents et proposés'),
        for (final zone in {
          ...widget.controller.recentZones,
          ...widget.controller.suggestedZones,
        }.take(6))
          ZoneTile(zone: zone, onTap: () => _show(zone)),
      ];
}

class _SuggestionTitle extends StatelessWidget {
  const _SuggestionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(
          text,
          style: const TextStyle(
            color: ExploreColors.mutedText,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
