import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_academia/models/treino_sugerido.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/home/home_screen.dart';

import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> lidos;

  Future<void> pumpHome(
    WidgetTester tester, {
    String nome = 'Maria',
    List<TreinoSugerido> treinosAtribuidos = const [],
  }) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    lidos = [];
    final container = novoContainer(
      overrides: [
        userDisplayNameProvider.overrideWithValue(nome),
        treinosSugeridosAlunoProvider.overrideWith(
          (ref) => Stream.value(treinosAtribuidos),
        ),
        readScreenProvider.overrideWith(
          (ref, text) =>
              () => lidos.add(text),
        ),
      ],
    );
    await pumpTelaComRouter(
      tester,
      rotaInicial: '/home',
      tela: const HomeScreen(),
      container: container,
      empilhar: false,
    );
  }

  testWidgets('exibe o nome do usuário e os três cartões de treino', (
    tester,
  ) async {
    await pumpHome(tester, nome: 'Dona Maria');

    expect(find.text('Dona Maria'), findsOneWidget);
    expect(find.text('Treinos em\nCasa'), findsOneWidget);
    expect(find.text('Treinos na\nRua'), findsOneWidget);
    expect(find.text('Treinos\nSugeridos'), findsOneWidget);
  });

  testWidgets('cartão Treinos em Casa navega para /workout', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Treinos em\nCasa'));
    await tester.pumpAndSettle();

    expect(find.text(rotuloRota('/workout')), findsOneWidget);
  });

  testWidgets('cartão Treinos na Rua navega para /workout/outdoor', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.text('Treinos na\nRua'));
    await tester.pumpAndSettle();

    expect(find.text(rotuloRota('/workout/outdoor')), findsOneWidget);
  });

  testWidgets('cartão Treinos Sugeridos navega para /workout/suggested', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.text('Treinos\nSugeridos'));
    await tester.pumpAndSettle();

    expect(find.text(rotuloRota('/workout/suggested')), findsOneWidget);
  });

  testWidgets('botão de notificações ainda não navega', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byIcon(Icons.notifications));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets(
    'exibe treinos prescritos ao aluno em destaque antes do catálogo geral (Issue #84)',
    (tester) async {
      await pumpHome(
        tester,
        treinosAtribuidos: [
          TreinoSugerido(
            id: 't-1',
            titulo: 'Ficha Especial da Maria',
            dificuldade: 'Leve',
            tempoMedio: '20 min',
            exerciciosIds: const ['ex-1', 'ex-2'],
            alunoUid: 'uid-maria',
          ),
        ],
      );

      final destaque = find.text('Seus Treinos Prescritos');
      final ficha = find.text('Ficha Especial da Maria');
      final treinosEmCasa = find.text('Treinos em\nCasa');

      expect(destaque, findsOneWidget);
      expect(ficha, findsOneWidget);
      expect(find.text('2 exercícios • Leve • 20 min'), findsOneWidget);

      // Destaque aparece acima do catálogo geral
      expect(
        tester.getTopLeft(ficha).dy,
        lessThan(tester.getTopLeft(treinosEmCasa).dy),
      );

      await tester.tap(ficha);
      await tester.pumpAndSettle();
      expect(find.text(rotuloRota('/workout/suggested')), findsOneWidget);
    },
  );

  testWidgets('aba Perfil navega para /profile; Início permanece na Home', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.text('Início'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text(rotuloRota('/profile')), findsOneWidget);
  });

  testWidgets('botão Ler tela lê as opções da Home', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Ler tela'));
    await tester.pump();

    expect(lidos.single, contains('Tela inicial'));
    expect(lidos.single, contains('Treinos em Casa'));
  });
}
