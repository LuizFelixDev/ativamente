import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:app_academia/models/exercicio.dart';
import 'package:app_academia/models/pessoa.dart';
import 'package:app_academia/models/registro_ativ_dia.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/history/history_screen.dart';
import 'package:app_academia/theme.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  final dataRef = DateTime(2026, 12, 11);
  final exerciciosCatalogo = [
    Exercicio(
      id: 'ex-1',
      nome: 'Caminhada Orientada',
      descricao: 'Caminhada em ritmo confortável.',
      midia: '',
      categoria: Categoria(nome: 'Coracao', icone: 'favorite'),
      tipo: Tipo(nome: 'Cardio', icone: 'directions_run'),
      intensidade: 3,
    ),
    Exercicio(
      id: 'ex-2',
      nome: 'Sentar e Levantar da Cadeira',
      descricao: 'Fortalecimento de pernas.',
      midia: '',
      categoria: Categoria(nome: 'Musculo', icone: 'fitness_center'),
      tipo: Tipo(nome: 'Forca', icone: 'fitness_center'),
      intensidade: 5,
    ),
  ];

  testWidgets('renderiza estado vazio acessível e narra via TTS', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final lidos = <String>[];
    final container = novoContainer(
      overrides: [
        userDataProvider.overrideWith(
          (ref) => Stream.value(Pessoa(id: 'u1', nome: 'Dona Ana', role: 'user')),
        ),
        historicoUsuarioProvider.overrideWith((ref) => Stream.value(const [])),
        exerciciosProvider.overrideWith((ref) => Stream.value(exerciciosCatalogo)),
        historicoReferenciaDataProvider.overrideWithValue(() => dataRef),
        readScreenProvider.overrideWith((ref, text) => () => lidos.add(text)),
      ],
    );

    await pumpTelaComRouter(
      tester,
      rotaInicial: '/history',
      tela: const HistoryScreen(),
      container: container,
      empilhar: false,
    );

    expect(find.text('Histórico e Progresso'), findsOneWidget);
    expect(find.text('Resumo Semanal'), findsOneWidget);
    expect(find.text('0 / 7'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('0 min'), findsOneWidget);
    expect(
      find.text(
        'Nenhum treino concluído ainda. Conclua seu primeiro exercício para acompanhar seu progresso aqui!',
      ),
      findsOneWidget,
    );
    expect(find.text('Acompanhar Aluno'), findsNothing);

    await tester.tap(find.byTooltip('Ler tela'));
    await tester.pump();
    expect(lidos.single, contains('Nenhum treino concluído'));
  });

  testWidgets(
    'renderiza dados preenchidos com resumo semanal, exercícios concluídos, tempo acumulado e TTS',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final lidos = <String>[];
      final registros = [
        RegistroAtivDia(
          id: 'reg-1',
          data: '11/12/2026',
          horaInicio: '08:30',
          duracao: '00:20:00',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-1',
          ownerTreinoSugeridoId: '',
        ),
        RegistroAtivDia(
          id: 'reg-2',
          data: '11/12/2026',
          horaInicio: '09:00',
          duracao: '00:10:00',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-2',
          ownerTreinoSugeridoId: '',
        ),
        RegistroAtivDia(
          id: 'reg-3',
          data: '09/12/2026',
          horaInicio: '07:45',
          duracao: '15 min',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-1',
          ownerTreinoSugeridoId: '',
        ),
      ];

      final container = novoContainer(
        overrides: [
          userDataProvider.overrideWith(
            (ref) => Stream.value(Pessoa(id: 'u1', nome: 'Dona Ana', role: 'user')),
          ),
          historicoUsuarioProvider.overrideWith((ref) => Stream.value(registros)),
          exerciciosProvider.overrideWith((ref) => Stream.value(exerciciosCatalogo)),
          historicoReferenciaDataProvider.overrideWithValue(() => dataRef),
          readScreenProvider.overrideWith((ref, text) => () => lidos.add(text)),
        ],
      );

      await pumpTelaComRouter(
        tester,
        rotaInicial: '/history',
        tela: const HistoryScreen(),
        container: container,
        empilhar: false,
      );

      expect(find.text('2 / 7'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('45 min'), findsOneWidget);
      expect(find.text('11/12/2026'), findsOneWidget);
      expect(find.text('09/12/2026'), findsOneWidget);
      expect(find.text('Caminhada Orientada'), findsNWidgets(2));
      expect(find.text('Sentar e Levantar da Cadeira'), findsOneWidget);
      expect(find.text('Início: 08:30 • Duração: 20 min'), findsOneWidget);

      // Ordem cronológica decrescente (11/12 antes de 09/12)
      expect(
        tester.getTopLeft(find.text('11/12/2026')).dy,
        lessThan(tester.getTopLeft(find.text('09/12/2026')).dy),
      );

      await tester.tap(find.byTooltip('Ler tela'));
      await tester.pump();
      expect(lidos.single, contains('2 de 7 dias ativos'));
      expect(lidos.single, contains('3 exercícios concluídos'));
      expect(lidos.single, contains('45 min'));

      // Navegação pela barra inferior
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      expect(find.text(rotuloRota('/home')), findsOneWidget);
    },
  );

  testWidgets(
    'respeita Modo Alto Contraste, escala de fonte ampliada e diretrizes de acessibilidade',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      final semanticsHandle = tester.ensureSemantics();
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      try {
        final registros = [
          RegistroAtivDia(
            id: 'reg-1',
            data: '11/12/2026',
            horaInicio: '08:00',
            duracao: '00:15:00',
            ownerPessoaId: 'u1',
            ownerExercicioId: 'ex-1',
            ownerTreinoSugeridoId: '',
          ),
        ];

        final container = novoContainer(
          overrides: [
            userDataProvider.overrideWith(
              (ref) => Stream.value(
                Pessoa(id: 'u1', nome: 'Dona Ana', role: 'user'),
              ),
            ),
            historicoUsuarioProvider.overrideWith(
              (ref) => Stream.value(registros),
            ),
            exerciciosProvider.overrideWith(
              (ref) => Stream.value(exerciciosCatalogo),
            ),
            historicoReferenciaDataProvider.overrideWithValue(() => dataRef),
            readScreenProvider.overrideWith((ref, text) => () {}),
          ],
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.highContrastTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.45),
                ),
                child: child!,
              ),
              home: const HistoryScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sem overflow sob fonte ampliada (1.45x) e contraste WCAG atendido
        expect(tester.takeException(), isNull);
        expect(find.text('Resumo Semanal'), findsOneWidget);
        expect(find.text('Caminhada Orientada'), findsOneWidget);

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'personal trainer acompanha o histórico de treinos concluídos de seus alunos',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final firestore = FakeFirebaseFirestore();
      await firestore.collection('Pessoas').doc('aluno-ana').set({
        'nome': 'Dona Ana',
        'nomeLogin': 'ana@ativamente.org',
        'role': 'user',
      });
      await firestore.collection('Pessoas').doc('aluno-joao').set({
        'nome': 'Seu João',
        'nomeLogin': 'joao@ativamente.org',
        'role': 'idoso',
      });
      await firestore.collection(colecaoRegistrosAtivDia).doc('r-ana').set({
        'data': '11/12/2026',
        'horaInicio': '08:15',
        'duracao': '00:25:00',
        'ownerPessoa_id': 'aluno-ana',
        'ownerExercicio_id': 'ex-1',
        'ownerTreinoSugerido_id': '',
      });
      await firestore.collection(colecaoRegistrosAtivDia).doc('r-joao').set({
        'data': '10/12/2026',
        'horaInicio': '17:00',
        'duracao': '00:30:00',
        'ownerPessoa_id': 'aluno-joao',
        'ownerExercicio_id': 'ex-2',
        'ownerTreinoSugerido_id': '',
      });

      final container = novoContainer(
        overrides: [
          firebaseFirestoreProvider.overrideWithValue(firestore),
          authStateProvider.overrideWith(
            (ref) => Stream.value(FakeUser(uid: 'personal-1')),
          ),
          userDataProvider.overrideWith(
            (ref) => Stream.value(
              Pessoa(id: 'personal-1', nome: 'Personal Carlos', role: 'trainer'),
            ),
          ),
          exerciciosProvider.overrideWith((ref) => Stream.value(exerciciosCatalogo)),
          historicoReferenciaDataProvider.overrideWithValue(() => dataRef),
          readScreenProvider.overrideWith((ref, text) => () {}),
        ],
      );

      await pumpTelaComRouter(
        tester,
        rotaInicial: '/history',
        tela: const HistoryScreen(),
        container: container,
        empilhar: false,
      );

      expect(find.text('Acompanhar Aluno'), findsOneWidget);

      // Seleciona Dona Ana no dropdown
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dona Ana (ana@ativamente.org)').last);
      await tester.pumpAndSettle();

      expect(find.text('Dias Treinados — Dona Ana'), findsOneWidget);
      expect(find.text('1 / 7'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
      expect(find.text('Caminhada Orientada'), findsOneWidget);
      expect(find.text('Sentar e Levantar da Cadeira'), findsNothing);
    },
  );
}
