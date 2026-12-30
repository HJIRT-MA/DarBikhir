import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/community/models/community.dart';
import 'package:darbikhir_front/features/community/models/post.dart';
import 'package:darbikhir_front/features/community/presentation/post_form_screen.dart';
import 'package:darbikhir_front/features/listings/data/photo_picker.dart';
import 'package:darbikhir_front/features/moderation/models/report.dart';

import 'fakes.dart';

final _me = testProfile();

const _moderated = Community(
  slug: 'casablanca',
  kind: CommunityKind.city,
  name: 'Casablanca',
  description: 'Vivre à Casablanca',
  isJoined: true,
  canModerate: true,
);

final _photo = PickedPhoto(
  name: 'rue.png',
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
);

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app({
  required FakeCommunityRepository community,
  FakeModerationRepository? moderation,
  FakeListingRepository? listings,
  UserProfile? profile,
}) =>
    DarBikhirApp(
      authController:
          AuthController(repository: FakeAuthRepository(profile: profile)),
      listingRepository: listings ?? FakeListingRepository(),
      communityRepository: community,
      moderationRepository: moderation ?? FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      aiRepository: FakeAiRepository(),
      assistantRepository: FakeAssistantRepository(),
      exploreSources: fakeExploreSources(),
    );

Future<void> _openApp(
  WidgetTester tester, {
  required FakeCommunityRepository community,
  FakeModerationRepository? moderation,
  FakeListingRepository? listings,
  UserProfile? profile,
  required String route,
}) async {
  _usePhone(tester);
  await tester.pumpWidget(
    _app(
      community: community,
      moderation: moderation,
      listings: listings,
      profile: profile,
    ),
  );
  await tester.pumpAndSettle();
  await _goTo(tester, route);
}

Future<void> _goTo(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).last)).go(route);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Comment _comment(
  String id, {
  bool isRemoved = false,
  List<Comment> replies = const [],
}) =>
    Comment(
      id: id,
      authorId: isRemoved ? null : 'someone-else',
      authorName: isRemoved ? '' : 'Youssef Alami',
      body: isRemoved ? '' : 'Texte $id',
      isRemoved: isRemoved,
      createdAt: DateTime(2027, 1, 20),
      replies: replies,
    );

