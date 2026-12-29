import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/paging/paged_list_controller.dart';
import '../../../../shared/paging/result_page.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/paged_list_view.dart';
import '../../../listings/models/listing.dart' show formatDate;
import '../../data/moderation_repository.dart';
import '../../models/hidden_content.dart';
import '../../models/report.dart';
import 'content_excerpt.dart';

class HiddenContentController extends PagedListController<HiddenContent> {
  HiddenContentController({required this._repository});

  final ModerationRepository _repository;
  ReportTargetType _type = ReportTargetType.post;

  ReportTargetType get type => _type;

  Future<void> show(ReportTargetType type) {
    _type = type;
    return refresh();
  }

  @override
  Future<ResultPage<HiddenContent>> fetchPage(int page) =>
      _repository.fetchHidden(_type, page: page);

  @override
  String idOf(HiddenContent item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les contenus masqués.';
}

/// Hidden contents, which a moderator can make visible again.
class HiddenContentsView extends StatefulWidget {
  const HiddenContentsView({
    super.key,
    required this.repository,
    this.types = ReportTargetType.values,
  });

  final ModerationRepository repository;
  final List<ReportTargetType> types;

  @override
  State<HiddenContentsView> createState() => _HiddenContentsViewState();
}

class _HiddenContentsViewState extends State<HiddenContentsView> {
  late final _controller =
      HiddenContentController(repository: widget.repository);
  bool _isRestoring = false;

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _restore(HiddenContent content) async {
    final confirmed = await confirmAction(
      context,
      title: 'Rétablir ce contenu ?',
      message:
          'Il sera de nouveau accessible, et ses signalements en attente seront classés sans suite.',
      action: 'Rétablir',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isRestoring = true);
    String message;
    try {
      await widget.repository.restore(content.type, content.id);
      message = 'Contenu rétabli.';
    } on AppException catch (e) {
      message = e.type == AppErrorType.conflict
          ? 'Ce contenu a déjà été rétabli.'
          : e.message;
    } catch (_) {
      message = 'Une erreur inattendue est survenue.';
    }
    if (!mounted) return;
    setState(() => _isRestoring = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) => PagedListView<HiddenContent>(
        controller: _controller,
        moreLabel: 'Afficher plus de contenus',
        header: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in widget.types)
                  ChoiceChip(
                    label: Text('${type.label}s'),
                    selected: type == _controller.type,
                    onSelected: (_) => _controller.show(type),
                    selectedColor: DarBikhirColors.lightGreen,
                  ),
              ],
            ),
          ),
        ),
        emptyState: const EmptyState(
          icon: Icons.visibility_outlined,
          title: 'Aucun contenu masqué',
          message: 'Les contenus masqués de ce type apparaîtront ici.',
        ),
        itemBuilder: (context, content) => _buildContent(context, content),
      );

  Widget _buildContent(BuildContext context, HiddenContent content) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${content.isAutomatic ? 'Masqué automatiquement' : 'Masqué'} '
                'le ${formatDate(content.hiddenAt)}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: DarBikhirColors.darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text('Motif : ${content.hiddenReason}'),
              ContentExcerpt(
                title: content.title,
                authorName: content.authorName,
                text: content.text,
              ),
              FilledButton.icon(
                onPressed: _isRestoring ? null : () => _restore(content),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('Rétablir'),
              ),
            ],
          ),
        ),
      );
}
