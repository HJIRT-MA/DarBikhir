import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/deal/models/deal.dart';
import 'package:darbikhir_front/features/notifications/models/app_notification.dart';

import 'fakes.dart';

Future<AuthController> _openApp(
  WidgetTester tester, {
  FakeDealRepository? deals,
  FakeNotificationRepository? notifications,
  String listingOwnerId = 'someone-else',
  bool asVisitor = false,
  String? location,
}) async {
  // The size of a small phone, where an overflow would fail the test.
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final UserProfile? profile = asVisitor ? null : testProfile();
  final auth = AuthController(repository: FakeAuthRepository(profile: profile));
  await tester.pumpWidget(
    DarBikhirApp(
      authController: auth,
      listingRepository:
          FakeListingRepository([testListing(ownerId: listingOwnerId)]),
      communityRepository: FakeCommunityRepository(posts: [testPost()]),
      moderationRepository: FakeModerationRepository(),
      dealRepository: deals ?? FakeDealRepository(),
      notificationRepository: notifications ?? FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      aiRepository: FakeAiRepository(),
      assistantRepository: FakeAssistantRepository(),
      exploreSources: fakeExploreSources(),
    ),
  );
  await tester.pumpAndSettle();
  if (location != null) {
    await _goTo(tester, location);
  }
  return auth;
}

Future<void> _goTo(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).last)).go(location);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final _chat = AppRoutes.conversation(conversationId);
const _offer = OfferDraft(amount: 4000);

