import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_academia/models/pessoa.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/workout/prescribe_workout_screen.dart';

import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late List<String> lidos;

  Future<void> seedCatalogoEAlunos() async {
    await firestore.collection('Pessoas').doc('aluno-ana').set({
      'nome': 'Dona Ana',
      'nomeLogin': 'ana@ativamente.org',
      'role': 'user',
    });
    await firestore.collection('Exercicios').doc('ex-1').set({
      'nome': 'Caminhada Leve',
      'descricao': 'Caminhada confortável.',
      'midia': '',
      'statusRealizado': false,
      'intensidade': 3,
      'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
      'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
    });
    await firestore.collection('Exercicios').doc('ex-2').set({
      'nome': 'Agachamento na Cadeira',
      'descricao': 'Sentar e levantar devagar.',
      'midia': '',
      'statusRealizado': false,
      'intensidade': 6,
      'categoria': {'nome': 'Musculo', 'icone': 'fitness_center'},
      'tipo': {'nome': 'Forca', 'icone': 'fitness_center'},
    });
  }

  Future<void> pumpPrescribe(
    WidgetTester tester, {
    required Pessoa usuarioLogado,
  }) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    lidos = [];
    final container = novoContainer(
      overrides: [
        firebaseFirestoreProvider.overrideWithValue(firestore),
        userDataProvider.overrideWith((ref) => Stream.value(usuarioLogado)),
        readScreenProvider.overrideWith(
          (ref, text) =>
              () => lidos.add(text),
        ),
      ],
    );

    await pumpTelaComRouter(
      tester,
      rotaInicial: '/prescribe-workout',
      tela: const PrescribeWorkoutScreen(),
      container: container,
    );
  }

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    await seedCatalogoEAlunos();
  });

  testWidgets('bloqueia acesso quando usuário tem papel comum (user)', (
    tester,
  ) async {
    await pumpPrescribe(
      tester,
      usuarioLogado: Pessoa(id: 'u1', nome: 'Dona Ana', role: 'user'),
    );

    expect(
      find.text('Você não tem permissão para prescrever treinos sugeridos.'),
      findsOneWidget,
    );
    expect(find.text('Salvar Treino Sugerido'), findsNothing);
  });

  testWidgets(
    'personal seleciona aluno, monta e reordena exercícios e salva sem alterar catálogo global',
    (tester) async {
      await pumpPrescribe(
        tester,
        usuarioLogado: Pessoa(
          id: 'personal-1',
          nome: 'Personal Carlos',
          role: 'trainer',
        ),
      );

      // Valida TTS da tela
      await tester.tap(find.byTooltip('Ler tela'));
      await tester.pump();
      expect(lidos.single, contains('prescrição de treinos sugeridos'));

      // Seleciona aluno idoso
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dona Ana (ana@ativamente.org)').last);
      await tester.pumpAndSettle();

      // Preenche título e tempo médio
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Título do treino'),
        'Ficha Inicial Dona Ana',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tempo médio'),
        '25 min',
      );

      // Adiciona primeiro exercício (Caminhada Leve)
      await tester.tap(find.text('Adicionar exercício do catálogo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Caminhada Leve'));
      await tester.pumpAndSettle();

      // Adiciona segundo exercício (Agachamento na Cadeira)
      await tester.tap(find.text('Adicionar exercício do catálogo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agachamento na Cadeira'));
      await tester.pumpAndSettle();

      // Reordena: move o 2º exercício (Agachamento) para 1º lugar
      final botoesSubir = find.byTooltip('Mover exercício para cima');
      await tester.tap(botoesSubir.at(1));
      await tester.pumpAndSettle();

      // Define tempo alvo no primeiro item da ficha
      final camposTempoAlvo = find.widgetWithText(TextFormField, 'Tempo alvo');
      await tester.enterText(camposTempoAlvo.first, '12 min');
      await tester.pumpAndSettle();

      // Salva o treino sugerido
      final botaoSalvar = find.text('Salvar Treino Sugerido');
      await tester.ensureVisible(botaoSalvar);
      await tester.tap(botaoSalvar);
      await tester.pumpAndSettle();

      expect(
        find.text('Treino sugerido prescrito com sucesso!'),
        findsOneWidget,
      );

      // Confirma documento salvo na coleção TreinosSugeridos na ordem certa
      final snapshot = await firestore
          .collection(colecaoTreinosSugeridos)
          .get();
      expect(snapshot.docs, hasLength(1));
      final dados = snapshot.docs.single.data();
      expect(dados['titulo'], 'Ficha Inicial Dona Ana');
      expect(dados['alunoUid'], 'aluno-ana');
      expect(dados['personalUid'], 'personal-1');
      expect(dados['tempoMedio'], '25 min');
      expect(dados['exercicios_ids'], ['ex-2', 'ex-1']);
      final itens = dados['itens'] as List<dynamic>;
      expect((itens.first as Map)['exercicioId'], 'ex-2');
      expect((itens.first as Map)['tempoAlvo'], '12 min');

      // Confirma que a coleção global Exercicios não foi alterada
      final ex2Global = await firestore.collection('Exercicios').doc('ex-2').get();
      expect(ex2Global.data()?['nome'], 'Agachamento na Cadeira');
      expect(ex2Global.data()?['descricao'], 'Sentar e levantar devagar.');
      expect(ex2Global.data()?['intensidade'], 6);
    },
  );
}

