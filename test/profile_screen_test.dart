import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_academia/models/pessoa.dart';
import 'package:app_academia/providers/accessibility_provider.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/screens/profile/profile_screen.dart';
import 'package:app_academia/theme.dart';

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

  testWidgets('Painel do Personal aparece apenas para trainer/personal/admin (Issue #84)', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final containerPersonal = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        userDataProvider.overrideWith(
          (ref) => Stream.value(
            Pessoa(id: 'p1', nome: 'Personal', role: 'personal'),
          ),
        ),
      ],
    );
    addTearDown(containerPersonal.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: containerPersonal,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Prescrever Treino Sugerido'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Painel do Personal'), findsOneWidget);
    expect(find.text('Prescrever Treino Sugerido'), findsOneWidget);

    // Usuário comum não vê o Painel do Personal
    final containerAluno = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        userDataProvider.overrideWith(
          (ref) => Stream.value(
            Pessoa(id: 'u1', nome: 'Dona Ana', role: 'user'),
          ),
        ),
      ],
    );
    addTearDown(containerAluno.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: containerAluno,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Painel do Personal'), findsNothing);
    expect(find.text('Prescrever Treino Sugerido'), findsNothing);
  });
}