void main() {
  testWidgets('A visitor browses, but joining asks to sign in',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(tester, community: community, route: AppRoutes.community);
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);

    await _tap(tester, find.text('Accueil'));
    expect(find.text('Se connecter'), findsOneWidget);

    await _tap(tester, find.text('Communautés'));
    await _tap(tester, find.text('Rejoindre').first);
    expect(
      find.text('Connectez-vous pour rejoindre une communauté.'),
      findsOneWidget,
    );
    expect(community.actions, isEmpty);
  });

  for (final (route, expected) in [
    (AppRoutes.post('post-1'), 'Je cherche un quartier calme.'),
    (AppRoutes.savedPosts, 'Créer un compte'),
  ]) {
    testWidgets('A visitor who starts the app from the link $route',
        (WidgetTester tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      _usePhone(tester);
      await tester.pumpWidget(
        _app(community: FakeCommunityRepository(posts: [testPost()])),
      );
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
    });
  }

  testWidgets('A visitor cannot open the member pages from a link',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository();
    await _openApp(tester, community: community, route: AppRoutes.about);
    for (final route in [
      AppRoutes.newCommunity,
      AppRoutes.newPostAnywhere,
      AppRoutes.savedPosts,
      AppRoutes.blockedMembers,
      AppRoutes.editCommunity('casablanca'),
      AppRoutes.moderateCommunity('casablanca'),
    ]) {
      await _goTo(tester, route);
      expect(find.text('Créer un compte'), findsOneWidget, reason: route);
    }
  });

  testWidgets('A member joins a community and finds its posts at home',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.community,
    );
    expect(find.text('Votre fil est vide'), findsOneWidget);

    await _tap(tester, find.text('Voir les communautés'));
    await _tap(tester, find.text('Rejoindre').first);
    expect(community.actions, ['casablanca:JOIN']);
    expect(find.text('Quitter'), findsOneWidget);

    await _tap(tester, find.text('Accueil'));
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);
  });

  testWidgets('A list that fails to load can be tried again',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()])
      ..nextError = AppException.network();
    await _openApp(
      tester,
      community: community,
      route: AppRoutes.communityPosts('casablanca'),
    );
    expect(find.textContaining('connecter au réseau'), findsOneWidget);
    await _tap(tester, find.text('Réessayer'));
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);
  });

  testWidgets('A post shows its tag, its listing and its link before opening it',
      (WidgetTester tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final community = FakeCommunityRepository(
      posts: [
        testPost(
          tag: PostTag.warning,
          isPinned: true,
          linkUrl: 'https://example.com/long/chemin',
          listing: const AttachedListing(
            id: 'listing-1',
            title: 'Studio meublé',
            place: 'Maârif, Casablanca',
            priceLabel: '3 000 DH / mois',
          ),
        ),
      ],
    );
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    expect(find.text('Alerte'), findsOneWidget);
    expect(find.text('Épinglé'), findsOneWidget);
    expect(find.text('Studio meublé'), findsOneWidget);

    await _tap(tester, find.text('example.com'));
    expect(find.text('https://example.com/long/chemin'), findsOneWidget);
    await _tap(tester, find.text('Copier le lien'));
    expect(copied, 'https://example.com/long/chemin');

    await _tap(tester, find.byTooltip('Copier le lien'));
    expect(copied, endsWith('/#/posts/post-1'));

    await _tap(tester, find.byTooltip('Enregistrer'));
    await _goTo(tester, AppRoutes.savedPosts);
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);
    await _tap(tester, find.byTooltip('Ne plus enregistrer'));
    expect(community.posts.single.isSaved, isFalse);
  });

  testWidgets('A deep thread folds, and a removed comment keeps its replies',
      (WidgetTester tester) async {
    Comment branch(int depth) => _comment(
          'n$depth',
          isRemoved: depth == 1,
          replies: depth == 10 ? const [] : [branch(depth + 1)],
        );
    await _openApp(
      tester,
      community: FakeCommunityRepository(
        posts: [testPost()],
        comments: [branch(0)],
      ),
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    expect(find.text('Ce commentaire n’est plus disponible.'), findsOneWidget);
    // The last level cannot be answered, nor the removed one.
    expect(find.text('Répondre'), findsNWidgets(9));

    await _tap(tester, find.textContaining('Ce commentaire n’est plus'));
    expect(find.text('Texte n2'), findsNothing);
    expect(find.textContaining('9 réponses'), findsOneWidget);
    await _tap(tester, find.textContaining('9 réponses'));
    expect(find.text('Texte n2'), findsOneWidget);
  });

  testWidgets('An ordinary member has no moderator action',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(
      posts: [testPost()],
      comments: [_comment('c1')],
    );
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    await _tap(tester, find.byTooltip('Plus d’actions'));
    expect(find.text('Bloquer ce membre'), findsOneWidget);
    expect(find.text('Épingler'), findsNothing);
    expect(find.text('Retirer (modération)'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await _tap(tester, find.byTooltip('Actions sur le commentaire'));
    expect(find.text('Exclure de la communauté'), findsNothing);
    await tester.tapAt(const Offset(5, 5));

    await _goTo(tester, AppRoutes.communityPosts('casablanca'));
    expect(find.byTooltip('Modérer la communauté'), findsNothing);
    await _goTo(tester, AppRoutes.editCommunity('casablanca'));
    expect(find.textContaining('Seuls les modérateurs'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
  });

  testWidgets('A moderator pins, closes and removes',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(
      posts: [testPost(canModerate: true)],
      comments: [_comment('c1')],
      community: _moderated,
    );
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    final menu = find.byTooltip('Plus d’actions');
    await _tap(tester, menu);
    await _tap(tester, find.text('Épingler'));
    await _tap(tester, menu);
    await _tap(tester, find.text('Fermer les commentaires'));

    await _tap(tester, find.byTooltip('Actions sur le commentaire'));
    await _tap(tester, find.text('Retirer (modération)'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Retirer'));
    expect(find.text('Champ obligatoire'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Insultes');
    await _tap(tester, find.widgetWithText(FilledButton, 'Retirer'));

    community.nextError = AppException.unknown(
      'A community cannot have more than 3 pinned posts',
    );
    await _tap(tester, menu);
    await _tap(tester, find.text('Épingler'));
    expect(
      find.text('Une communauté a au maximum 3 publications épinglées.'),
      findsOneWidget,
    );

    await _tap(tester, menu);
    await _tap(tester, find.text('Retirer (modération)'));
    await tester.enterText(find.byType(TextField).last, 'Hors sujet');
    await _tap(tester, find.widgetWithText(FilledButton, 'Retirer'));
    expect(community.actions, [
      'post-1:PIN',
      'post-1:LOCK',
      'c1:REMOVE:Insultes',
      'post-1:REMOVE:Hors sujet',
    ]);
    expect(find.text('Communautés'), findsOneWidget);
  });

  testWidgets('Nobody can comment a closed post', (WidgetTester tester) async {
    await _openApp(
      tester,
      community: FakeCommunityRepository(
        posts: [testPost(isLocked: true)],
        comments: [_comment('c1')],
      ),
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    expect(find.textContaining('ont fermé les commentaires'), findsOneWidget);
    expect(find.byTooltip('Envoyer'), findsNothing);
    expect(find.text('Répondre'), findsNothing);
  });

  testWidgets('A moderator settles reports, names and bans members',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(community: _moderated);
    final moderation = FakeModerationRepository([
      Report(
        id: 'r1',
        targetType: ReportTargetType.comment,
        targetId: 'c1',
        targetTitle: 'Titre',
        targetText: 'Texte signalé',
        targetAuthorName: 'Youssef Alami',
        reason: ReportReason.offensive,
        createdAt: DateTime(2027, 1, 20),
      ),
    ]);
    await _openApp(
      tester,
      community: community,
      moderation: moderation,
      profile: _me,
      route: AppRoutes.communityPosts('casablanca'),
    );
    await _tap(tester, find.byTooltip('Modérer la communauté'));
    expect(moderation.openedCommunities, contains('casablanca'));
    expect(find.textContaining('Signalé le'), findsOneWidget);
    await _tap(tester, find.text('Masquer'));
    await tester.enterText(find.byType(TextField), 'Insultes');
    await _tap(tester, find.widgetWithText(FilledButton, 'Masquer').last);
    expect(moderation.decisions, ['r1:HIDE:Insultes']);

    await _tap(tester, find.text('Retirés'));
    expect(find.text('Commentaires'), findsOneWidget);
    expect(find.text('Annonces'), findsNothing);

    await _tap(tester, find.text('Membres'));
    await _tap(tester, find.byTooltip('Actions sur Youssef Alami'));
    await _tap(tester, find.text('Nommer modérateur'));
    await _tap(tester, find.byTooltip('Actions sur Youssef Alami'));
    await _tap(tester, find.text('Exclure'));
    await tester.enterText(find.byType(TextField), 'Insultes répétées');
    await _tap(tester, find.widgetWithText(FilledButton, 'Exclure'));
    expect(find.text('Aucun membre'), findsOneWidget);

    await _tap(tester, find.text('Exclus'));
    expect(find.textContaining('Insultes répétées'), findsOneWidget);
    await _tap(tester, find.text('Annuler'));
    expect(find.text('Aucun membre exclu'), findsOneWidget);
    expect(community.actions, [
      'casablanca:m1:PROMOTE',
      'casablanca:m1:BAN:Insultes répétées',
      'casablanca:m1:UNBAN',
    ]);
  });

  testWidgets('A banned member reads but cannot write',
      (WidgetTester tester) async {
    await _openApp(
      tester,
      community: FakeCommunityRepository(
        posts: [testPost()],
        community: const Community(
          slug: 'casablanca',
          kind: CommunityKind.city,
          name: 'Casablanca',
          description: 'Vivre à Casablanca',
          isBanned: true,
        ),
      ),
      profile: _me,
      route: AppRoutes.communityPosts('casablanca'),
    );
    expect(find.textContaining('Vous êtes exclu'), findsOneWidget);
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);
    expect(find.text('Publier'), findsNothing);
  });

  testWidgets('A member creates a community after seeing the close ones',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository();
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.newCommunity,
    );
    await _tap(tester, find.text('Créer'));
    expect(find.text('3 caractères au minimum'), findsOneWidget);
    expect(find.text('10 caractères au minimum'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Nom'), 'Casa');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Bons plans du quartier',
    );
    await _tap(tester, find.text('Créer'));
    expect(find.textContaining('Casablanca'), findsOneWidget);
    await _tap(tester, find.text('Annuler'));
    expect(community.communities, hasLength(2));

    community.communities.removeWhere((c) => c.slug == 'casablanca');
    await _tap(tester, find.text('Créer'));
    expect(community.communities.last.name, 'Casa');
    expect(find.text('Bons plans du quartier'), findsOneWidget);
  });

  testWidgets('A photo that fails is sent again without a second post',
      (WidgetTester tester) async {
    _usePhone(tester);
    final community = FakeCommunityRepository()
      ..nextUploadError = AppException.network();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => PostFormScreen.create(
            slug: 'casablanca',
            repository: community,
            listingRepository: FakeListingRepository(),
            pickPhotos: () async => [_photo],
          ),
        ),
        GoRoute(
          path: '/posts/:id',
          builder: (_, _) => const Scaffold(body: Text('En ligne')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await _tap(tester, find.text('Alerte'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titre'),
      'Fausse annonce',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Votre message'),
      'Ne payez rien avant la visite.',
    );
    final link = find.widgetWithText(TextFormField, 'Lien (facultatif)');
    await tester.enterText(link, 'pas un lien');
    await _tap(tester, find.text('Ajouter des photos'));
    await _tap(tester, find.text('Publier'));
    expect(find.text('Adresse de site invalide'), findsOneWidget);
    expect(community.posts, isEmpty);

    await tester.enterText(link, 'example.com');
    await _tap(tester, find.text('Publier'));
    expect(find.textContaining('est en ligne, mais'), findsOneWidget);

    await _tap(tester, find.text('Publier'));
    expect(find.text('En ligne'), findsOneWidget);
    expect(community.posts, hasLength(1));
    expect(community.uploads, ['created:rue.png']);
    expect(community.lastDraft!.toJson(), {
      'title': 'Fausse annonce',
      'body': 'Ne payez rien avant la visite.',
      'tag': 'WARNING',
      'linkUrl': 'https://example.com',
      'listingId': null,
    });
  });

  testWidgets('A member talks about a listing in a chosen community',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository();
    await _openApp(
      tester,
      community: community,
      listings: FakeListingRepository([testListing()]),
      profile: _me,
      route: AppRoutes.listing('listing-1'),
    );
    await _tap(tester, find.byTooltip('En parler dans la communauté'));
    expect(find.text('Appartement à Maârif'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Titre'),
      'Votre avis ?',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Votre message'),
      'Le prix est-il correct ?',
    );
    await _tap(tester, find.text('Publier'));
    expect(find.text('Choisissez une communauté'), findsOneWidget);

    await _tap(tester, find.byType(DropdownButtonFormField<String>));
    await _tap(tester, find.text('Casablanca').last);
    await _tap(tester, find.text('Publier'));
    expect(community.lastDraft!.listingId, 'listing-1');
  });

  testWidgets('A member blocks another one, then changes their mind',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(
      tester,
      community: community,
      profile: _me,
      route: AppRoutes.post('post-1'),
    );
    await _tap(tester, find.textContaining('Salma Idrissi'));
    expect(find.textContaining('Karma : 42'), findsOneWidget);
    await _tap(tester, find.text('Bloquer'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Bloquer'));
    expect(find.text('Débloquer'), findsOneWidget);

    await _goTo(tester, AppRoutes.blockedMembers);
    await _tap(tester, find.text('Débloquer'));
    expect(find.text('Aucun membre bloqué'), findsOneWidget);
    expect(community.actions, ['someone-else:BLOCK', 'someone-else:UNBLOCK']);

    await _goTo(tester, AppRoutes.member(_me.id));
    expect(find.text('Bloquer'), findsNothing);
  });

  testWidgets('The search looks in the posts and in the communities',
      (WidgetTester tester) async {
    final community = FakeCommunityRepository(posts: [testPost()]);
    await _openApp(
      tester,
      community: community,
      route: AppRoutes.communitySearch,
    );
    expect(find.text('Que cherchez-vous ?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'arnaque');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(community.searches, ['arnaque']);
    expect(find.text('Quel quartier choisir ?'), findsOneWidget);

    await _tap(tester, find.text('Communautés'));
    expect(find.text('Arnaques'), findsOneWidget);
    expect(find.text('Casablanca'), findsNothing);
  });
}
