import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/back_or_home_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_message.dart';
import '../../community/models/community.dart';
import '../../explore/models/explore.dart';
import '../../explore/presentation/explore_map_controller.dart';
import '../../explore/presentation/place_picker_screen.dart';
import '../../explore/presentation/widgets/place_suggestions.dart';
import '../../listings/data/listing_repository.dart';
import '../../listings/data/photo_picker.dart';
import '../../listings/models/listing.dart';
import '../../listings/presentation/listing_form_screen.dart';
import '../models/dar_ai.dart';
import 'dar_ai_button.dart';
import 'dar_ai_controller.dart';
import 'dar_ai_words.dart';
import 'text_side.dart';
import 'widgets/action_editor.dart';
import 'widgets/chat_listing_card.dart';
import 'widgets/confirmation_card.dart';

class DarAiScreen extends StatefulWidget {
  const DarAiScreen({
    super.key,
    required this.controller,
    this.firstQuestion,
    required this.listingRepository,
    required this.mapController,
    required this.pickPlace,
    this.pickPhotos = pickPhotosFromGallery,
  });

  final DarAiController controller;

  /// Asked when the screen opens, for example from the search of the map.
  final String? firstQuestion;
  final ListingRepository listingRepository;
  final ExploreMapController mapController;
  final PlacePicker pickPlace;
  final PhotoPicker pickPhotos;

  @override
  State<DarAiScreen> createState() => _DarAiScreenState();
}

class _DarAiScreenState extends State<DarAiScreen> {
  static const _questions = [
    'Un appartement à Hay Hassani entre 2500 et 4000 DH',
    'Bghit chi studio 9rib l EMSI Orangers',
    'Comment publier une annonce ?',
    'Comment contacter un propriétaire ?',
  ];

