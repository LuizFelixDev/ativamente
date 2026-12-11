import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_academia/providers/accessibility_provider.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/profile/profile_screen.dart';
import 'package:app_academia/theme.dart';
import 'helpers/fakes.dart';
import 'helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Switch de Modo Alto Contraste reflete estado e altera provider ao tocar', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        userDataProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const ProfileScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final switchFinder = find.byType(Switch);
    expect(switchFinder, findsOneWidget);

    Switch switchWidget = tester.widget<Switch>(switchFinder);
    expect(switchWidget.value, false);

    await tester.ensureVisible(switchFinder);
    await tester.pumpAndSettle();
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    switchWidget = tester.widget<Switch>(switchFinder);
    expect(switchWidget.value, true);
    expect(container.read(highContrastProvider), true);
    expect(prefs.getBool(HighContrastNotifier.keyHighContrast), true);
  });

  group('Exclusão de conta na ProfileScreen (Issue #87)', () {
    testWidgets(
      'exibe diálogo de confirmação explícito, respeita Cancelar e redireciona para / ao confirmar',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        FakeAuthController? fakeAuth;

        final container = novoContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            userDataProvider.overrideWith((ref) => Stream.value(null)),
            fakeAuthControllerOverride((c) => fakeAuth = c),
            readScreenProvider.overrideWith((ref, text) => () {}),
          ],
        );

        await pumpTelaComRouter(
          tester,
          rotaInicial: '/profile',
          tela: const ProfileScreen(),
          container: container,
          empilhar: false,
        );

        final botaoExcluir = find.text('Excluir minha conta');
        await tester.scrollUntilVisible(
          botaoExcluir,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Abre diálogo e cancela
        await tester.tap(botaoExcluir);
        await tester.pumpAndSettle();
        expect(find.text('Excluir minha conta?'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(fakeAuth?.chamadas ?? const [], isEmpty);
        expect(find.byType(ProfileScreen), findsOneWidget);

        // Abre novamente e confirma exclusão
        await tester.tap(botaoExcluir);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sim, excluir conta'));
        await tester.pumpAndSettle();

        expect(fakeAuth?.chamadas, [
          ['deleteAccount'],
        ]);
        expect(find.text(rotuloRota('/')), findsOneWidget);
      },
    );

    testWidgets(
      'exibe mensagem amigável em PT-BR quando Firebase exige login recente (requires-recent-login)',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        final container = novoContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            userDataProvider.overrideWith((ref) => Stream.value(null)),
            fakeAuthControllerOverride(
              (_) {},
              erro: FirebaseAuthException(code: 'requires-recent-login'),
            ),
            readScreenProvider.overrideWith((ref, text) => () {}),
          ],
        );

        await pumpTelaComRouter(
          tester,
          rotaInicial: '/profile',
          tela: const ProfileScreen(),
          container: container,
          empilhar: false,
        );

        final botaoExcluir = find.text('Excluir minha conta');
        await tester.scrollUntilVisible(
          botaoExcluir,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(botaoExcluir);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sim, excluir conta'));
        await tester.pumpAndSettle();

        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(
          find.text(
            'Por segurança, saia e entre novamente na sua conta antes de excluí-la.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