void main() {
  testWidgets('A member contacts an owner, then finds the conversation again',
      (WidgetTester tester) async {
    final deals = FakeDealRepository(isStarted: false);
    await _openApp(tester, deals: deals, location: AppRoutes.listing('listing-1'));

    await _tap(tester, find.text('Contacter'));
    expect(find.text('Contacter Salma Idrissi'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Bonjour Salma');
    await _tap(tester, find.text('Envoyer'));
    expect(deals.actions, ['contact:listing-1']);
    expect(find.text('Bonjour Salma'), findsOneWidget);

    await _tap(tester, find.byTooltip('Retour'));
    await _tap(tester, find.text('Contacter'));
    expect(find.text('Bonjour Salma'), findsOneWidget);
    expect(deals.actions, hasLength(1));
  });

  testWidgets('A refused first message is explained in French',
      (WidgetTester tester) async {
    final deals = FakeDealRepository(isStarted: false)
      ..nextError = AppException.unknown('These members can no longer…');
    await _openApp(tester, deals: deals, location: AppRoutes.listing('listing-1'));
    await _tap(tester, find.text('Contacter'));
    await _tap(tester, find.text('Envoyer'));
    expect(find.text('Vous ne pouvez pas contacter ce membre.'), findsOneWidget);
    expect(find.text('Contacter'), findsOneWidget);
  });

  testWidgets('Visitors must sign in, and owners cannot contact themselves',
      (WidgetTester tester) async {
    await _openApp(
      tester,
      asVisitor: true,
      location: AppRoutes.listing('listing-1'),
    );
    await _tap(tester, find.text('Contacter'));
    expect(
      find.text('Connectez-vous pour contacter l’auteur de l’annonce.'),
      findsOneWidget,
    );
    for (final location in [
      AppRoutes.messages,
      _chat,
      AppRoutes.notifications,
    ]) {
      await _goTo(tester, location);
      expect(find.text('Créer un compte'), findsOneWidget);
    }
    await _goTo(tester, AppRoutes.listings);
    expect(find.byTooltip('Messages'), findsNothing);
  });

  testWidgets('An owner has no contact button on their own listing',
      (WidgetTester tester) async {
    await _openApp(
      tester,
      listingOwnerId: testProfile().id,
      location: AppRoutes.listing('listing-1'),
    );
    expect(find.text('Appartement à Maârif'), findsOneWidget);
    expect(find.text('Contacter'), findsNothing);
  });

  testWidgets('New messages arrive by themselves and are marked as read',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()..addMessage('Bonjour');
    await _openApp(tester, deals: deals, location: AppRoutes.messages);
    expect(find.text('Salma Idrissi'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await _tap(tester, find.text('Salma Idrissi'));
    expect(deals.readNumber, 1);
    deals.addMessage('Toujours là ?');
    expect(find.text('Toujours là ?'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Toujours là ?'), findsOneWidget);
    expect(find.text('Bonjour'), findsOneWidget);
    expect(deals.readNumber, 2);

    // Nothing is requested any more once the conversation is closed.
    await _tap(tester, find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    final requests = deals.threadRequests;
    await tester.pump(const Duration(seconds: 20));
    expect(deals.threadRequests, requests);
  });

  testWidgets('A message is sent, and kept in the field when it fails',
      (WidgetTester tester) async {
    final deals = FakeDealRepository();
    await _openApp(tester, deals: deals, location: _chat);
    deals.nextError = AppException.network();
    await tester.enterText(find.byType(TextField), 'Mon message');
    await _tap(tester, find.byTooltip('Envoyer'));
    expect(find.widgetWithText(TextField, 'Mon message'), findsOneWidget);
    expect(find.textContaining('Impossible de se connecter'), findsOneWidget);

    await _tap(tester, find.byTooltip('Envoyer'));
    expect(deals.actions, ['send:Mon message']);
    expect(find.widgetWithText(TextField, 'Mon message'), findsNothing);
    expect(find.text('Mon message'), findsOneWidget);
  });

  testWidgets('Older messages are loaded on request',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()..pageSize = 3;
    for (var i = 1; i <= 5; i++) {
      deals.addMessage('Message $i');
    }
    await _openApp(tester, deals: deals, location: _chat);
    expect(find.text('Message 2'), findsNothing);
    await _tap(tester, find.text('Afficher les messages précédents'));
    expect(find.text('Message 1'), findsOneWidget);
    expect(find.text('Message 5'), findsOneWidget);
    expect(find.text('Afficher les messages précédents'), findsNothing);
  });

  testWidgets('Accepting an offer says that it is not a lease',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()..addOffer(_offer);
    await _openApp(tester, deals: deals, location: _chat);
    expect(find.text('Offre reçue'), findsOneWidget);
    expect(find.text('Retirer'), findsNothing);

    await _tap(tester, find.text('Accepter'));
    expect(find.textContaining('n’est pas signer un bail'), findsOneWidget);
    await _tap(tester, find.text('Annuler'));
    expect(deals.actions, isEmpty);

    await _tap(tester, find.text('Accepter'));
    await _tap(tester, find.text('Accepter l’offre'));
    expect(deals.actions, ['accept:offer-1']);
    expect(find.text('Acceptée'), findsOneWidget);
    expect(find.textContaining('aucun bail n’est signé'), findsOneWidget);
    expect(find.text('Refuser'), findsNothing);
  });

  testWidgets('A counter-offer keeps the previous offer',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()..addOffer(_offer);
    await _openApp(tester, deals: deals, location: _chat);
    await _tap(tester, find.text('Contre-offre'));
    await _tap(tester, find.text('Envoyer l’offre'));
    expect(find.text('Montant invalide'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '4 200,50');
    await _tap(tester, find.text('Envoyer l’offre'));

    expect(deals.actions, ['counter:offer-1:4200.5']);
    expect(find.text('Suivie d’une contre-offre'), findsOneWidget);
    expect(find.text('Votre contre-offre'), findsOneWidget);

    // One offer waits at a time.
    await _tap(tester, find.byTooltip('Proposer une offre ou une visite'));
    expect(find.text('Une offre est déjà en attente'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await _tap(tester, find.text('Retirer'));
    expect(deals.actions.last, 'cancel:offer-2');
  });

  testWidgets('An offer settled in the meantime shows its real state',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()..addOffer(_offer);
    await _openApp(tester, deals: deals, location: _chat);
    await _tap(tester, find.text('Accepter'));
    deals
      ..settle('offer-1', OfferStatus.expired)
      ..nextError = AppException.conflict();
    await _tap(tester, find.text('Accepter l’offre'));
    expect(find.textContaining('n’est plus possible'), findsOneWidget);
    expect(find.text('Expirée'), findsOneWidget);
    expect(find.text('Accepter'), findsNothing);
  });

  testWidgets('A visit is proposed, confirmed and cancelled',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()
      ..addVisit(DateTime.now().add(const Duration(days: 2)));
    await _openApp(tester, deals: deals, location: _chat);
    await _tap(tester, find.text('Confirmer'));
    expect(find.text('Confirmée'), findsOneWidget);
    await _tap(tester, find.text('Annuler la visite'));
    await _tap(tester, find.text('Confirmer l’annulation'));
    expect(find.text('Annulée'), findsOneWidget);

    await _tap(tester, find.byTooltip('Proposer une offre ou une visite'));
    await _tap(tester, find.text('Proposer une visite'));
    await _tap(tester, find.text('OK'));
    await _tap(tester, find.text('OK'));
    expect(deals.actions, ['confirm:visit-1', 'cancel:visit-1', 'visit']);
    expect(find.text('Votre proposition de visite'), findsOneWidget);
    expect(find.textContaining('à 10:00'), findsOneWidget);
  });

  testWidgets('Blocking closes the conversation but keeps its history',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()
      ..addMessage('Bonjour')
      ..addOffer(_offer);
    await _openApp(tester, deals: deals, location: _chat);
    await _tap(tester, find.byTooltip('Bloquer ce membre'));
    await _tap(tester, find.text('Bloquer'));

    expect(find.text('Bonjour'), findsOneWidget);
    expect(find.text('Vous avez bloqué ce membre.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Accepter'), findsNothing);
    expect(find.text('Refuser'), findsOneWidget);

    await _tap(tester, find.text('Débloquer'));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('A conversation closed by the other side cannot be answered',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()
      ..addMessage('Bonjour')
      ..isClosed = true;
    await _openApp(tester, deals: deals, location: _chat);
    expect(find.text('Cette conversation est fermée.'), findsOneWidget);
    expect(find.text('Débloquer'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('An archived listing allows messages but no offer or visit',
      (WidgetTester tester) async {
    final deals = FakeDealRepository()
      ..addOffer(_offer)
      ..addVisit(DateTime.now().add(const Duration(days: 2)))
      ..isListingPublished = false;
    await _openApp(tester, deals: deals, location: _chat);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Proposer une offre ou une visite'), findsNothing);
    expect(find.text('Accepter'), findsNothing);
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Confirmer'), findsNothing);
    expect(find.text('Décliner'), findsOneWidget);
  });

  testWidgets('The badge follows the notifications until the member signs out',
      (WidgetTester tester) async {
    final notifications = FakeNotificationRepository([
      testNotification(
        NotificationType.newMessage,
        conversationId: conversationId,
      ),
      testNotification(
        NotificationType.postHidden,
        id: 'notification-2',
        postId: 'post-1',
      ),
    ]);
    final auth = await _openApp(
      tester,
      notifications: notifications,
      location: AppRoutes.listings,
    );
    await _tap(tester, find.byTooltip('Notifications (2 non lues)'));
    await _tap(
      tester,
      find.text('Votre publication a été masquée par la modération.'),
    );
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);
    await _tap(tester, find.byTooltip('Retour'));
    await _tap(tester, find.byTooltip('Tout marquer comme lu'));
    await _tap(tester, find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications'), findsOneWidget);

    notifications.notifications.add(
      testNotification(NotificationType.visitProposed, id: 'notification-3'),
    );
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications (1 non lues)'), findsOneWidget);

    await auth.logout();
    await tester.pumpAndSettle();
    final requests = notifications.countRequests;
    await tester.pump(const Duration(minutes: 2));
    expect(notifications.countRequests, requests);
  });
}
