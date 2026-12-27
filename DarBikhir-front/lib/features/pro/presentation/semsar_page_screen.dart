import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/error_message.dart';
import '../../listings/models/listing.dart' show formatDate;
import '../data/pro_repository.dart';
import '../models/semsar_page.dart';
import 'pro_controllers.dart';

/// Public page of a verified semsar.
class SemsarPageScreen extends StatefulWidget {
  const SemsarPageScreen({
    super.key,
    required this.userId,
    required this.repository,
  });

  final String userId;
  final ProRepository repository;

  @override
  State<SemsarPageScreen> createState() => _SemsarPageScreenState();
}

class _SemsarPageScreenState extends State<SemsarPageScreen> {
  SemsarPage? _page;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SemsarPage? page;
    final error = await errorOf(
      () async => page = await widget.repository.fetchSemsarPage(widget.userId),
    );
    if (!mounted) return;
    setState(() {
      _page = page;
      _errorMessage = error;
    });
  }

  void _retry() {
    setState(() => _errorMessage = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final errorMessage = _errorMessage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Semsar'),
        leading: backOrHomeButton(
          context,
          route: AppRoutes.explore,
          tooltip: 'Explorer les annonces',
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (errorMessage != null) ...[
                  ErrorMessage(message: errorMessage),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Réessayer'),
                  ),
                ] else if (page == null)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  ..._buildPage(context, page),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildPage(BuildContext context, SemsarPage page) {
    final theme = Theme.of(context);
    final proof = page.proofType?.label.toLowerCase() ?? 'justificatif';
    return [
      Text(
        page.fullName,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: DarBikhirColors.darkGreen,
        ),
      ),
      if (page.agencyName case final agency?)
        Text(agency, style: theme.textTheme.titleMedium),
      if (page.city case final city?) Text(city),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: DarBikhirColors.lightGreen,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.verified_rounded,
              color: DarBikhirColors.primaryGreen,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Documents contrôlés le ${formatDate(page.verifiedAt)} : carte '
                'd’identité et $proof. Ce contrôle ne garantit ni les annonces '
                'ni la conduite du semsar.',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      if (page.activityZone case final zone?) ...[
        Text('Zone d’activité', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(zone),
        const SizedBox(height: 16),
      ],
      if (page.presentation case final presentation?) ...[
        Text('Présentation', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(presentation),
        const SizedBox(height: 16),
      ],
      Text('Annonces publiées : ${page.publishedListings}'),
    ];
  }
}
