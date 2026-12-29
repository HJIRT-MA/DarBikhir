import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../data/moderation_repository.dart';
import 'widgets/hidden_contents_view.dart';
import 'widgets/report_queue_view.dart';

class ModerationScreen extends StatelessWidget {
  const ModerationScreen({super.key, required this.repository});

  final ModerationRepository repository;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Modération'),
            leading: backOrHomeButton(
              context,
              route: AppRoutes.profile,
              tooltip: 'Mon profil',
            ),
            bottom: const TabBar(
              tabs: [Tab(text: 'Signalements'), Tab(text: 'Masqués')],
            ),
          ),
          body: SafeArea(
            // A tab reloads each time it is opened, so it shows the latest decisions.
            child: TabBarView(
              children: [
                ReportQueueView(repository: repository),
                HiddenContentsView(repository: repository),
              ],
            ),
          ),
        ),
      );
}
