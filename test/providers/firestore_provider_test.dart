import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_academia/models/pessoa.dart';
import 'package:app_academia/models/treino_sugerido.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/firestore_provider.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _exercicioJson(String nome, int intensidade) => {
  'nome': nome,
  'descricao': 'Descrição de $nome',
  'midia': '',
  'statusRealizado': false,
  'intensidade': intensidade,
  'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
  'tipo': {'nome': 'Aeróbico', 'icone': 'directions_walk'},
};

void main() {
  late FakeFirebaseFirestore firestore;
  late ProviderContainer container;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    final exercicios = firestore.collection('Exercicios');
    await exercicios.doc('leve').set(_exercicioJson('Leve', 3));
    await exercicios.doc('limite-leve').set(_exercicioJson('Limite Leve', 5));
    await exercicios.doc('moderado').set(_exercicioJson('Moderado', 7));
    await exercicios.doc('intenso').set(_exercicioJson('Intenso', 10));

    container = ProviderContainer(
      overrides: [firebaseFirestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
  });

  Future<List<String>> idsFiltrados(int? filtro) async {
    // Mantém o provider vivo enquanto o stream emite.
    final sub = container.listen(
      exerciciosFiltradosProvider(filtro),
      (_, _) {},
    );
    addTearDown(sub.close);
    await container.read(exerciciosProvider.future);
    final value = container.read(exerciciosFiltradosProvider(filtro)).value!;
    return value.map((e) => e.id).toList()..sort();
  }

  test(
    'exerciciosProvider lê a coleção Exercicios com o id do documento',
    () async {
      final sub = container.listen(exerciciosProvider, (_, _) {});
      addTearDown(sub.close);
      final lista = await container.read(exerciciosProvider.future);

      expect(lista.map((e) => e.id), containsAll(['leve', 'moderado']));
      final leve = lista.firstWhere((e) => e.id == 'leve');
      expect(leve.nome, 'Leve');
      expect(leve.intensidade, 3);
      expect(leve.categoria.nome, 'Coracao');
    },
  );

  test('sem filtro retorna todos os exercícios', () async {
    expect(await idsFiltrados(null), [
      'intenso',
      'leve',
      'limite-leve',
      'moderado',
    ]);
  });

  test('filtro leve (<= 5) retorna intensidades de 1 a 5', () async {
    expect(await idsFiltrados(3), ['leve', 'limite-leve']);
  });

  test('filtro moderado (6 a 8) retorna intensidades de 6 a 8', () async {
    expect(await idsFiltrados(7), ['moderado']);
  });

  test('filtro intenso (>= 9) retorna intensidades de 9 a 10', () async {
    expect(await idsFiltrados(10), ['intenso']);
  });

  test('intensidadeFilterProvider começa nulo e pode ser alterado/limpo', () {
    expect(container.read(intensidadeFilterProvider), isNull);

    container.read(intensidadeFilterProvider.notifier).setIntensidade(7);
    expect(container.read(intensidadeFilterProvider), 7);

    container.read(intensidadeFilterProvider.notifier).setIntensidade(null);
    expect(container.read(intensidadeFilterProvider), isNull);
  });

  group('TreinosSugeridos — prescrição e permissões (Issue #84)', () {
    test('alunosIdososProvider retorna apenas alunos comuns ordenados por nome', () async {
      await firestore.collection('Pessoas').doc('u2').set({
        'nome': 'Seu João',
        'role': 'user',
      });
      await firestore.collection('Pessoas').doc('u1').set({
        'nome': 'Dona Ana',
        'role': 'idoso',
      });
      await firestore.collection('Pessoas').doc('p1').set({
        'nome': 'Personal Carlos',
        'role': 'trainer',
      });
      await firestore.collection('Pessoas').doc('p2').set({
        'nome': 'Personal Maria',
        'role': 'personal',
      });
      await firestore.collection('Pessoas').doc('a1').set({
        'nome': 'Admin Geral',
        'role': 'admin',
      });

      final sub = container.listen(alunosIdososProvider, (_, _) {});
      addTearDown(sub.close);
      final alunos = await container.read(alunosIdososProvider.future);

      expect(alunos.map((a) => a.id).toList(), ['u1', 'u2']);
    });

    test('salvarTreinoSugeridoProvider grava para personal/trainer/admin sem alterar Exercicios', () async {
      final personalContainer = ProviderContainer(
        overrides: [
          firebaseFirestoreProvider.overrideWithValue(firestore),
          userDataProvider.overrideWith(
            (ref) => Stream.value(
              Pessoa(id: 'personal-1', nome: 'Carlos', role: 'personal'),
            ),
          ),
        ],
      );
      addTearDown(personalContainer.dispose);
      final userSub = personalContainer.listen(userDataProvider, (_, _) {});
      addTearDown(userSub.close);
      await personalContainer.read(userDataProvider.future);

      final treino = TreinoSugerido(
        id: '',
        titulo: 'Treino de Mobilidade',
        numSerie: 3,
        numRepeticao: 10,
        tempoMedio: '20 min',
        dificuldade: 'Leve',
        exerciciosIds: const ['moderado', 'leve'],
        alunoUid: 'aluno-1',
        alunoNome: 'Dona Ana',
        personalUid: 'personal-1',
        itens: const [
          ItemTreinoSugerido(
            exercicioId: 'moderado',
            exercicioNome: 'Moderado',
            series: 3,
            repeticoes: 10,
            tempoAlvo: '10 min',
          ),
          ItemTreinoSugerido(
            exercicioId: 'leve',
            exercicioNome: 'Leve',
            tempoAlvo: '10 min',
          ),
        ],
      );

      final idCriado = await personalContainer.read(
        salvarTreinoSugeridoProvider,
      )(treino);

      final salvo = await firestore
          .collection(colecaoTreinosSugeridos)
          .doc(idCriado)
          .get();
      expect(salvo.exists, isTrue);
      expect(salvo.data()?['titulo'], 'Treino de Mobilidade');
      expect(salvo.data()?['alunoUid'], 'aluno-1');
      expect(salvo.data()?['exercicios_ids'], ['moderado', 'leve']);

      // Edita a ficha para o aluno e garante que Exercicios continua intacto
      await personalContainer.read(salvarTreinoSugeridoProvider)(
        TreinoSugerido(
          id: idCriado,
          titulo: 'Treino de Mobilidade Atualizado',
          numSerie: 2,
          numRepeticao: 8,
          tempoMedio: '15 min',
          dificuldade: 'Leve',
          exerciciosIds: const ['leve'],
          alunoUid: 'aluno-1',
          personalUid: 'personal-1',
          itens: const [
            ItemTreinoSugerido(
              exercicioId: 'leve',
              exercicioNome: 'Leve',
              series: 2,
              repeticoes: 8,
            ),
          ],
        ),
      );

      final exGlobal = await firestore.collection('Exercicios').doc('leve').get();
      expect(exGlobal.data()?['nome'], 'Leve');
      expect(exGlobal.data()?['intensidade'], 3);
      expect(exGlobal.data()?['descricao'], 'Descrição de Leve');
    });

    test('salvarTreinoSugeridoProvider e excluirTreinoSugeridoProvider bloqueiam usuário comum', () async {
      final alunoContainer = ProviderContainer(
        overrides: [
          firebaseFirestoreProvider.overrideWithValue(firestore),
          userDataProvider.overrideWith(
            (ref) => Stream.value(
              Pessoa(id: 'aluno-1', nome: 'Dona Ana', role: 'user'),
            ),
          ),
        ],
      );
      addTearDown(alunoContainer.dispose);
      final userSub = alunoContainer.listen(userDataProvider, (_, _) {});
      addTearDown(userSub.close);
      await alunoContainer.read(userDataProvider.future);

      final treino = TreinoSugerido(
        id: '',
        titulo: 'Tentativa não autorizada',
        exerciciosIds: const ['leve'],
        alunoUid: 'aluno-1',
      );

      await expectLater(
        alunoContainer.read(salvarTreinoSugeridoProvider)(treino),
        throwsStateError,
      );
      await expectLater(
        alunoContainer.read(excluirTreinoSugeridoProvider)('qualquer-id'),
        throwsStateError,
      );
    });

    test('treinosSugeridosAlunoProvider filtra apenas os treinos do uid logado', () async {
      await firestore.collection(colecaoTreinosSugeridos).doc('t-ana').set({
        'titulo': 'Treino da Ana',
        'alunoUid': 'uid-ana',
        'exercicios_ids': ['leve'],
      });
      await firestore.collection(colecaoTreinosSugeridos).doc('t-joao').set({
        'titulo': 'Treino do João',
        'alunoUid': 'uid-joao',
        'exercicios_ids': ['moderado'],
      });

      final anaContainer = ProviderContainer(
        overrides: [
          firebaseFirestoreProvider.overrideWithValue(firestore),
          authStateProvider.overrideWith(
            (ref) => Stream.value(FakeUser(uid: 'uid-ana')),
          ),
        ],
      );
      addTearDown(anaContainer.dispose);
      final authSub = anaContainer.listen(authStateProvider, (_, _) {});
      addTearDown(authSub.close);
      await anaContainer.read(authStateProvider.future);

      final sub = anaContainer.listen(treinosSugeridosAlunoProvider, (_, _) {});
      addTearDown(sub.close);
      final treinos = await anaContainer.read(
        treinosSugeridosAlunoProvider.future,
      );

      expect(treinos, hasLength(1));
      expect(treinos.single.id, 't-ana');
      expect(treinos.single.titulo, 'Treino da Ana');
    });
  });
}
