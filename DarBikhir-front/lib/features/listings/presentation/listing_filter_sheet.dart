import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/widgets/primary_button.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import 'widgets/feature_selector.dart';

/// Returns the chosen [ListingFilter] when it is closed with "Afficher les annonces".
class ListingFilterSheet extends StatefulWidget {
  const ListingFilterSheet({super.key, required this.initial});

  final ListingFilter initial;

  @override
  State<ListingFilterSheet> createState() => _ListingFilterSheetState();
}

class _ListingFilterSheetState extends State<ListingFilterSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _city = TextEditingController(text: widget.initial.city);
  late final _minPrice = TextEditingController(
    text: widget.initial.minPrice?.toString() ?? '',
  );
  late final _maxPrice = TextEditingController(
    text: widget.initial.maxPrice?.toString() ?? '',
  );
  late RentalType? _rentalType = widget.initial.rentalType;
  late int? _minBedrooms = widget.initial.minBedrooms;
  late bool? _furnished = widget.initial.furnished;
  late DateTime? _availableOn = widget.initial.availableOn;
  late Set<ListingFeature> _features = widget.initial.features;
  late ListingSort _sort = widget.initial.sort;

  @override
  void dispose() {
    _city.dispose();
    _minPrice.dispose();
    _maxPrice.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _availableOn ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (date != null && mounted) {
      setState(() => _availableOn = date);
    }
  }

  void _apply() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      ListingFilter(
        query: widget.initial.query,
        propertyType: widget.initial.propertyType,
        city: _city.text,
        minPrice: int.tryParse(_minPrice.text),
        maxPrice: int.tryParse(_maxPrice.text),
        rentalType: _rentalType,
        minBedrooms: _minBedrooms,
        furnished: _furnished,
        availableOn: _availableOn,
        features: _features,
        sort: _sort,
      ),
    );
  }

  void _reset() {
    Navigator.of(context).pop(
      ListingFilter(
        query: widget.initial.query,
        propertyType: widget.initial.propertyType,
      ),
    );
  }

  String? _validateMaxPrice(String? value) {
    final min = int.tryParse(_minPrice.text);
    final max = int.tryParse(value ?? '');
    if (min != null && max != null && min > max) {
      return 'Inférieur au minimum';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final availableOn = _availableOn;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Filtres', style: theme.textTheme.titleLarge),
                  ),
                  TextButton(
                    onPressed: _reset,
                    child: const Text('Réinitialiser'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _city,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Ville',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _PriceField(
                      controller: _minPrice,
                      label: 'Budget min (DH)',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PriceField(
                      controller: _maxPrice,
                      label: 'Budget max (DH)',
                      validator: _validateMaxPrice,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Type de location', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in RentalType.values)
                    ChoiceChip(
                      label: Text(type.label),
                      selected: _rentalType == type,
                      onSelected: (selected) =>
                          setState(() => _rentalType = selected ? type : null),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Chambres', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final count in const [1, 2, 3, 4])
                    ChoiceChip(
                      label: Text('$count+'),
                      selected: _minBedrooms == count,
                      onSelected: (selected) => setState(
                        () => _minBedrooms = selected ? count : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Ameublement', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in const <(bool?, String)>[
                    (null, 'Peu importe'),
                    (true, 'Meublé'),
                    (false, 'Non meublé'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: _furnished == option.$1,
                      onSelected: (_) => setState(() => _furnished = option.$1),
                    ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_available_outlined),
                title: Text(
                  availableOn == null
                      ? 'Disponible à une date précise'
                      : 'Disponible le ${formatDate(availableOn)}',
                ),
                trailing: availableOn == null
                    ? null
                    : IconButton(
                        onPressed: () => setState(() => _availableOn = null),
                        tooltip: 'Retirer la date',
                        icon: const Icon(Icons.close_rounded),
                      ),
                onTap: _pickDate,
              ),
              const SizedBox(height: 8),
              Text('Équipements et préférences',
                  style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              FeatureSelector(
                selected: _features,
                onChanged: (features) => setState(() => _features = features),
              ),
              const SizedBox(height: 18),
              Text('Trier par', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sort in ListingSort.values)
                    ChoiceChip(
                      label: Text(sort.label),
                      selected: _sort == sort,
                      onSelected: (_) => setState(() => _sort = sort),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              PrimaryButton(label: 'Afficher les annonces', onPressed: _apply),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceField extends StatelessWidget {
  const _PriceField({
    required this.controller,
    required this.label,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(9),
      ],
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
