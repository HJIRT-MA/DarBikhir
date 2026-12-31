import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/dar_ai/data/dar_ai_repository.dart';
import 'package:darbikhir_front/features/dar_ai/models/dar_ai.dart';
import 'package:darbikhir_front/features/dar_ai/presentation/dar_ai_controller.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/explore/models/explore.dart';
import 'package:darbikhir_front/features/explore/presentation/explore_map_controller.dart';
import 'package:darbikhir_front/features/listings/models/listing_filter.dart';

import 'fakes.dart';
import 'scripted_api.dart';

final _pins = [
  testPin(id: 'a', title: 'Appartement calme', price: 3000),
  testPin(
    id: 'b',
    title: 'Grand studio',
    price: 3500,
    position: const LatLng(33.60, -7.61),
  ),
];

Stream<DarAiEvent> _answer(
  List<DarAiEvent> events, {
  String conversationId = 'chat-1',
}) =>
    Stream.fromIterable(
      [AnswerStarted(conversationId), ...events, const AnswerFinished()],
    );

ListingsPart _found({int? total, SearchCriteria? criteria}) => ListingsPart(
      pins: _pins,
      total: total ?? _pins.length,
      criteria: criteria ?? const SearchCriteria(),
    );

ConfirmationPart _contact() => ConfirmationPart(
      id: 'confirmation-1',
      action: DarAiAction.contactOwner,
      pin: _pins.first,
      message: 'Bonjour, est-il libre ?',
    );

