import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/app/app.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';

class _FakeAuthService implements AuthService {
  @override
  Future<TokenBundle?> completePendingAuth() async => null;

  @override
  Future<TokenBundle> login() => throw UnimplementedError();

  @override
  Future<void> logout({String? idToken}) async {}

  @override
  Future<TokenBundle> refresh(String refreshToken) =>
      throw UnimplementedError();

  @override
  Future<TokenBundle> register() => throw UnimplementedError();
}

class _InMemoryTokenStorage implements TokenStorage {
  TokenBundle? _bundle;

  @override
  Future<void> clearTokens() async {
    _bundle = null;
  }

  @override
  Future<TokenBundle?> readTokens() async => _bundle;

  @override
  Future<void> saveTokens(TokenBundle tokens) async {
    _bundle = tokens;
  }
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    required super.tokenStorage,
    this.initialProfile,
  }) : super(
          authService: _FakeAuthService(),
          apiClientProvider: () =>
              throw StateError('ApiClient not used in widget test'),
        );

  UserProfile? initialProfile;

  @override
  Future<UserProfile?> restoreSession() async => initialProfile;

  @override
  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final current = initialProfile!;
    final updated = UserProfile(
      id: current.id,
      keycloakId: current.keycloakId,
      fullName: fullName.trim(),
      email: current.email,
      phone: phone?.trim().isNotEmpty == true ? phone!.trim() : null,
      city: city?.trim().isNotEmpty == true ? city!.trim() : null,
      status: current.status,
      roles: current.roles,
    );
    initialProfile = updated;
    return updated;
  }

  @override
  Future<UserProfile> becomeOwner() async {
    final current = initialProfile!;
    final updated = UserProfile(
      id: current.id,
      keycloakId: current.keycloakId,
      fullName: current.fullName,
      email: current.email,
      status: current.status,
      roles: [...current.roles, 'OWNER'],
    );
    initialProfile = updated;
    return updated;
  }
}

void main() {
  testWidgets('DarBikhirApp navigates to WelcomeScreen when unauthenticated',
      (WidgetTester tester) async {
    final controller = AuthController(
      repository: _FakeAuthRepository(tokenStorage: _InMemoryTokenStorage()),
    );

    await tester.pumpWidget(DarBikhirApp(authController: controller));
    await tester.pumpAndSettle();

    expect(find.text('DarBikhir'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    expect(find.text('Continuer en tant que visiteur'), findsOneWidget);
  });

  testWidgets('Guest can open VisitorDashboardScreen and switch filters/tabs',
      (WidgetTester tester) async {
    final controller = AuthController(
      repository: _FakeAuthRepository(tokenStorage: _InMemoryTokenStorage()),
    );

    await tester.pumpWidget(DarBikhirApp(authController: controller));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Continuer en tant que visiteur'));
    await tester.tap(find.text('Continuer en tant que visiteur'));
    await tester.pumpAndSettle();

    expect(find.text('Mode visiteur'), findsOneWidget);
    expect(find.text('Aucune annonce publiée pour le moment'), findsOneWidget);

    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('(studio)'), findsOneWidget);

    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Vos favoris sont vides'), findsOneWidget);
  });

  testWidgets('Authenticated user can open edit profile sheet and save changes',
      (WidgetTester tester) async {
    final repo = _FakeAuthRepository(
      tokenStorage: _InMemoryTokenStorage(),
      initialProfile: const UserProfile(
        id: '11111111-1111-1111-1111-111111111111',
        keycloakId: 'kc-1',
        fullName: 'Amina El Fassi',
        email: 'amina@darbikhir.ma',
        status: 'ACTIVE',
        roles: ['USER'],
      ),
    );
    final controller = AuthController(repository: repo);

    await tester.pumpWidget(DarBikhirApp(authController: controller));
    await tester.pumpAndSettle();

    expect(find.text('Amina El Fassi'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.text('Modifier le profil'),
      200,
    );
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
    final controller = AuthController(
      repository: _FakeAuthRepository(
        tokenStorage: _InMemoryTokenStorage(),
        initialProfile: const UserProfile(
          id: '11111111-1111-1111-1111-111111111111',
          keycloakId: 'kc-1',
          fullName: 'Amina El Fassi',
          email: 'amina@darbikhir.ma',
          status: 'ACTIVE',
          roles: ['USER'],
        ),
      ),
    );

    await tester.pumpWidget(DarBikhirApp(authController: controller));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Devenir propriétaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devenir propriétaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(controller.state.profile?.roles, contains('OWNER'));
    expect(find.text('Devenir propriétaire'), findsNothing);
  });
}
