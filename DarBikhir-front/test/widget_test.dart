import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/app/router.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';

import 'fakes.dart';

Future<AuthController> _pumpApp(
  WidgetTester tester, {
  UserProfile? profile,
}) async {
  final controller =
      AuthController(repository: FakeAuthRepository(profile: profile));
  await tester.pumpWidget(
    DarBikhirApp(
      authController: controller,
      listingRepository: FakeListingRepository(),
      communityRepository: FakeCommunityRepository(),
      moderationRepository: FakeModerationRepository(),
      dealRepository: FakeDealRepository(),
      notificationRepository: FakeNotificationRepository(),
      proRepository: FakeProRepository(),
      aiRepository: FakeAiRepository(),
      assistantRepository: FakeAssistantRepository(),
      exploreSources: fakeExploreSources(),
    ),
  );
  await tester.pumpAndSettle();
  if (profile != null) {
    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .go(AppRoutes.profile);
    await tester.pumpAndSettle();
  }
  return controller;
}

void main() {
  testWidgets('DarBikhirApp navigates to WelcomeScreen when unauthenticated',
      (WidgetTester tester) async {
    await _pumpApp(tester);

    expect(find.text('DarBikhir'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    expect(find.text('Continuer en tant que visiteur'), findsOneWidget);
  });

  testWidgets('Authenticated user can open edit profile sheet and save changes',
      (WidgetTester tester) async {
    await _pumpApp(tester, profile: testProfile());

    expect(find.text('Amina El Fassi'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Modifier le profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier le profil'));
    await tester.pumpAndSettle();

    expect(find.text('Modifier mon profil'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ville'),
      'Casablanca',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Téléphone'),
      '+212 6 12 34 56 78',
    );
    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.text('Casablanca'), findsOneWidget);
    expect(find.text('+212 6 12 34 56 78'), findsOneWidget);
  });

  testWidgets('User can activate the owner role after confirmation',
      (WidgetTester tester) async {
    final controller = await _pumpApp(tester, profile: testProfile());
    expect(find.text('Annonces'), findsNothing);

    await tester.ensureVisible(find.text('Devenir propriétaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devenir propriétaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(controller.state.profile?.roles, contains('OWNER'));
    expect(find.text('Devenir propriétaire'), findsNothing);
    // The owner space appears in the navigation bar.
    expect(find.text('Annonces'), findsOneWidget);
  });
}
