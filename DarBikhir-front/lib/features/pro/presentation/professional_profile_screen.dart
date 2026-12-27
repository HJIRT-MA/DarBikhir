import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/pro_repository.dart';
import '../models/semsar_page.dart';
import 'pro_controllers.dart';

/// Where semsars write their public page.
class ProfessionalProfileScreen extends StatefulWidget {
  const ProfessionalProfileScreen({super.key, required this.repository});

  final ProRepository repository;

  @override
  State<ProfessionalProfileScreen> createState() =>
      _ProfessionalProfileScreenState();
}

class _ProfessionalProfileScreenState extends State<ProfessionalProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _agencyController = TextEditingController();
  final _zoneController = TextEditingController();
  final _presentationController = TextEditingController();
  ProfessionalProfile? _profile;
  String? _errorMessage;
  bool _isBusy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _agencyController.dispose();
    _zoneController.dispose();
    _presentationController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ok = await _receive(widget.repository.fetchMyProfile);
    final profile = _profile;
    if (ok && profile != null) {
      _agencyController.text = profile.agencyName ?? '';
      _zoneController.text = profile.activityZone ?? '';
      _presentationController.text = profile.presentation ?? '';
    }
  }

  void _retry() {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    _load();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    final saved = await _receive(
      () => widget.repository.updateMyProfile(
        agencyName: _agencyController.text.trim(),
        activityZone: _zoneController.text.trim(),
        presentation: _presentationController.text.trim(),
      ),
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Page enregistrée.')));
    }
  }

  /// Returns true when the server answered and the screen is still open.
  Future<bool> _receive(Future<ProfessionalProfile> Function() request) async {
    ProfessionalProfile? profile;
    final error = await errorOf(() async => profile = await request());
    if (!mounted) return false;
    setState(() {
      _profile = profile ?? _profile;
      _errorMessage = error;
      _isBusy = false;
    });
    return error == null;
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final errorMessage = _errorMessage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma page pro'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.pro,
          tooltip: 'Espace pro',
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMessage != null) ...[
                    ErrorMessage(message: errorMessage),
                    const SizedBox(height: 12),
                  ],
                  if (profile != null)
                    ..._buildForm(context, profile)
                  else if (_isBusy)
                    const Center(child: CircularProgressIndicator())
                  else
                    OutlinedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Réessayer'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildForm(BuildContext context, ProfessionalProfile profile) =>
      [
        Text(
          profile.isPublished
              ? 'Tout le monde peut lire cette page. N’y écrivez ni téléphone '
                  'ni adresse.'
              : 'Cette page sera publique après la vérification de vos '
                  'documents par DarBikhir.',
        ),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: Column(
            children: [
              _field(
                _agencyController,
                'Nom de l’agence (facultatif)',
                maxLength: 120,
                isRequired: false,
              ),
              _field(_zoneController, 'Zone d’activité', maxLength: 200),
              _field(
                _presentationController,
                'Présentation',
                maxLength: 1000,
                maxLines: 6,
              ),
            ],
          ),
        ),
        PrimaryButton(
          label: 'Enregistrer',
          isLoading: _isBusy,
          onPressed: _save,
        ),
        if (profile.isPublished) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.semsar(profile.userId)),
            icon: const Icon(Icons.public_outlined),
            label: const Text('Voir ma page publique'),
          ),
        ],
      ];

  Widget _field(
    TextEditingController controller,
    String label, {
    required int maxLength,
    int maxLines = 1,
    bool isRequired = true,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          maxLength: maxLength,
          minLines: 1,
          maxLines: maxLines,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          validator: (value) => isRequired && (value ?? '').trim().isEmpty
              ? 'Champ obligatoire'
              : null,
        ),
      );
}
