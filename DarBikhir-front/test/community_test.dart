import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/community/models/post.dart';
import 'package:darbikhir_front/features/moderation/models/hidden_content.dart';
import 'package:darbikhir_front/features/moderation/models/report.dart';

import 'fakes.dart';

Future<void> _openApp(
  WidgetTester tester, {
  FakeCommunityRepository? community,
  FakeModerationRepository? moderation,
  UserProfile? profile,
}) async {
  // The size of a small phone, where an overflow would fail the test.
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    DarBikhirApp(
      authController:
          AuthController(repository: FakeAuthRepository(profile: profile)),
      listingRepository: FakeListingRepository(),
      communityRepository: community ?? FakeCommunityRepository(),
      moderationRepository: moderation ?? FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      aiRepository: FakeAiRepository(),
      assistantRepository: FakeAssistantRepository(),
      exploreSources: fakeExploreSources(),
    ),
  );
  await tester.pumpAndSettle();
  if (profile == null) {
    await _tapVisible(tester, find.text('Continuer en tant que visiteur'));
  }
  // The navigation bar is on the list, not on the map.
  await _tapVisible(tester, find.byTooltip('Voir en liste'));
}

Future<void> _openCommunity(WidgetTester tester) async {
  await _tapVisible(tester, find.text('Communauté'));
  await _tapVisible(tester, find.text('Communautés'));
  await _tapVisible(tester, find.text('Casablanca'));
}

Future<void> _openPost(WidgetTester tester) async {
  await _openCommunity(tester);
  await _tapVisible(tester, find.text('Quel quartier choisir ?'));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _goTo(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).last)).go(location);
  await tester.pumpAndSettle();
}

Comment _comment({
  String id = 'comment-1',
  String authorId = 'someone-else',
  String body = 'Essayez Maârif.',
}) =>
    Comment(
      id: id,
      authorId: authorId,
      authorName: 'Youssef Alami',
      body: body,
      createdAt: DateTime(2027, 1, 20),
    );

HiddenContent _hidden(
  ReportTargetType type,
  String id, {
  bool isAutomatic = false,
}) =>
    HiddenContent(
      type: type,
      id: id,
      title: 'Titre masqué $id',
      text: 'Texte masqué',
      authorName: 'Youssef Alami',
      hiddenReason: 'Arnaque',
      hiddenAt: DateTime(2027, 1, 20),
      isAutomatic: isAutomatic,
    );

Report _report({
  String id = 'r1',
  String targetId = 'post-1',
  bool isTargetHidden = false,
}) =>
    Report(
      id: id,
      targetType: ReportTargetType.post,
      targetId: targetId,
      targetTitle: 'Titre signalé $targetId',
      targetText: 'Texte signalé',
      targetAuthorName: 'Youssef Alami',
      isTargetHidden: isTargetHidden,
      reason: ReportReason.fraud,
      reporterName: 'Salma Idrissi',
      createdAt: DateTime(2027, 1, 20),
    );

final _me = testProfile();
final _admin = testProfile(roles: ['USER', 'ADMIN']);

