import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../explore/presentation/place_picker_screen.dart';
import '../../models/dar_ai.dart';
import '../text_side.dart';

/// Changes the details of a prepared action. [onSave] returns the problem of each refused value.
Future<void> editAction(
  BuildContext context, {
  required ConfirmationPart confirmation,
  required PlacePicker pickPlace,
  required Future<Map<String, String>> Function(Map<String, String> values)
      onSave,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _ActionEditor(
        confirmation: confirmation,
        pickPlace: pickPlace,
        onSave: onSave,
      ),
    );

class _ActionEditor extends StatefulWidget {
  const _ActionEditor({
    required this.confirmation,
    required this.pickPlace,
    required this.onSave,
  });

  final ConfirmationPart confirmation;
  final PlacePicker pickPlace;
  final Future<Map<String, String>> Function(Map<String, String> values) onSave;

  @override
  State<_ActionEditor> createState() => _ActionEditorState();
}

class _ActionEditorState extends State<_ActionEditor> {
  late final List<ActionField> _fields = [
    for (final field in widget.confirmation.fields)
      if (field.isEditable) field,
  ];

  /// What the member types; the other kinds of fields are in [_chosen].
  late final Map<String, TextEditingController> _typed = {
    for (final field in _fields)
      if (_isTyped(field)) field.name: TextEditingController(text: field.value),
  };
  late final Map<String, String> _chosen = {
    for (final field in _fields)
      if (!_isTyped(field)) field.name: field.value,
  };

  /// How a date or a place that was just chosen is shown.
  final Map<String, String> _shown = {};
  Map<String, String> _problems = const {};
  bool _isSaving = false;

  static bool _isTyped(ActionField field) => switch (field.kind) {
        ActionFieldKind.text ||
        ActionFieldKind.longText ||
        ActionFieldKind.number ||
        ActionFieldKind.phone =>
          true,
        _ => false,
      };

  @override
  void dispose() {
    for (final controller in _typed.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final problems = await widget.onSave({
      for (final MapEntry(:key, :value) in _typed.entries) key: value.text,
      ..._chosen,
    });
    if (!mounted) return;
    if (problems.isEmpty) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _isSaving = false;
        _problems = problems;
      });
    }
  }

  Future<void> _choosePlace(ActionField field) async {
    // "lat;lng;city;district"
    final parts = _chosen[field.name]!.split(';');
    final current = parts.length < 2
        ? null
        : LatLng(double.parse(parts[0]), double.parse(parts[1]));
    final place = await widget.pickPlace(
      context,
      current: current,
      city: parts.length > 2 ? parts[2] : '',
      district: parts.length > 3 ? parts[3] : '',
    );
    if (place == null || !mounted) return;
    setState(() {
      _chosen[field.name] =
          '${place.position.latitude};${place.position.longitude}';
      final zone = place.zone;
      _shown[field.name] = zone == null
          ? '${place.position.latitude.toStringAsFixed(4)}, '
              '${place.position.longitude.toStringAsFixed(4)}'
          : zone.name;
    });
  }

  Future<void> _chooseDate(ActionField field) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = DateTime.tryParse(_chosen[field.name]!) ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (day == null || !mounted) return;
    var chosen = day;
    if (field.kind == ActionFieldKind.dateTime) {
      final hour = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(current),
      );
      if (hour == null || !mounted) return;
      chosen = DateTime(day.year, day.month, day.day, hour.hour, hour.minute);
    }
    final text = chosen.toIso8601String();
    setState(() {
      _chosen[field.name] = text.substring(
        0,
        field.kind == ActionFieldKind.dateTime ? 16 : 10,
      );
      final words = MaterialLocalizations.of(context);
      _shown[field.name] = [
        words.formatMediumDate(chosen),
        if (field.kind == ActionFieldKind.dateTime)
          words.formatTimeOfDay(
            TimeOfDay.fromDateTime(chosen),
            alwaysUse24HourFormat: true,
          ),
      ].join(' · ');
    });
  }

  @override
  Widget build(BuildContext context) {
    final confirmation = widget.confirmation;
    return Directionality(
      textDirection: sideOf(confirmation.title),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in _fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildField(field),
                ),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: Text(confirmation.label(_isSaving ? 'running' : 'save')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(ActionField field) {
    final decoration = InputDecoration(
      labelText: field.label,
      errorText: _problems[field.name],
      errorMaxLines: 3,
      alignLabelWithHint: true,
      border: const OutlineInputBorder(),
    );
    final isLong = field.kind == ActionFieldKind.longText;
    return switch (field.kind) {
      ActionFieldKind.choice => DropdownButtonFormField<String>(
          initialValue:
              _chosen[field.name]!.isEmpty ? null : _chosen[field.name],
          isExpanded: true,
          decoration: decoration,
          items: [
            for (final option in field.options)
              DropdownMenuItem(value: option.value, child: Text(option.label)),
          ],
          onChanged: (value) => _chosen[field.name] = value ?? '',
        ),
      ActionFieldKind.date ||
      ActionFieldKind.dateTime ||
      ActionFieldKind.place =>
        InkWell(
          onTap: () => field.kind == ActionFieldKind.place
              ? _choosePlace(field)
              : _chooseDate(field),
          child: InputDecorator(
            isEmpty: (_shown[field.name] ?? field.text).isEmpty,
            decoration: decoration.copyWith(
              suffixIcon: Icon(
                field.kind == ActionFieldKind.place
                    ? Icons.map_outlined
                    : Icons.event_outlined,
              ),
            ),
            child: Text(_shown[field.name] ?? field.text),
          ),
        ),
      _ => ValueListenableBuilder(
          valueListenable: _typed[field.name]!,
          builder: (context, value, _) => TextField(
            controller: _typed[field.name],
            textDirection: value.text.isEmpty ? null : sideOf(value.text),
            minLines: isLong ? 3 : 1,
            maxLines: isLong ? 8 : 1,
            maxLength: isLong || field.kind == ActionFieldKind.text
                ? (field.max > 0 ? field.max : null)
                : null,
            keyboardType: switch (field.kind) {
              ActionFieldKind.number =>
                const TextInputType.numberWithOptions(decimal: true),
              ActionFieldKind.phone => TextInputType.phone,
              ActionFieldKind.longText => TextInputType.multiline,
              _ => TextInputType.text,
            },
            decoration: decoration,
          ),
        ),
    };
  }
}