void main() {
  late FakeDarAiRepository repository;
  late FakeExploreRepository explore;

  setUp(() {
    repository = FakeDarAiRepository();
    explore = FakeExploreRepository(primary: [testPin(id: 'other')]);
  });

  Future<GoRouter> open(
    WidgetTester tester, {
    UserProfile? profile,
    FakeAuthRepository? auth,
    String route = AppRoutes.darAi,
    Size size = const Size(360, 740),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      DarBikhirApp(
        authController:
            AuthController(
          repository: auth ?? FakeAuthRepository(profile: profile),
        ),
        listingRepository: FakeListingRepository(),
        communityRepository: FakeCommunityRepository(),
        moderationRepository: FakeModerationRepository(),
        dealRepository: FakeDealRepository(),
        notificationRepository: FakeNotificationRepository(),
        proRepository: FakeProRepository(),
        darAiRepository: repository,
        exploreSources: fakeExploreSources(repository: explore),
      ),
    );
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first))
      ..go(route);
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  String location(GoRouter router) => router.state.uri.path;

  group('screen', () {
    testWidgets('a visitor signs in, then DarAI answers the kept question',
        (tester) async {
      repository.answers.add(_answer([const TextWritten('Bonjour !')]));
      final auth = FakeAuthRepository()..member = testProfile();
      final router = await open(tester, auth: auth);
      await ask(tester, 'un studio à Agdal');
      expect(find.text('Connectez-vous pour continuer'), findsOneWidget);
      expect(repository.questions, isEmpty);

      await tapOn(tester, find.text('Se connecter'));
      expect(location(router), AppRoutes.welcome);
      await tapOn(tester, find.text('Se connecter'));
      expect(location(router), AppRoutes.darAi);
      expect(repository.questions.single.text, 'un studio à Agdal');
      expect(find.text('Bonjour !'), findsOneWidget);
    });

    testWidgets('every main screen has the button', (tester) async {
      final router = await open(
        tester,
        profile: testProfile(roles: ['USER', 'OWNER']),
        route: AppRoutes.explore,
      );
      for (final route in [
        AppRoutes.explore,
        AppRoutes.listings,
        AppRoutes.community,
        AppRoutes.favorites,
        AppRoutes.myListings,
        AppRoutes.profile,
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('DarAI'));
        await tester.pumpAndSettle();
        expect(
          find.text('Comment puis-je vous aider ?'),
          findsOneWidget,
          reason: route,
        );
      }
    });

    testWidgets('a suggested question shows real cards and what was understood',
        (tester) async {
      repository.answers.add(
        _answer([
          const ToolStarted('search_listings'),
          PartAdded(
            _found(
              total: 12,
              criteria: const SearchCriteria(
                placeName: 'Hay Hassani',
                radiusKm: 2,
                minPrice: 2500,
                maxPrice: 4000,
              ),
            ),
          ),
          const TextWritten('Voici deux '),
          const TextWritten('annonces.'),
        ]),
      );
      final router = await open(tester, profile: testProfile());
      await tapOn(
        tester,
        find.text('Un appartement à Hay Hassani entre 2500 et 4000 DH'),
      );

      expect(repository.questions.single.isSuggested, isFalse);
      expect(find.text('Voici deux annonces.'), findsOneWidget);
      expect(find.text('Appartement calme'), findsOneWidget);
      expect(find.text('Grand studio'), findsOneWidget);
      expect(
        find.textContaining('2 premières annonces sur 12 · Hay Hassani · 2\u00A0km'),
        findsOneWidget,
      );
      await tapOn(tester, find.text('Voir').first);
      expect(location(router), AppRoutes.listing('a'));
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Voici deux annonces.'), findsOneWidget);
    });

    testWidgets('the map shows exactly the listings of the assistant',
        (tester) async {
      repository.answers
        ..add(_answer([PartAdded(_found())]))
        ..add(
          _answer([
            PartAdded(MapPart(_pins)),
            const TextWritten('La carte est ouverte.'),
          ]),
        );
      final router = await open(tester, profile: testProfile());
      await ask(tester, 'un appartement');
      await ask(tester, 'montre-les sur la carte');

      expect(location(router), AppRoutes.explore);
      expect(
        find.text('Seules les annonces de DarAI sont affichées.'),
        findsOneWidget,
      );
      expect(find.text('Choix de DarAI · 2 offres'), findsOneWidget);
      expect(find.text('Appartement calme'), findsOneWidget);
      expect(find.byKey(const ValueKey('offer-other')), findsNothing);
      // Nothing covers the prices.
      expect(find.text('Lancer DarAI'), findsNothing);

      // The conversation is still there.
      await tester.tap(find.byTooltip('DarAI'));
      await tester.pumpAndSettle();
      expect(find.text('La carte est ouverte.'), findsOneWidget);
      expect(find.text('Revoir les 2 annonces sur la carte'), findsOneWidget);
    });

    testWidgets('a refinement stays in the conversation, a new one starts again',
        (tester) async {
      repository.answers
        ..add(_answer([const TextWritten('Première réponse.')]))
        ..add(
          _answer([
            const PartAdded(SuggestionsPart(['Budget jusqu’à 4500 DH'])),
            const TextWritten('Rien à ce prix.'),
          ]),
        )
        ..add(_answer([const TextWritten('Voilà.')]));
      await open(tester, profile: testProfile());
      await ask(tester, 'un appartement');
      await ask(tester, 'moins cher');
      await tapOn(tester, find.text('Budget jusqu’à 4500 DH'));

      expect(repository.questions.map((question) => question.conversationId), [
        null,
        'chat-1',
        'chat-1',
      ]);
      expect(repository.questions.last.isSuggested, isTrue);
      expect(find.byType(ActionChip), findsNothing);

      await tester.tap(find.byTooltip('Nouvelle conversation'));
      await tester.pumpAndSettle();
      expect(find.text('Comment puis-je vous aider ?'), findsOneWidget);
      expect(repository.forgotten, ['chat-1']);
      await ask(tester, 'bonjour');
      expect(repository.questions.last.conversationId, isNull);
    });

    testWidgets('the steps of the app come with a button to the screen',
        (tester) async {
      repository.answers.add(
        _answer([
          const PartAdded(ScreenPart('Nouvelle annonce', '/my-listings/new')),
          const TextWritten('1. Ouvrez vos annonces.'),
        ]),
      );
      final router = await open(
        tester,
        profile: testProfile(roles: ['USER', 'OWNER']),
      );
      await ask(tester, 'Comment publier ?');
      // The button comes after the steps, although it arrived first.
      expect(
        tester.getTopLeft(find.text('Nouvelle annonce')).dy,
        greaterThan(tester.getTopLeft(find.text('1. Ouvrez vos annonces.')).dy),
      );
      await tapOn(tester, find.text('Nouvelle annonce'));
      expect(location(router), AppRoutes.newListing);
    });

    testWidgets('the owner is contacted only with the message accepted',
        (tester) async {
      repository.answers.add(_answer([PartAdded(_contact())]));
      final router = await open(tester, profile: testProfile());
      await ask(tester, 'contacte le premier');
      expect(repository.decisions, isEmpty);

      await tester.enterText(find.byType(TextField).first, 'Libre en mai ?');
      await tester.pumpAndSettle();
      await tapOn(tester, find.widgetWithText(FilledButton, 'Envoyer'));
      expect(repository.decisions.single, (
        confirmationId: 'confirmation-1',
        isAccepted: true,
        message: 'Libre en mai ?',
      ));
      expect(find.text('Message envoyé.'), findsOneWidget);
      await tapOn(tester, find.text('Ouvrir la conversation'));
      expect(location(router), AppRoutes.conversation(dealConversationId));
    });

    testWidgets('a refused or failed action changes nothing', (tester) async {
      repository
        ..answers.add(_answer([PartAdded(_contact())]))
        ..decisionError = AppException.tooManyRequests();
      await open(tester, profile: testProfile());
      await ask(tester, 'contacte le premier');
      await tapOn(tester, find.widgetWithText(FilledButton, 'Envoyer'));
      expect(find.textContaining('trop d’actions'), findsOneWidget);

      repository.decisionError = null;
      await tapOn(tester, find.text('Annuler'));
      expect(repository.decisions.single.isAccepted, isFalse);
      expect(find.text('Annulé, rien n’a été fait.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Envoyer'), findsNothing);
    });

    testWidgets('when the service is down, the search stays one tap away',
        (tester) async {
      repository.answers
        ..add(Stream.fromIterable(const [AnswerStarted('c'), AnswerFailed()]))
        ..add(_answer([const TextWritten('Me revoilà.')]));
      final router = await open(tester, profile: testProfile());
      await ask(tester, 'bonjour');
      expect(find.textContaining('DarAI ne répond pas'), findsOneWidget);
      await tapOn(tester, find.text('Réessayer'));
      expect(find.text('Me revoilà.'), findsOneWidget);
      expect(find.text('bonjour'), findsOneWidget);

      repository.answers.add(Stream.error(AppException.tooManyRequests()));
      await ask(tester, 'encore');
      expect(find.textContaining('beaucoup de messages'), findsOneWidget);
      await tapOn(tester, find.text('Recherche habituelle'));
      expect(location(router), AppRoutes.explore);
    });

    testWidgets('Arabic is written from right to left', (tester) async {
      repository.answers.add(_answer([const TextWritten('لقيت جوج ديال الشقق.')]));
      await open(tester, profile: testProfile());
      await ask(tester, 'بغيت شقة');
      for (final text in ['بغيت شقة', 'لقيت جوج ديال الشقق.']) {
        final bubble = tester.widget<SelectableText>(
          find.widgetWithText(SelectableText, text),
        );
        expect(bubble.textDirection, TextDirection.rtl);
      }
    });

    testWidgets('fits a small phone with large text', (tester) async {
      repository.answers.add(
        _answer([
          PartAdded(_found()),
          PartAdded(_contact()),
          const PartAdded(CommunitiesPart([testCommunity])),
          const PartAdded(SuggestionsPart(['Dans un rayon de 9 km'])),
          const TextWritten('Voici ce que j’ai trouvé pour vous.'),
        ]),
      );
      await open(
        tester,
        profile: testProfile(),
        size: const Size(320, 600),
        textScale: 1.6,
      );
      await ask(tester, 'un appartement');
      expect(tester.takeException(), isNull);
    });
  });

  group('controller', () {
    test('a forgotten conversation starts again with the same question',
        () async {
      repository.answers
        ..add(_answer([const TextWritten('Un.')]))
        ..add(Stream.error(AppException.notFound()))
        ..add(
          _answer([const TextWritten('Deux.')], conversationId: 'chat-2'),
        );
      final controller = DarAiController(repository: repository);
      addTearDown(controller.dispose);
      await controller.ask('première');
      await controller.ask('deuxième');
      expect(
        repository.questions.map((question) => question.conversationId),
        [null, 'chat-1', null],
      );
      expect(controller.exchanges, hasLength(2));
      expect(controller.exchanges.last.error, isNull);
    });

    test('an answer cut before its end is reported', () async {
      repository.answers.add(
        Stream.fromIterable(const [AnswerStarted('c'), TextWritten('Voi')]),
      );
      final controller = DarAiController(repository: repository);
      addTearDown(controller.dispose);
      await controller.ask('bonjour');
      expect(controller.exchanges.single.error, isNotNull);
      expect(controller.isAnswering, isFalse);
    });

    test('nothing is left after a sign-out, even while answering', () async {
      final events = StreamController<DarAiEvent>();
      repository.answers.add(events.stream);
      final controller = DarAiController(repository: repository);
      addTearDown(controller.dispose);
      unawaited(controller.ask('bonjour'));
      events.add(const AnswerStarted('chat-1'));
      await pumpEventQueue();
      expect(controller.isAnswering, isTrue);

      controller.onSessionChanged();
      expect(repository.lastCancelToken!.isCancelled, isTrue);
      events.add(const TextWritten('Trop tard.'));
      await pumpEventQueue();
      expect(controller.exchanges, isEmpty);
      await events.close();
    });
  });

  group('selection on the map', () {
    late ExploreMapController controller;

    setUp(() {
      controller = ExploreMapController(
        sources: fakeExploreSources(repository: explore),
      );
      addTearDown(controller.dispose);
    });

    test('is not replaced by the opening of the map or a refresh', () async {
      controller.showSelection(_pins);
      await controller.start();
      await controller.refresh();
      expect(explore.requests, isEmpty);
      expect(controller.result.primary.map((pin) => pin.id), ['a', 'b']);
      expect(controller.result.nearby, isEmpty);
      final target = controller.cameraTarget;
      for (final pin in _pins) {
        expect(
          const Distance()(target.center, pin.position),
          lessThan(target.radiusKm * 1000),
        );
      }
    });

    test('ignores an older answer that arrives late', () async {
      final late = Completer<ExploreResult>();
      explore.answer = (_) => late.future;
      final refresh = controller.refresh();
      controller.showSelection(_pins);
      late.complete(ExploreResult(primary: [testPin(id: 'other')]));
      await refresh;
      expect(controller.result.primary.map((pin) => pin.id), ['a', 'b']);
    });

    test('ends with the next search', () async {
      controller.showSelection(_pins);
      await controller.showAllOffers();
      expect(controller.isShowingSelection, isFalse);
      expect(explore.requests.single.visibleArea, isNotNull);

      controller.showSelection(_pins);
      await controller.applyFilter(const ListingFilter(maxPrice: 4000));
      expect(controller.isShowingSelection, isFalse);
      expect(controller.result.primary.single.id, 'other');
    });
  });

  group('repository', () {
    test('reads the events, even cut in the middle of a letter', () async {
      final bytes = utf8.encode(
        'event:started\ndata:{"conversationId":"chat-1"}\n\n'
        'event:unknown\ndata:{"a":1}\n\n'
        'event:text\ndata:{"text":"À côté"}\n\n'
        'event:listings\ndata:{"total":0,"listings":[],"criteria":{"place":null,"bedrooms":2,"features":["WIFI"]}}\n\n'
        'event:screen\ndata:{"label":"Profil","route":"/profile"}\n\n'
        'event:finished\ndata:{}\n\n',
      );
      final adapter = _EventAdapter([200], [
        for (final byte in bytes) Uint8List.fromList([byte]),
      ]);
      final events = await DarAiRepository(
        apiClient: apiClientWith(adapter),
      ).ask('bonjour', conversationId: 'chat-1').toList();

      expect(events, hasLength(5));
      expect((events[1] as TextWritten).text, 'À côté');
      final listings = (events[2] as PartAdded).part as ListingsPart;
      expect(listings.criteria.labels.first, '2 chambres');
      expect(events.last, isA<AnswerFinished>());
      expect(adapter.requests.single.data, {
        'conversationId': 'chat-1',
        'text': 'bonjour',
        'suggested': false,
      });
    });

    test('refreshes the token, then explains a refusal', () async {
      final adapter = _EventAdapter([401, 503], [
        utf8.encode('{"error":"SERVICE_UNAVAILABLE"}'),
      ]);
      await expectLater(
        DarAiRepository(apiClient: apiClientWith(adapter)).ask('bonjour'),
        emitsError(
          isA<AppException>()
              .having((e) => e.type, 'type', AppErrorType.backendUnavailable)
              .having((e) => e.message, 'message', contains('Ce service')),
        ),
      );
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer new-token',
      );
    });
  });
}

class _EventAdapter implements HttpClientAdapter {
  _EventAdapter(this._statusCodes, this._chunks);

  final List<int> _statusCodes;
  final List<Uint8List> _chunks;
  final List<RequestOptions> requests = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final statusCode = _statusCodes[requests.length];
    requests.add(options);
    await requestStream?.drain<void>();
    return ResponseBody(
      Stream.fromIterable(_chunks),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['text/event-stream'],
      },
    );
  }
}
