import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/notifications/models/app_notification.dart';
import 'package:darbikhir_front/features/pro/data/document_files.dart';
import 'package:darbikhir_front/features/pro/models/prospect.dart';
import 'package:darbikhir_front/features/pro/models/semsar_application.dart';
import 'package:darbikhir_front/features/pro/presentation/semsar_application_screen.dart';

import 'fakes.dart';

/// The size of a small phone, where an overflow would fail the test.
void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Opens the app at [location]; without roles, as a visitor.
Future<FakeAuthRepository> _openApp(
  WidgetTester tester,
  String location, {
  List<String>? roles,
  FakeProRepository? pro,
  FakeNotificationRepository? notifications,
}) async {
  _usePhone(tester);
  final auth = FakeAuthRepository(
    profile: roles == null ? null : testProfile(roles: roles),
  );
  await tester.pumpWidget(
    DarBikhirApp(
      authController: AuthController(repository: auth),
      listingRepository: FakeListingRepository(
        [testListing(isOwnerVerified: true)],
      ),
      communityRepository: FakeCommunityRepository(),
      moderationRepository: FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: notifications ?? FakeNotificationRepository(),
      proRepository: pro ?? FakeProRepository(),
      darAiRepository: FakeDarAiRepository(),
      exploreSources: fakeExploreSources(),
    ),
  );
  await tester.pumpAndSettle();
  await _goTo(tester, location);
  return auth;
}