void main() {
  testWidgets('A visitor reads a post but must sign in to take part',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(
      posts: [testPost()],
      comments: [_comment()],
    );
    final moderation = FakeModerationRepository();
    await _openApp(tester, community: community, moderation: moderation);
    await _openCommunity(tester);

    await _tapVisible(tester, find.text('Publier'));
    expect(find.text('Connectez-vous pour publier.'), findsOneWidget);

    await _tapVisible(tester, find.text('Quel quartier choisir ?'));
    expect(find.text('Essayez Maârif.'), findsOneWidget);
    expect(find.text('Se connecter pour commenter'), findsOneWidget);
    expect(find.byTooltip('Envoyer'), findsNothing);

    await _tapVisible(tester, find.byTooltip('Voter pour').first);
    expect(find.text('Connectez-vous pour voter.'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('Signaler la publication'));
    expect(
      find.text('Connectez-vous pour signaler un contenu.'),
      findsOneWidget,
    );
    expect(community.votes, isEmpty);
    expect(moderation.sentReports, isEmpty);
  });

  testWidgets('A visitor who opens the editor from a link is sent to sign in',
      (WidgetTester tester) async {
    await _openApp(tester);

    await _goTo(tester, AppRoutes.newPost('casablanca'));
    expect(find.text('Nouvelle publication'), findsNothing);
    expect(find.text('Créer un compte'), findsOneWidget);

    await _goTo(tester, AppRoutes.editPost('post-1'));
    expect(find.text('Modifier la publication'), findsNothing);
  });

  testWidgets('A member sorts the posts and publishes one',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository();
    await _openApp(tester, community: community, profile: _me);
    await _openCommunity(tester);
    expect(find.text('Aucune publication pour le moment'), findsOneWidget);

    await _tapVisible(tester, find.text('Mieux notés'));
    expect(community.postSorts.last, PostSort.top);
    await _tapVisible(tester, find.text('Semaine'));
    expect(community.periods.last, TopPeriod.week);
    await _tapVisible(tester, find.widgetWithText(FilterChip, 'Alerte'));
    expect(community.tags.last, PostTag.warning);

    await _tapVisible(tester, find.text('Publier'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Titre'), 'Abc');
    await _tapVisible(tester, find.text('Publier'));
    expect(find.text('5 caractères au minimum'), findsOneWidget);
    expect(find.text('Champ obligatoire'), findsOneWidget);
    expect(community.posts, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titre'),
      'Caution trop élevée',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Votre message'),
      'Est-ce normal ?',
    );
    community.nextError = AppException.tooManyRequests();
    await _tapVisible(tester, find.text('Publier'));
    expect(find.textContaining('trop d’actions'), findsOneWidget);

    await _tapVisible(tester, find.text('Publier'));
    expect(community.posts.single.body, 'Est-ce normal ?');
    expect(find.text('Caution trop élevée'), findsOneWidget);
  });

  testWidgets('A member votes, changes and cancels the vote',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(tester, community: community, profile: _me);
    await _openPost(tester);

    await _tapVisible(tester, find.byTooltip('Voter pour'));
    expect(find.text('4'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('Voter contre'));
    expect(find.text('2'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('Annuler mon vote'));
    expect(find.text('3'), findsOneWidget);
    expect(community.votes, ['post-1:1', 'post-1:-1', 'post-1:0']);
  });

  testWidgets('A member comments, replies, edits and deletes',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(
      posts: [testPost()],
      comments: [_comment()],
    );
    await _openApp(tester, community: community, profile: _me);
    await _openPost(tester);

    await _tapVisible(tester, find.text('Répondre'));
    expect(find.text('Réponse à Youssef Alami'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Merci du conseil');
    await _tapVisible(tester, find.byTooltip('Envoyer'));
    expect(community.comments.single.replies.single.body, 'Merci du conseil');
    expect(find.text('Réponse à Youssef Alami'), findsNothing);
    // A reply can be answered too.
    await _tapVisible(tester, find.text('Répondre').last);
    await tester.enterText(find.byType(TextField), 'Encore merci');
    await _tapVisible(tester, find.byTooltip('Envoyer'));
    expect(
      community.comments.single.replies.single.replies.single.body,
      'Encore merci',
    );

    await tester.enterText(find.byType(TextField), 'Autre question');
    await _tapVisible(tester, find.byTooltip('Envoyer'));
    expect(community.comments, hasLength(2));

    final menu = find.byTooltip('Actions sur le commentaire').last;
    await _tapVisible(tester, menu);
    expect(find.text('Signaler'), findsNothing);
    await _tapVisible(tester, find.text('Modifier'));
    await tester.enterText(find.byType(TextField).last, 'Question corrigée');
    await _tapVisible(tester, find.text('Enregistrer'));
    expect(find.text('Question corrigée'), findsOneWidget);

    await _tapVisible(tester, menu);
    await _tapVisible(tester, find.text('Supprimer'));
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(community.comments, hasLength(1));
  });

  testWidgets('A comment that was refused stays in the text field',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(tester, community: community, profile: _me);
    await _openPost(tester);

    community.nextError = AppException.tooManyRequests();
    await tester.enterText(find.byType(TextField), 'Mon commentaire');
    await _tapVisible(tester, find.byTooltip('Envoyer'));

    expect(find.textContaining('trop d’actions'), findsOneWidget);
    expect(find.text('Mon commentaire'), findsOneWidget);
    expect(community.comments, isEmpty);
  });

  testWidgets('An author edits and deletes a post without voting on it',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost(authorId: _me.id)]);
    await _openApp(tester, community: community, profile: _me);
    await _openPost(tester);
    expect(find.byTooltip('Voter pour'), findsNothing);
    expect(find.byTooltip('Signaler la publication'), findsNothing);

    await _tapVisible(tester, find.byTooltip('Modifier la publication'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titre'),
      'Quartier calme ?',
    );
    await _tapVisible(tester, find.text('Enregistrer'));
    expect(find.text('Quartier calme ?'), findsOneWidget);

    await _tapVisible(tester, find.byTooltip('Supprimer la publication'));
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(community.posts, isEmpty);
    expect(find.text('Aucune publication pour le moment'), findsOneWidget);
  });

  testWidgets('An author sees why a post is hidden and can only delete it',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(
      posts: [
        testPost(authorId: _me.id, isHidden: true, hiddenReason: 'Publicité'),
      ],
    );
    await _openApp(tester, community: community, profile: _me);
    await _openPost(tester);

    expect(find.textContaining('Motif : Publicité'), findsOneWidget);
    expect(find.byTooltip('Modifier la publication'), findsNothing);
    expect(find.byTooltip('Envoyer'), findsNothing);
    expect(find.byTooltip('Supprimer la publication'), findsOneWidget);
  });

  testWidgets('A report needs a reason and is refused the second time',
      (WidgetTester tester) async {
    final moderation = FakeModerationRepository();
    await _openApp(
      tester,
      community: FakeCommunityRepository(posts: [testPost()]),
      moderation: moderation,
      profile: _me,
    );
    await _openPost(tester);

    await _tapVisible(tester, find.byTooltip('Signaler la publication'));
    await _tapVisible(tester, find.text('Envoyer'));
    expect(find.text('Choisissez une raison.'), findsOneWidget);

    await _tapVisible(tester, find.text('Autre raison'));
    await _tapVisible(tester, find.text('Envoyer'));
    expect(find.text('Précisez la raison du signalement.'), findsOneWidget);
    expect(moderation.sentReports, isEmpty);

    await tester.enterText(find.byType(TextField).last, 'Hors sujet');
    await _tapVisible(tester, find.text('Envoyer'));
    expect(moderation.sentReports, ['POST:post-1:OTHER:Hors sujet']);

    moderation.nextError = AppException.conflict();
    await _tapVisible(tester, find.byTooltip('Signaler la publication'));
    await _tapVisible(tester, find.text('Publicité ou spam'));
    await _tapVisible(tester, find.text('Envoyer'));
    expect(find.text('Vous avez déjà signalé ce contenu.'), findsOneWidget);
  });

  testWidgets('The moderation screen is closed to other members',
      (WidgetTester tester) async {
    final moderation = FakeModerationRepository([_report()]);
    await _openApp(tester, moderation: moderation, profile: _me);
    expect(find.text('Modération'), findsNothing);

    await _goTo(tester, AppRoutes.moderation);
    expect(find.text('Titre signalé post-1'), findsNothing);
    expect(find.text('Mon profil'), findsOneWidget);
  });

  testWidgets('An administrator hides a content with a written reason',
      (WidgetTester tester) async {
    final moderation = FakeModerationRepository([
      _report(),
      _report(id: 'r2'),
      _report(id: 'r3', targetId: 'post-2'),
    ]);
    await _openApp(tester, moderation: moderation, profile: _admin);
    await _goTo(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Modération'));
    expect(find.text('Titre signalé post-1'), findsWidgets);

    await _tapVisible(tester, find.text('Masquer').first);
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Masquer').last);
    expect(find.text('Champ obligatoire'), findsOneWidget);
    expect(moderation.decisions, isEmpty);

    await tester.enterText(find.byType(TextField), 'Fausse annonce');
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Masquer').last);
    expect(moderation.decisions, ['r1:HIDE:Fausse annonce']);
    // Both reports about the first post are settled.
    expect(find.text('Titre signalé post-1'), findsNothing);
    expect(find.text('Titre signalé post-2'), findsOneWidget);

    moderation.nextError = AppException.conflict();
    await _tapVisible(tester, find.text('Classer sans suite'));
    await tester.enterText(find.byType(TextField), 'Rien à signaler');
    await _tapVisible(tester, find.text('Classer'));
    expect(find.text('Ce signalement a déjà été traité.'), findsOneWidget);
    expect(find.text('Aucun signalement en attente'), findsOneWidget);
  });

  testWidgets('An administrator sees that a post was hidden automatically',
      (WidgetTester tester) async {
    final moderation = FakeModerationRepository([_report(isTargetHidden: true)]);
    await _openApp(tester, moderation: moderation, profile: _admin);
    await _goTo(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Modération'));

    expect(find.textContaining('Masqué automatiquement'), findsOneWidget);
    expect(find.text('Voir le contenu'), findsNothing);

    await _tapVisible(tester, find.text('Classer sans suite'));
    expect(find.text('Le contenu sera de nouveau visible.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Campagne abusive');
    await _tapVisible(tester, find.text('Classer'));
    expect(moderation.decisions, ['r1:DISMISS:Campagne abusive']);
  });

  testWidgets('An administrator restores hidden contents',
      (WidgetTester tester) async {
    final moderation = FakeModerationRepository(const [], [
      _hidden(ReportTargetType.post, 'post-1', isAutomatic: true),
      _hidden(ReportTargetType.listing, 'listing-1'),
    ]);
    await _openApp(tester, moderation: moderation, profile: _admin);
    await _goTo(tester, AppRoutes.profile);
    await _tapVisible(tester, find.text('Modération'));
    await _tapVisible(tester, find.text('Masqués'));
    expect(find.text('Titre masqué post-1'), findsOneWidget);
    expect(find.text('Titre masqué listing-1'), findsNothing);
    expect(find.textContaining('Masqué automatiquement le'), findsOneWidget);

    await _tapVisible(tester, find.text('Rétablir'));
    await _tapVisible(tester, find.text('Annuler'));
    expect(moderation.decisions, isEmpty);

    await _tapVisible(tester, find.text('Rétablir'));
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Rétablir').last);
    expect(moderation.decisions, ['POST:post-1:RESTORE']);
    expect(find.text('Contenu rétabli.'), findsOneWidget);
    expect(find.text('Aucun contenu masqué'), findsOneWidget);

    moderation.nextError = AppException.conflict();
    await _tapVisible(tester, find.text('Annonces'));
    await _tapVisible(tester, find.text('Rétablir'));
    await _tapVisible(tester, find.widgetWithText(FilledButton, 'Rétablir').last);
    expect(find.text('Ce contenu a déjà été rétabli.'), findsOneWidget);
  });
}
