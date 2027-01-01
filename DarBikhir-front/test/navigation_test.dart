import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/app_navigation_bar.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/app/theme.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';
import 'package:darbikhir_front/features/community/models/post.dart';
import 'package:darbikhir_front/features/community/presentation/widgets/post_parts.dart';
import 'package:darbikhir_front/features/dar_ai/models/dar_ai.dart';
import 'package:darbikhir_front/features/explore/presentation/explore_theme.dart';
import 'package:darbikhir_front/features/explore/presentation/widgets/explore_drawer.dart';

import 'fakes.dart';

const _small = Size(320, 568);
const _large = Size(430, 932);

final _bar = find.byType(AppNavigationBar);
final _barSurface =
    find.descendant(of: _bar, matching: find.byType(Material)).first;

void main() {
  late FakeListingRepository listings;
  late FakeDarAiRepository darAi;
  late FakeCommunityRepository community;

  setUp(() {
    listings = FakeListingRepository([
      for (var i = 0; i < 12; i++)
        testListing(id: 'listing-$i', title: 'Logement $i'),
    ]);
    darAi = FakeDarAiRepository();
  });

  Future<GoRouter> open(
    WidgetTester tester, {
    UserProfile? profile,
    Size size = _small,
    double gestureLine = 0,
    double textScale = 1,
    List<Post>? posts,
  }) async {
    community = FakeCommunityRepository(posts: posts ?? [testPost()]);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(top: 24, bottom: gestureLine);
    tester.view.viewPadding = FakeViewPadding(top: 24, bottom: gestureLine);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      DarBikhirApp(
        authController: AuthController(
            repository: FakeAuthRepository(profile: profile)
              ..member = testProfile()),
        listingRepository: listings,
        communityRepository: community,
        moderationRepository: FakeModerationRepository(),
        dealRepository: FakeDealRepository(),
        notificationRepository: FakeNotificationRepository(),
        proRepository: FakeProRepository(),
        darAiRepository: darAi,
        exploreSources: fakeExploreSources(
          repository: FakeExploreRepository(
            primary: [
              for (var i = 0; i < 9; i++)
                testPin(id: 'pin-$i', title: 'Offre $i'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return GoRouter.of(tester.element(find.byType(Scaffold).first));
  }

  Future<void> go(WidgetTester tester, GoRouter router, String route) async {
    router.go(route);
    await tester.pumpAndSettle();
  }

  Future<bool> goBack(WidgetTester tester) async {
    final isHandled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    return isHandled;
  }

  for (final (name, size, gestureLine) in [
    ('small phone', _small, 0.0),
    ('large phone with a gesture line', _large, 34.0),
  ]) {
    testWidgets('the bar is on every page and covers nothing: $name',
        (tester) async {
      final router = await open(
        tester,
        profile: testProfile(roles: ['USER', 'OWNER', 'SEMSAR', 'ADMIN']),
        size: size,
        gestureLine: gestureLine,
        textScale: 1.3,
      );
      for (final route in [
        AppRoutes.listings,
        AppRoutes.listing('listing-1'),
        AppRoutes.semsar('semsar-1'),
        AppRoutes.community,
        AppRoutes.communityPosts('casablanca'),
        AppRoutes.newCommunity,
        AppRoutes.newPostAnywhere,
        AppRoutes.communitySearch,
        AppRoutes.savedPosts,
        AppRoutes.blockedMembers,
        AppRoutes.moderateCommunity('casablanca'),
        AppRoutes.post('post-1'),
        AppRoutes.member('member-1'),
        AppRoutes.darAi,
        AppRoutes.messages,
        AppRoutes.profile,
        AppRoutes.publicProfile,
        AppRoutes.session,
        AppRoutes.notifications,
        AppRoutes.favorites,
        AppRoutes.myListings,
        AppRoutes.newListing,
        AppRoutes.semsarApplication,
        AppRoutes.pro,
        AppRoutes.proProfile,
        AppRoutes.moderation,
        AppRoutes.verifications,
      ]) {
        await go(tester, router, route);
        expect(tester.takeException(), isNull, reason: route);
        expect(_bar, findsOneWidget, reason: route);
        final top = tester.getRect(_barSurface).top;
        expect(
          tester.getRect(_barSurface).bottom,
          lessThanOrEqualTo(size.height - gestureLine),
          reason: route,
        );
        for (final type in [Scrollable, TextField, FloatingActionButton]) {
          for (final element in find.byType(type).evaluate()) {
            if (type == Scrollable &&
                (element.widget as Scrollable).axis == Axis.horizontal) {
              continue;
            }
            // Further down in a page, it is cut by its scrolling area, which ends above the bar.
            if (Scrollable.maybeOf(element) != null) continue;
            final box = element.renderObject! as RenderBox;
            final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
            expect(bottom, lessThanOrEqualTo(top), reason: '$route: $type');
          }
        }
      }
    });

    testWidgets('the last offer of the map sheet is above the bar: $name',
        (tester) async {
      await open(
        tester,
        profile: testProfile(),
        size: size,
        gestureLine: gestureLine,
      );
      final top = tester.getRect(_barSurface).top;
      expect(
        tester.getRect(find.byType(CustomScrollView)).bottom,
        lessThanOrEqualTo(top),
      );
      // The banner and the position button follow the sheet.
      expect(
        tester.getRect(find.byTooltip('Revenir à ma position')).bottom,
        lessThan(top),
      );
      expect(
        tester.getRect(find.text('Où et pour combien ?')).bottom,
        lessThan(top),
      );
      await tester.tap(find.bySemanticsLabel('Agrandir ou réduire le panneau'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Offre 8'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Offre 8')).bottom, lessThan(top));
    });
  }

  testWidgets('the bar leaves the screen to the keyboard, then comes back',
      (tester) async {
    final router = await open(tester, profile: testProfile(), size: _large);
    await go(tester, router, AppRoutes.darAi);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(_bar, findsNothing);
    final field = tester.getRect(find.byType(TextField).last);
    expect(field.bottom, lessThanOrEqualTo(_large.height - 300));
    // Next to the keyboard, without an empty space.
    expect(field.bottom, greaterThan(_large.height - 300 - 40));

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(_bar, findsOneWidget);
  });

  testWidgets('there is no bar to sign in, nor over a photo', (tester) async {
    final router = await open(
      tester,
      posts: [
        testPost(images: [const PostImage(id: 'image-1', url: '/image-1')]),
      ],
    );
    expect(find.text('Continuer en tant que visiteur'), findsOneWidget);
    expect(_bar, findsNothing);
    await go(tester, router, AppRoutes.about);
    expect(_bar, findsNothing);

    await go(tester, router, AppRoutes.post('post-1'));
    expect(_bar, findsOneWidget);
    await tester.ensureVisible(find.byType(CommunityPhoto).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CommunityPhoto).first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fermer la photo'), findsOneWidget);
    expect(_bar.hitTestable(), findsNothing);
  });

  testWidgets('a tab keeps its page and its position', (tester) async {
    final router = await open(tester, profile: testProfile());
    await go(tester, router, AppRoutes.listings);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final shown = find.textContaining(RegExp(r'^Logement \d+$'));
    final before = [
      for (final element in shown.evaluate())
        (
          (element.widget as Text).data,
          tester.getTopLeft(find.byWidget(element.widget))
        ),
    ];
    final requests = listings.searches.length;

    await openTab(tester, AppRoutes.messages);
    expect(shown, findsNothing);
    await openTab(tester, AppRoutes.explore);
    expect(
      [
        for (final element in shown.evaluate())
          (
            (element.widget as Text).data,
            tester.getTopLeft(find.byWidget(element.widget))
          ),
      ],
      before,
    );
    expect(listings.searches.length, requests);

    // A second touch goes back to the first page of the tab.
    await openTab(tester, AppRoutes.explore);
    expect(router.state.uri.path, AppRoutes.explore);
  });

  testWidgets('a page opens in the tab where it was touched', (tester) async {
    final router = await open(tester, profile: testProfile());
    await openTab(tester, AppRoutes.profile);
    router.push(AppRoutes.listing('listing-1')).ignore();
    await tester.pumpAndSettle();
    expect(tester.widget<AppNavigationBar>(_bar).selectedIndex, 4);
    await openTab(tester, AppRoutes.community);
    await openTab(tester, AppRoutes.profile);
    expect(router.state.uri.path, AppRoutes.listing('listing-1'));
  });

  testWidgets('the back button: page, first page of the tab, map, then out',
      (tester) async {
    final router = await open(tester, profile: testProfile());
    await go(tester, router, AppRoutes.post('post-1'));
    router.push(AppRoutes.member('member-1')).ignore();
    await tester.pumpAndSettle();

    final routes = <String>[];
    for (var i = 0; i < 3; i++) {
      expect(await goBack(tester), isTrue);
      routes.add(router.state.uri.path);
    }
    expect(routes, [
      AppRoutes.post('post-1'),
      AppRoutes.community,
      AppRoutes.explore,
    ]);
    final exits = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        exits.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await goBack(tester);
    expect(exits, contains('SystemNavigator.pop'));
  });

  testWidgets(
      'a visitor signs in to open the messages, or goes back to the map',
      (tester) async {
    final router = await open(tester);
    await go(tester, router, AppRoutes.explore);
    await openTab(tester, AppRoutes.messages);
    expect(router.state.uri.toString(), AppRoutes.signIn(AppRoutes.messages));
    expect(_bar, findsNothing);
    expect(await goBack(tester), isTrue);
    expect(router.state.uri.path, AppRoutes.explore);
  });

  testWidgets('a list is read again after a change made in another tab',
      (tester) async {
    final router =
        await open(tester, profile: testProfile(roles: ['USER', 'OWNER']));
    await openTab(tester, AppRoutes.profile);
    router.push(AppRoutes.favorites).ignore();
    await tester.pumpAndSettle();
    expect(find.text('Vos favoris sont vides'), findsOneWidget);

    await openTab(tester, AppRoutes.darAi);
    darAi.answers.add(
      Stream.fromIterable(const [
        AnswerStarted('c'),
        PartAdded(
          ConfirmationPart(
            id: 'confirmation-1',
            action: 'ADD_FAVORITE',
            title: 'Enregistrer cette annonce ?',
            fields: [],
            labels: {
              'confirm': 'Confirmer',
              'edit': 'Modifier',
              'cancel': 'Annuler'
            },
          ),
        ),
        AnswerFinished(),
      ]),
    );
    await tester.enterText(find.byType(TextField).last, 'garde-la');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    await listings.setFavorite('listing-1', favorite: true);
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    await openTab(tester, AppRoutes.profile);
    expect(find.text('Logement 1'), findsOneWidget);
  });

  final ways = <String, Future<void> Function(WidgetTester)>{
    'the drawer': (tester) async {
      await openTab(tester, AppRoutes.explore);
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Créer une communauté'),
        80,
        scrollable: find.descendant(
          of: find.byType(ExploreDrawer),
          matching: find.byType(Scrollable),
        ),
      );
    },
    'the three-dot menu': (tester) async {
      await openTab(tester, AppRoutes.community);
      await tester.tap(find.byTooltip('Plus d’options'));
      await tester.pumpAndSettle();
    },
  };
  for (final MapEntry(key: way, value: openMenu) in ways.entries) {
    testWidgets('a member starts a community from $way', (tester) async {
      await open(tester, profile: testProfile());
      await openMenu(tester);
      await tester.ensureVisible(find.text('Créer une communauté'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Créer une communauté'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle communauté'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nom'),
        'Stagiaires',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Description'),
        'Entraide entre stagiaires',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Créer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Créer'));
      await tester.pumpAndSettle();
      expect(community.communities.last.name, 'Stagiaires');
      expect(find.text('Entraide entre stagiaires'), findsOneWidget);
    });

    testWidgets('a visitor signs in, then arrives on the form: $way',
        (tester) async {
      final router = await open(tester);
      await go(tester, router, AppRoutes.explore);
      await openMenu(tester);
      await tester.ensureVisible(find.text('Créer une communauté'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Créer une communauté'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle communauté'), findsNothing);
      expect(
        find.text('Connectez-vous pour créer une communauté.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(SnackBarAction, 'Se connecter'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Se connecter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.newCommunity);
      expect(find.text('Nouvelle communauté'), findsOneWidget);
    });
  }

  testWidgets('a suspended member is not offered to start a community',
      (tester) async {
    final router = await open(
      tester,
      profile: testProfile(status: 'SUSPENDED'),
    );
    await go(tester, router, AppRoutes.explore);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Communautés'), findsWidgets);
    expect(find.text('Créer une communauté'), findsNothing);
  });

  testWidgets('a message appears above the bar', (tester) async {
    final router = await open(tester);
    await go(tester, router, AppRoutes.listings);
    await tester.ensureVisible(find.byTooltip('Ajouter aux favoris').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter aux favoris').first);
    await tester.pumpAndSettle();
    final message = find.text('Connectez-vous pour enregistrer des favoris.');
    expect(message, findsOneWidget);
    expect(
      tester.getRect(message).bottom,
      lessThan(tester.getRect(_barSurface).top),
    );
  });

  testWidgets('the colors follow the theme, and names stay readable',
      (tester) async {
    final semantics = tester.ensureSemantics();
    for (final theme in [DarBikhirTheme.light(), exploreTheme()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Align(
            alignment: Alignment.bottomCenter,
            child: AppNavigationBar(
              tabs: const [
                AppTab(
                    route: '/a',
                    label: 'Explorer',
                    icon: Icons.map,
                    selectedIcon: Icons.map),
                AppTab(
                    route: '/b',
                    label: 'Communautés',
                    icon: Icons.forum,
                    selectedIcon: Icons.forum),
              ],
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Material>(_barSurface).color,
          theme.colorScheme.surface);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(
        tester.getSemantics(find.text('Explorer')),
        isSemantics(isButton: true, isSelected: true, label: 'Explorer'),
      );
    }
    semantics.dispose();
  });
}
