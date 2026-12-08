import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_academia/main.dart';
import 'package:app_academia/providers/accessibility_provider.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/routes.dart';
import 'package:app_academia/screens/profile/profile_screen.dart';
import 'package:app_academia/theme.dart';
import 'helpers/fakes.dart';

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

  testWidgets(
    'Seletor de Tamanho da Fonte atualiza provider, persiste e exibe rótulo na ProfileScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          userDataProvider.overrideWith((ref) => Stream.value(null)),
          readScreenProvider.overrideWith((ref, text) => () {}),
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

      final fontTile = find.text('Tamanho da Fonte');
      await tester.scrollUntilVisible(
        fontTile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Padrão'), findsOneWidget);

      await tester.tap(fontTile);
      await tester.pumpAndSettle();

      expect(
        find.text('Exemplo de texto no tamanho selecionado.'),
        findsOneWidget,
      );

      final muitoGrandeOption = find.text('Muito Grande');
      await tester.ensureVisible(muitoGrandeOption);
      await tester.tap(muitoGrandeOption);
      await tester.pumpAndSettle();

      expect(container.read(fontScaleProvider), 1.3);
      expect(prefs.getDouble(FontScaleNotifier.keyFontScale), 1.3);

      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();

      expect(find.text('Muito Grande'), findsOneWidget);
    },
  );

  testWidgets(
    'Seletor de Velocidade da Leitura atualiza provider, persiste e reproduz exemplo de voz',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final fakeTts = FakeFlutterTts();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          userDataProvider.overrideWith((ref) => Stream.value(null)),
          ttsProvider.overrideWithValue(fakeTts),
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

      final voiceTile = find.text('Velocidade da Leitura (Voz)');
      await tester.scrollUntilVisible(
        voiceTile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Normal'), findsOneWidget);

      await tester.tap(voiceTile);
      await tester.pumpAndSettle();

      final lentaOption = find.text('Lenta');
      await tester.ensureVisible(lentaOption);
      await tester.tap(lentaOption);
      await tester.pumpAndSettle();

      expect(container.read(speechRateProvider), 0.35);
      expect(prefs.getDouble(SpeechRateNotifier.keySpeechRate), 0.35);

      final ouvirExemplo = find.text('Ouvir exemplo');
      await tester.ensureVisible(ouvirExemplo);
      await tester.tap(ouvirExemplo);
      await tester.pumpAndSettle();

      expect(fakeTts.chamadas, [
        'stop',
        'speak:Exemplo de leitura na velocidade selecionada.',
      ]);

      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();

      expect(find.text('Lenta'), findsOneWidget);
    },
  );

  testWidgets(
    'AppAcademia aplica TextScaler globalmente no MaterialApp conforme fontScaleProvider',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        FontScaleNotifier.keyFontScale: 1.15,
      });
      final prefs = await SharedPreferences.getInstance();

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) {
              final scaled = MediaQuery.textScalerOf(context).scale(10);
              return Scaffold(
                body: Text('escala:${scaled.toStringAsFixed(1)}'),
              );
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          goRouterProvider.overrideWithValue(router),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AppAcademia(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('escala:11.5'), findsOneWidget);

      await container.read(fontScaleProvider.notifier).setFontScale(1.45);
      await tester.pumpAndSettle();

      expect(find.text('escala:14.5'), findsOneWidget);
    },
  );
}