Future<void> _goTo(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).last)).go(location);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens only the application screen, with a file chosen in advance.
Future<void> _openApplication(
  WidgetTester tester,
  FakeProRepository pro,
  Uint8List file,
) async {
  _usePhone(tester);
  final auth = AuthController(
    repository: FakeAuthRepository(profile: testProfile()),
  );
  addTearDown(auth.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => SemsarApplicationScreen(
          repository: pro,
          authController: auth,
          pickFile: () async => PickedDocument(name: 'carte.png', bytes: file),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

Prospect _prospect({ProspectStage stage = ProspectStage.isNew}) => Prospect(
      id: 'prospect-1',
      name: 'Yassine Berrada',
      phone: '0612345678',
      notes: 'Cherche un deux-pièces',
      stage: stage,
      updatedAt: DateTime(2027, 3, 1),
    );

void main() {
  testWidgets('A member sends the three documents', (tester) async {
    final pro = FakeProRepository();
    await _openApplication(tester, pro, transparentPng);
    expect(find.textContaining('30 jours après la décision'), findsOneWidget);
    await _tap(tester, find.text('Commencer ma demande'));

    FilledButton send() => tester.widget(
          find.ancestor(
            of: find.text('Envoyer la demande'),
            matching: find.byType(FilledButton),
          ),
        );
    for (final kind in DocumentKind.values) {
      expect(send().onPressed, isNull);
      await _tap(tester, find.byKey(ValueKey(kind)));
    }
    expect(send().onPressed, isNull);
    await _tap(tester, find.byType(DropdownButtonFormField<ProofType>));
    await _tap(tester, find.text('Registre de commerce').last);
    await _tap(tester, find.text('Envoyer la demande'));

    expect(pro.actions, [
      'start',
      'document:ID_FRONT',
      'document:ID_BACK',
      'document:PROFESSIONAL_PROOF',
      'submit:TRADE_REGISTER',
    ]);
    expect(find.text('Demande en cours d’examen'), findsOneWidget);
    expect(find.text('Remplacer'), findsNothing);
  });

  testWidgets('A refused file is explained in French',
      (tester) async {
    final pro = FakeProRepository(
      application: testApplication(ApplicationStatus.draft, documents: []),
    );
    await _openApplication(tester, pro, transparentPng);
    pro.nextError = AppException.unknown('The PDF file is incomplete');
    await _tap(tester, find.byKey(const ValueKey(DocumentKind.idFront)));
    expect(find.textContaining('Fichier refusé.'), findsOneWidget);
    expect(find.textContaining('incomplete'), findsNothing);
  });

  testWidgets('A file that is too large is not sent', (tester) async {
    final pro = FakeProRepository(
      application: testApplication(ApplicationStatus.draft, documents: []),
    );
    await _openApplication(
      tester,
      pro,
      Uint8List(SemsarApplicationScreen.maxFileSize + 1),
    );
    await _tap(tester, find.byKey(const ValueKey(DocumentKind.idFront)));
    expect(find.textContaining('taille maximale de 5 Mo'), findsOneWidget);
    expect(pro.actions, isEmpty);
  });

  testWidgets('A pending application can be deleted, a PDF is not requested',
      (tester) async {
    final pro = FakeProRepository(
      application: testApplication(
        ApplicationStatus.pending,
        contentType: 'application/pdf',
      ),
    );
    await _openApp(tester, AppRoutes.semsarApplication,
        roles: ['USER'], pro: pro);
    await _tap(tester, find.text('Voir').first);
    expect(find.textContaining('version Web'), findsOneWidget);
    expect(pro.actions, isEmpty);

    // The message above the bar goes away by itself.
    await tester.pump(const Duration(seconds: 5));
    await _tap(tester, find.text('Supprimer la demande et les documents'));
    await _tap(tester, find.text('Supprimer'));
    expect(pro.actions, ['delete']);
    await tester.scrollUntilVisible(find.text('Commencer ma demande'), 200);
  });

  testWidgets('A refusal shows its reason and allows a new application',
      (tester) async {
    await _openApp(
      tester,
      AppRoutes.semsarApplication,
      roles: ['USER'],
      pro: FakeProRepository(
        application: testApplication(
          ApplicationStatus.refused,
          reason: 'Carte illisible',
        ),
      ),
    );
    expect(find.text('Motif : Carte illisible'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Faire une nouvelle demande'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text('Faire une nouvelle demande'));
    expect(find.text('Ajouter'), findsNWidgets(3));
  });

  testWidgets('An approval opens the professional space without signing in again',
      (tester) async {
    final pro = FakeProRepository();
    final auth = await _openApp(tester, AppRoutes.pro, roles: ['USER'], pro: pro);
    expect(find.text('Mon profil'), findsOneWidget);
    expect(find.text('Espace pro'), findsNothing);

    pro.application = testApplication(ApplicationStatus.approved);
    auth.profile = testProfile(roles: ['USER', 'SEMSAR']);
    await _goTo(tester, AppRoutes.semsarApplication);
    expect(find.text('Vous êtes un semsar vérifié'), findsOneWidget);
    await _tap(tester, find.text('Ouvrir mon espace pro'));
    expect(find.text('Annonces publiées : 4'), findsOneWidget);
  });

  testWidgets('An administrator reads the documents, refuses then withdraws',
      (tester) async {
    final pro = FakeProRepository(
      application: testApplication(ApplicationStatus.pending),
    );
    await _openApp(tester, AppRoutes.verifications, roles: ['ADMIN'], pro: pro);
    expect(find.text('Hicham Alaoui'), findsOneWidget);
    await _tap(tester, find.text('Carte d’identité, recto'));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await _tap(tester, find.text('Fermer'));
    expect(pro.actions, ['admin-read:ID_FRONT']);

    await _tap(tester, find.text('Refuser'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Refuser'));
    expect(find.text('Champ obligatoire'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Carte illisible');
    await _tap(tester, find.widgetWithText(FilledButton, 'Refuser'));
    expect(pro.actions.last, 'refuse:Carte illisible');
    expect(find.text('Aucune demande'), findsOneWidget);

    pro.application = testApplication(ApplicationStatus.approved);
    await _tap(tester, find.text('Approuvées'));
    await _tap(tester, find.text('Retirer la vérification'));
    await tester.enterText(find.byType(TextFormField), 'Activité cessée');
    await _tap(tester, find.text('Retirer'));
    expect(pro.actions.last, 'revoke:Activité cessée');
  });

  testWidgets('An administrator learns that a colleague was faster',
      (tester) async {
    final pro = FakeProRepository(
      application: testApplication(ApplicationStatus.pending),
    );
    await _openApp(tester, AppRoutes.verifications, roles: ['ADMIN'], pro: pro);
    pro.nextError = AppException.conflict();
    await _tap(tester, find.text('Approuver'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Approuver').last);
    expect(find.text('Cette demande a déjà été traitée.'), findsOneWidget);
  });

  testWidgets('Private screens are closed to other members', (tester) async {
    await _openApp(tester, AppRoutes.verifications, roles: ['USER', 'SEMSAR']);
    expect(find.text('Mon profil'), findsOneWidget);
    expect(find.text('Vérifications des semsars'), findsNothing);
  });

  testWidgets('Private screens are closed to visitors', (tester) async {
    final pro = FakeProRepository();
    await _openApp(tester, AppRoutes.semsarApplication, pro: pro);
    for (final location in [
      AppRoutes.semsarApplication,
      AppRoutes.verifications,
      AppRoutes.pro,
      AppRoutes.proProfile,
    ]) {
      await _goTo(tester, location);
      expect(
        GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path,
        AppRoutes.welcome,
      );
    }
    expect(pro.actions, isEmpty);
  });

  testWidgets('A semsar adds a prospect, moves it, then deletes it',
      (tester) async {
    final pro = FakeProRepository();
    await _openApp(tester, AppRoutes.pro, roles: ['SEMSAR'], pro: pro);
    expect(find.text('Aucun prospect à cette étape'), findsOneWidget);
    await _tap(tester, find.text('Prospect'));
    await _tap(tester, find.text('Enregistrer'));
    expect(find.text('Champ obligatoire'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Yassine');
    await _tap(tester, find.byType(DropdownButtonFormField<String?>).first);
    await _tap(tester, find.text('Appartement à Maârif').last);
    await _tap(tester, find.text('Enregistrer'));
    expect(pro.lastDraft!.name, 'Yassine');
    expect(pro.lastDraft!.listingId, 'listing-1');
    expect(find.text('Nouveau (1)'), findsOneWidget);

    await _tap(tester, find.byTooltip('Changer d’étape'));
    await _tap(tester, find.text('Visite').last);
    expect(pro.actions, contains('move:prospect-1:VISIT'));
    expect(find.text('Yassine'), findsNothing);
    await _tap(tester, find.text('Visite (1)'));
    expect(find.text('Yassine'), findsOneWidget);

    await _tap(tester, find.byTooltip('Supprimer'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(pro.prospects, isEmpty);
  });

  testWidgets('Editing a prospect keeps its other values', (tester) async {
    final pro = FakeProRepository(prospects: [_prospect()]);
    await _openApp(tester, AppRoutes.pro, roles: ['SEMSAR'], pro: pro);
    await _tap(tester, find.byTooltip('Modifier'));
    await tester.enterText(find.byType(TextFormField).at(1), '06 11 22 33 44');
    await _tap(tester, find.text('Enregistrer'));
    expect(pro.lastDraft!.phone, '06 11 22 33 44');
    expect(pro.lastDraft!.notes, 'Cherche un deux-pièces');
  });

  testWidgets('A failure of the prospects keeps its own message',
      (tester) async {
    final pro = FakeProRepository()..nextError = AppException.forbidden();
    await _openApp(tester, AppRoutes.pro, roles: ['SEMSAR'], pro: pro);
    expect(find.textContaining('Accès refusé'), findsOneWidget);
  });

  testWidgets('A semsar writes the public page', (tester) async {
    final pro = FakeProRepository();
    await _openApp(tester, AppRoutes.proProfile, roles: ['SEMSAR'], pro: pro);
    await _tap(tester, find.text('Enregistrer'));
    expect(find.text('Champ obligatoire'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'Dix ans de métier');
    await _tap(tester, find.text('Enregistrer'));
    expect(pro.actions, ['profile:Casablanca']);
    await _tap(tester, find.text('Voir ma page publique'));
    expect(find.text('Dix ans de métier'), findsOneWidget);
  });

  testWidgets('A visitor opens the page of a verified semsar from a listing',
      (tester) async {
    await _openApp(tester, AppRoutes.listing('listing-1'));
    await tester.scrollUntilVisible(
      find.text('Semsar vérifié : voir sa page'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text('Semsar vérifié : voir sa page'));
    expect(find.textContaining('Documents contrôlés le'), findsOneWidget);
    expect(find.textContaining('ne garantit ni les annonces'), findsOneWidget);
  });

  testWidgets('The page of a member who is not verified does not exist',
      (tester) async {
    await _openApp(
      tester,
      AppRoutes.semsar('someone'),
      pro: FakeProRepository()..isPublished = false,
    );
    expect(find.textContaining('n’existe plus'), findsOneWidget);
  });

  testWidgets('The notification of a decision opens the application',
      (tester) async {
    await _openApp(
      tester,
      AppRoutes.notifications,
      roles: ['USER'],
      pro: FakeProRepository(
        application: testApplication(
          ApplicationStatus.refused,
          reason: 'Carte illisible',
        ),
      ),
      notifications: FakeNotificationRepository(
        [testNotification(NotificationType.semsarRefused)],
      ),
    );
    await _tap(tester, find.textContaining('est refusée'));
    expect(find.text('Motif : Carte illisible'), findsOneWidget);
  });
}