  /// The screens of the bottom bar replace the current one; the others open above it.
  static const _tabs = {
    AppRoutes.explore,
    AppRoutes.listings,
    AppRoutes.community,
    AppRoutes.favorites,
    AppRoutes.myListings,
    AppRoutes.profile,
  };

  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  DarAiController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller
      ..addListener(_scrollToEnd)
      ..onMapRequested = _showOnMap
      ..onScreenRequested = _openRequested;
    if (_controller.exchanges.isNotEmpty) _scrollToEnd();
    _askFirst();
  }

  @override
  void didUpdateWidget(DarAiScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.firstQuestion, widget.firstQuestion)) _askFirst();
  }

  void _askFirst() {
    final question = widget.firstQuestion;
    if (question == null) return;
    // The controller warns the screens that are being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ask(question);
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_scrollToEnd);
    // The next screen may already have taken its place.
    if (_controller.onMapRequested == _showOnMap) {
      _controller.onMapRequested = null;
    }
    if (_controller.onScreenRequested == _openRequested) {
      _controller.onScreenRequested = null;
    }
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Follows the answer, unless the member scrolled up to read.
  void _scrollToEnd() {
    final isFollowing = !_scrollController.hasClients ||
        _scrollController.position.extentAfter < 160;
    if (!isFollowing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  void _ask(String text, {bool isSuggested = false}) {
    if (text.trim().isEmpty || _controller.isAnswering) return;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
    _controller.ask(text, isSuggested: isSuggested);
  }

  void _send() {
    if (_controller.isAnswering) return;
    _ask(_textController.text);
    _textController.clear();
  }

  void _startAgain() {
    _textController.clear();
    _controller.startNewConversation();
  }

  void _showOnMap(List<ExplorePin> pins) {
    if (!mounted || pins.isEmpty) return;
    widget.mapController.showSelection(pins);
    context.go(AppRoutes.explore);
  }

  void _showPlace(ExploreZone place) {
    widget.mapController.chooseZone(place);
    context.go(AppRoutes.explore);
  }

  void _open(String route) =>
      _tabs.contains(route) ? context.go(route) : context.push(route);

  /// A screen that the member asked for in the chat.
  void _openRequested(String route) {
    if (mounted) _open(route);
  }

  Future<void> _edit(ConfirmationPart card) async {
    if (card.action != ConfirmationPart.createCommunity) {
      await editAction(
        context,
        confirmation: card,
        pickPlace: widget.pickPlace,
        onSave: (values) => _controller.edit(card.id, values),
      );
      return;
    }
    // The same screen as everywhere else, already filled in.
    final changed = await context.push<CommunityDraft>(
      AppRoutes.newCommunity,
      extra: (
        kind: CommunityKind.values.firstWhere(
          (kind) => kind.code == card.valueOf('kind'),
          orElse: () => CommunityKind.theme,
        ),
        name: card.valueOf('name'),
        description: card.valueOf('description'),
        rules: card.valueOf('rules'),
      ),
    );
    if (changed == null) return;
    final problems = await _controller.edit(card.id, {
      'kind': changed.kind.code,
      'name': changed.name,
      'description': changed.description,
      'rules': changed.rules,
    });
    if (!mounted || problems.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(problems.values.join('\n'))));
  }

  Future<void> _pickPhotos(ConfirmationPart card) async {
    try {
      final photos = await widget.pickPhotos();
      _controller.choosePhotos(
        card.id,
        photos.take(ListingFormScreen.maxPhotos).toList(),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir vos photos.')),
      );
    }
  }

  String? _photoUrl(ExplorePin pin) {
    final path = pin.thumbnailUrl;
    return path == null
        ? null
        : widget.listingRepository
            .publicPhotoUrl(ListingImage(id: pin.id, url: path));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final exchanges = _controller.exchanges;
          final waiting = _controller.waitingQuestion;
          return Scaffold(
            appBar: AppBar(
              title: const Text(DarAiButton.label),
              leading: backOrHomeButton(
                context,
                route: AppRoutes.explore,
                tooltip: 'Explorer',
              ),
              actions: [
                if (exchanges.isNotEmpty)
                  IconButton(
                    onPressed: _startAgain,
                    tooltip: 'Nouvelle conversation',
                    icon: const Icon(Icons.add_comment_outlined),
                  ),
              ],
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    children: [
                      Expanded(
                        child: waiting != null
                            ? _buildSignIn(waiting)
                            : exchanges.isEmpty
                                ? _buildWelcome()
                                : ListView.builder(
                                    controller: _scrollController,
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 16, 16, 8),
                                    itemCount: exchanges.length,
                                    itemBuilder: (context, index) =>
                                        _buildExchange(
                                      exchanges[index],
                                      isLast: index == exchanges.length - 1,
                                    ),
                                  ),
                      ),
                      _buildInput(),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _buildWelcome() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const EmptyState(
            icon: DarAiButton.icon,
            title: 'Comment puis-je vous aider ?',
            message: 'Écrivez comme vous parlez, en français, en arabe, en '
                'darija ou en anglais. Je cherche des annonces, je trouve des '
                'lieux et j’explique l’application.',
          ),
          const SizedBox(height: 16),
          for (final question in _questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () => _ask(question),
                style: OutlinedButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                child: Text(question),
              ),
            ),
        ],
      );

  Widget _buildSignIn(String question) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _Bubble(text: question, isMine: true),
          ),
          const EmptyState(
            icon: DarAiButton.icon,
            title: 'Connectez-vous pour continuer',
            message: 'DarAI répond aux membres. Votre question est gardée : '
                'DarAI la reprend dès que vous êtes connecté.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.go(AppRoutes.signIn(AppRoutes.darAi)),
            child: const Text('Se connecter'),
          ),
        ],
      );

  Widget _buildExchange(Exchange exchange, {required bool isLast}) {
    final error = exchange.error;
    final words = exchange.words;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: _Bubble(text: exchange.question, isMine: true),
        ),
        for (final part in exchange.parts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            // The cards are laid out like the sentence above them.
            child: Directionality(
              textDirection: words.language.isRightToLeft
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: _buildPart(exchange, part, isLast: isLast),
            ),
          ),
        if (exchange.isWriting)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _Working(tool: exchange.tool, words: words),
          ),
        if (error != null) ...[
          ErrorMessage(message: error),
          if (isLast)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () => context.go(AppRoutes.explore),
                  child: Text(words.say('usualSearch')),
                ),
                TextButton(
                  onPressed: _controller.retry,
                  child: Text(words.say('retry')),
                ),
              ],
            ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildPart(Exchange exchange, AnswerPart part,
          {required bool isLast}) =>
      switch (part) {
        TextPart(:final text) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Bubble(text: text, isMine: false),
          ),
        ListingsPart() => _buildListings(part, exchange.words),
        MapPart(:final pins) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => _showOnMap(pins),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(
                pins.length == 1
                    ? exchange.words.say('seeAgainOne')
                    : exchange.words.say('seeAgain', n: pins.length),
              ),
            ),
          ),
        PlacesPart(:final places) => Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final place in places)
                  ListTile(
                    onTap: () => _showPlace(place),
                    leading: Icon(
                      placeIcon(place),
                      color: DarBikhirColors.primaryGreen,
                    ),
                    title: Text(place.name),
                    subtitle: Text(exchange.words.place(place)),
                    trailing: Icon(
                      Icons.map_outlined,
                      semanticLabel: exchange.words.say('seeOnMap'),
                    ),
                  ),
              ],
            ),
          ),
        CommunitiesPart(:final communities) => Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final community in communities)
                  ListTile(
                    onTap: () =>
                        context.push(AppRoutes.communityPosts(community.slug)),
                    leading: const Icon(
                      Icons.forum_outlined,
                      color: DarBikhirColors.primaryGreen,
                    ),
                    title: Text(community.name),
                    subtitle: Text(
                      community.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
              ],
            ),
          ),
        ScreenPart(:final label, :final route) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: () => _open(route),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(label),
            ),
          ),
        ItemsPart(:final items, :final isChoice) => Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (index, item) in items.indexed)
                  _buildItem(index, item, isChoice: isChoice, isLast: isLast),
              ],
            ),
          ),
        // A suggested search still gives its result later; an old question has no answer any more.
        SuggestionsPart(:final suggestions, :final isChoice) =>
          (isLast ? !exchange.isWriting : !isChoice)
              ? Wrap(
                  spacing: 8,
                  children: [
                    for (final suggestion in suggestions)
                      ActionChip(
                        label: Text(readable(suggestion)),
                        onPressed: () => _ask(suggestion, isSuggested: true),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ConfirmationPart() => ConfirmationCard(
            key: ValueKey(part.id),
            confirmation: part,
            photoUrl: part.pin == null ? null : _photoUrl(part.pin!),
            onDecide: (isAccepted) =>
                _controller.decide(part.id, isAccepted: isAccepted),
            onEdit: () => _edit(part),
            onPickPhotos: () => _pickPhotos(part),
            onPublishAgain: () => _controller.publishAgain(part.id),
            onOpen: _open,
          ),
      };

  Widget _buildItem(
    int index,
    DarAiItem item, {
    required bool isChoice,
    required bool isLast,
  }) {
    final route = item.route;
    final canChoose = isChoice && isLast && !_controller.isAnswering;
    return ListTile(
      onTap: canChoose
          ? () => _ask('${index + 1}', isSuggested: true)
          : route == null
              ? null
              : () => _open(route),
      title: Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textDirection: sideOf(item.title),
      ),
      subtitle: switch (item.subtitle) {
        final text? when text.isNotEmpty =>
          Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
        _ => null,
      },
      trailing: route == null && !canChoose
          ? null
          : const Icon(Icons.chevron_right_rounded),
    );
  }

  Widget _buildListings(ListingsPart part, DarAiWords words) {
    final theme = Theme.of(context);
    final count = part.pins.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          readable(words.found(part)),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (final pin in part.pins)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChatListingCard(
              key: ValueKey('chat-${pin.id}'),
              pin: pin,
              words: words,
              photoUrl: _photoUrl(pin),
              onOpen: () => context.push(AppRoutes.listing(pin.id)),
              onShowOnMap: () => _showOnMap([pin]),
            ),
          ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => _showOnMap(part.pins),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(words.say('seeAllOnMap', n: count)),
            ),
          ),
      ],
    );
  }

  Widget _buildInput() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 10),
        child: Row(
          children: [
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: _textController,
                builder: (context, value, _) => TextField(
                  controller: _textController,
                  textDirection: value.text.isEmpty ? null : sideOf(value.text),
                  minLines: 1,
                  maxLines: 4,
                  maxLength: DarAiController.maxLength,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Votre question',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: _controller.isAnswering ? null : _send,
              tooltip: 'Envoyer',
              color: DarBikhirColors.primaryGreen,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.isMine});

  final String text;
  final bool isMine;

  @override
  Widget build(BuildContext context) => Container(
        margin: isMine
            ? const EdgeInsetsDirectional.only(start: 40, bottom: 12, top: 4)
            : const EdgeInsetsDirectional.only(end: 24),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color:
              isMine ? DarBikhirColors.primaryGreen : DarBikhirColors.surface,
          borderRadius: BorderRadius.circular(16),
          border:
              isMine ? null : Border.all(color: Theme.of(context).dividerColor),
        ),
        child: SelectableText(
          readable(text),
          textDirection: sideOf(text),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isMine ? Colors.white : null,
                height: 1.4,
              ),
        ),
      );
}

class _Working extends StatelessWidget {
  const _Working({required this.tool, required this.words});

  final String? tool;
  final DarAiWords words;

  String get _label => words.say(
        switch (tool) {
          'search_listings' ||
          'find_place' ||
          'search_communities' ||
          'search_posts' =>
            'searching',
          'get_listing_details' ||
          'my_listings' ||
          'my_favorites' ||
          'my_conversations' ||
          'my_notifications' ||
          'my_prospects' =>
            'reading',
          null || 'explain_app' || 'open_screen' || 'show_on_map' => 'thinking',
          _ => 'preparing',
        },
      );

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(_label)),
          ],
        ),
      );
}
