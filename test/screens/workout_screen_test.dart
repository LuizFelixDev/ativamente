import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_academia/models/exercicio.dart';
import 'package:app_academia/models/treino_sugerido.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/workout/workout_screen.dart';
import 'package:app_academia/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Exibe somente exercícios ao ar livre na rota de treinos na rua e sincroniza categoria',
    (WidgetTester tester) async {
      final lidos = <String>[];
      final exercicioAoArLivre = Exercicio(
        id: 'ao-ar-livre',
        nome: 'Caminhada na Praça',
        descricao: 'Caminhada em terreno plano.',
        midia: '',
        categoria: Categoria(nome: 'NaRua', icone: 'park'),
        tipo: Tipo(nome: 'Cardio', icone: 'directions_run'),
        intensidade: 3,
      );
      final exercicioEmCasa = Exercicio(
        id: 'em-casa',
        nome: 'Caminhada em Esteira',
        descricao: 'Caminhada em ambiente interno.',
        midia: '',
        categoria: Categoria(nome: 'Coracao', icone: 'favorite'),
        tipo: Tipo(nome: 'Cardio', icone: 'directions_run'),
        intensidade: 3,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            exerciciosProvider.overrideWith(
              (ref) => Stream.value([exercicioAoArLivre, exercicioEmCasa]),
            ),
            treinosSugeridosAlunoProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            readScreenProvider.overrideWith(
              (ref, text) =>
                  () => lidos.add(text),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const WorkoutScreen(category: 'NaRua'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Ao Ar Livre'), findsOneWidget);
      expect(find.text('Caminhada na Praça'), findsOneWidget);
      expect(find.text('Caminhada em Esteira'), findsNothing);
      expect(find.byIcon(Icons.favorite), findsNothing);
      expect(find.byIcon(Icons.fitness_center), findsNothing);

      await tester.tap(find.byTooltip('Ler tela'));
      await tester.pump();
      expect(lidos.single, contains('Exercícios ao ar livre.'));

      // Verifica didUpdateWidget ao alternar category para null (Treinos em Casa)
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            exerciciosProvider.overrideWith(
              (ref) => Stream.value([exercicioAoArLivre, exercicioEmCasa]),
            ),
            treinosSugeridosAlunoProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            readScreenProvider.overrideWith(
              (ref, text) =>
                  () => lidos.add(text),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const WorkoutScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Coração'), findsOneWidget);
      expect(find.text('Caminhada em Esteira'), findsOneWidget);
      expect(find.text('Caminhada na Praça'), findsNothing);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.fitness_center), findsOneWidget);
    },
  );

  testWidgets(
    'Abas de categoria usam tokens semanticos do colorScheme no Modo Alto Contraste',
    (WidgetTester tester) async {
      final highContrastScheme = AppTheme.highContrastTheme.colorScheme;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            exerciciosProvider.overrideWith((ref) => Stream.value(const [])),
            treinosSugeridosAlunoProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.highContrastTheme,
            home: const WorkoutScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final heartTabFinder = find.ancestor(
        of: find.byIcon(Icons.favorite),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              (widget.decoration as BoxDecoration?)?.borderRadius ==
                  BorderRadius.circular(16),
        ),
      );
      final muscleTabFinder = find.ancestor(
        of: find.byIcon(Icons.fitness_center),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              (widget.decoration as BoxDecoration?)?.borderRadius ==
                  BorderRadius.circular(16),
        ),
      );

      final heartContainer = tester.widget<Container>(heartTabFinder);
      final muscleContainer = tester.widget<Container>(muscleTabFinder);

      final heartDecoration = heartContainer.decoration as BoxDecoration?;
      final muscleDecoration = muscleContainer.decoration as BoxDecoration?;

      expect(
        heartDecoration?.color,
        equals(highContrastScheme.surfaceContainerHighest),
      );
      expect(
        muscleDecoration?.color,
        equals(highContrastScheme.surfaceContainerLow),
      );
      expect(heartDecoration?.border, isNotNull);
      expect(muscleDecoration?.border, isNull);

      // Alterna para a aba Musculo e verifica atualizacao dos tokens
      await tester.tap(find.byIcon(Icons.fitness_center));
      await tester.pumpAndSettle();

      final updatedHeartDecoration =
          tester.widget<Container>(heartTabFinder).decoration
              as BoxDecoration?;
      final updatedMuscleDecoration =
          tester.widget<Container>(muscleTabFinder).decoration
              as BoxDecoration?;

      expect(
        updatedHeartDecoration?.color,
        equals(highContrastScheme.surfaceContainerLow),
      );
      expect(
        updatedMuscleDecoration?.color,
        equals(highContrastScheme.surfaceContainerHighest),
      );
      expect(updatedHeartDecoration?.border, isNull);
      expect(updatedMuscleDecoration?.border, isNotNull);
    },
  );

  testWidgets(
    'Exibe mensagem amigavel e registra erro via debugPrint sem expor excecao crua',
    (WidgetTester tester) async {
      final logs = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) {
          logs.add(message);
        }
      };

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              exerciciosProvider.overrideWith(
                (ref) => Stream.error(
                  Exception('FirebaseException: PERMISSION_DENIED'),
                ),
              ),
              treinosSugeridosAlunoProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.highContrastTheme,
              home: const WorkoutScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Nenhuma excecao crua visivel na UI
        expect(find.textContaining('FirebaseException'), findsNothing);
        expect(find.textContaining('PERMISSION_DENIED'), findsNothing);
        expect(find.textContaining('Erro:'), findsNothing);

        // Mensagem amigavel visivel e acessivel
        final friendlyFinder = find.text(
          'Não foi possível carregar os exercícios no momento. Por favor, tente novamente mais tarde.',
        );
        expect(friendlyFinder, findsOneWidget);

        final friendlyText = tester.widget<Text>(friendlyFinder);
        expect(friendlyText.style?.fontSize, greaterThanOrEqualTo(18));

        // Erro tecnico registrado no debugPrint
        expect(
          logs.any((log) => log.contains('PERMISSION_DENIED')),
          isTrue,
        );
      } finally {
        debugPrint = originalDebugPrint;
      }
    },
  );

  testWidgets(
    'Exibe treinos prescritos ao aluno em destaque antes do catálogo geral na ordem definida (Issue #84)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ex1 = Exercicio(
        id: 'ex-1',
        nome: 'Caminhada Leve',
        descricao: 'Caminhada tranquila.',
        midia: '',
        categoria: Categoria(nome: 'Coracao', icone: 'favorite'),
        tipo: Tipo(nome: 'Cardio', icone: 'directions_run'),
        intensidade: 3,
      );
      final ex2 = Exercicio(
        id: 'ex-2',
        nome: 'Agachamento na Cadeira',
        descricao: 'Fortalecimento de pernas.',
        midia: '',
        categoria: Categoria(nome: 'Musculo', icone: 'fitness_center'),
        tipo: Tipo(nome: 'Forca', icone: 'fitness_center'),
        intensidade: 6,
      );

      final treinoAtribuido = TreinoSugerido(
        id: 'ficha-1',
        titulo: 'Ficha Personalizada Manhã',
        dificuldade: 'Leve',
        tempoMedio: '20 min',
        alunoUid: 'uid-aluno',
        itens: const [
          ItemTreinoSugerido(
            exercicioId: 'ex-2',
            exercicioNome: 'Agachamento na Cadeira',
            series: 3,
            repeticoes: 10,
            tempoAlvo: '8 min',
          ),
          ItemTreinoSugerido(
            exercicioId: 'ex-1',
            exercicioNome: 'Caminhada Leve',
            tempoAlvo: '12 min',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            exerciciosProvider.overrideWith((ref) => Stream.value([ex1, ex2])),
            treinosSugeridosAlunoProvider.overrideWith(
              (ref) => Stream.value([treinoAtribuido]),
            ),
            readScreenProvider.overrideWith((ref, text) => () {}),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const WorkoutScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cabecalhoPrescrito = find.text('Treinos Prescritos para Você');
      final cabecalhoCatalogo = find.text('Catálogo Geral — Coração');
      final tituloFicha = find.text('Ficha Personalizada Manhã');
      final metaEx2 = find.text('3 séries × 10 repetições • Tempo alvo: 8 min');
      final metaEx1 = find.text('Tempo alvo: 12 min');

      expect(cabecalhoPrescrito, findsOneWidget);
      expect(tituloFicha, findsOneWidget);
      expect(metaEx2, findsOneWidget);
      expect(metaEx1, findsOneWidget);
      expect(cabecalhoCatalogo, findsOneWidget);

      // Seção prescrita aparece acima do catálogo geral
      expect(
        tester.getTopLeft(cabecalhoPrescrito).dy,
        lessThan(tester.getTopLeft(cabecalhoCatalogo).dy),
      );

      // Ordem prescrita preservada: ex-2 (Agachamento) antes de ex-1 (Caminhada)
      expect(
        tester.getTopLeft(metaEx2).dy,
        lessThan(tester.getTopLeft(metaEx1).dy),
      );
    },
  );

  testWidgets(
    'Rota de Treinos Sugeridos exibe mensagem amigável quando não há fichas atribuídas',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            exerciciosProvider.overrideWith((ref) => Stream.value(const [])),
            treinosSugeridosAlunoProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            readScreenProvider.overrideWith((ref, text) => () {}),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: const WorkoutScreen(category: 'Sugeridos'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Treinos Prescritos'), findsOneWidget);
      expect(
        find.text('Nenhum treino sugerido foi atribuído a você ainda.'),
        findsOneWidget,
      );
    },
  );
}
