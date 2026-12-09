import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants/exercise_constants.dart';
import '../models/exercicio.dart';
import '../models/pessoa.dart';
import '../models/treino_sugerido.dart';
import 'auth_provider.dart';

/// Nome da coleção Firestore onde ficam as fichas de treino personalizadas.
const colecaoTreinosSugeridos = 'TreinosSugeridos';

/// Instância do Firestore usada pelo app. Sobrescreva em teste (ex.: com
/// `FakeFirebaseFirestore`) para não depender do Firebase real.
final firebaseFirestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final exerciciosProvider = StreamProvider<List<Exercicio>>((ref) {
  return ref
      .watch(firebaseFirestoreProvider)
      .collection('Exercicios')
      .snapshots()
      .map((snapshot) {
        return snapshot.docs
            .map((doc) => Exercicio.fromJson(doc.data(), doc.id))
            .toList();
      });
});

class _IntensidadeFilterNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void setIntensidade(int? value) {
    state = value;
  }
}

final intensidadeFilterProvider =
    NotifierProvider<_IntensidadeFilterNotifier, int?>(
      _IntensidadeFilterNotifier.new,
    );

final exerciciosFiltradosProvider =
    Provider.family<AsyncValue<List<Exercicio>>, int?>((ref, filter) {
      final allExercicios = ref.watch(exerciciosProvider);
      return allExercicios.whenData((list) {
        if (filter == null) return list;
        final min = filter <= 5 ? 1 : filter <= 8 ? 6 : 9;
        final max = filter <= 5 ? 5 : filter <= 8 ? 8 : 10;
        return list
            .where((e) => e.intensidade >= min && e.intensidade <= max)
            .toList();
      });
    });

/// Atualiza campos de um exercício existente (`update()`, nunca `set`).
final atualizarExercicioProvider =
    Provider<Future<void> Function(String id, Map<String, dynamic> dados)>((
      ref,
    ) {
      final firestore = ref.watch(firebaseFirestoreProvider);
      return (id, dados) =>
          firestore.collection('Exercicios').doc(id).update(dados);
    });

/// Lista os alunos idosos cadastrados (usuários com papel comum) ordenados por nome.
final alunosIdososProvider = StreamProvider<List<Pessoa>>((ref) {
  return ref
      .watch(firebaseFirestoreProvider)
      .collection('Pessoas')
      .snapshots()
      .map((snapshot) {
        final alunos = snapshot.docs
            .map((doc) => Pessoa.fromJson(doc.data(), doc.id))
            .where((pessoa) {
              final papel = pessoa.role.trim().toLowerCase();
              return !papeisPrescritoresTreino.contains(papel);
            })
            .toList();
        alunos.sort(
          (a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()),
        );
        return alunos;
      });
});

/// Treinos sugeridos atribuídos ao aluno atualmente autenticado.
final treinosSugeridosAlunoProvider = StreamProvider<List<TreinoSugerido>>((
  ref,
) {
  User? user;
  try {
    user = ref.watch(authStateProvider).value;
  } catch (_) {
    // Em testes de widget isolados sem Firebase inicializado, evita falhar.
    return Stream.value(const []);
  }
  if (user == null) {
    return Stream.value(const []);
  }

  final firestore = ref.watch(firebaseFirestoreProvider);
  return firestore
      .collection(colecaoTreinosSugeridos)
      .where('alunoUid', isEqualTo: user.uid)
      .snapshots()
      .map((snapshot) {
        return snapshot.docs
            .map((doc) => TreinoSugerido.fromJson(doc.data(), doc.id))
            .toList();
      });
});

/// Treinos sugeridos atribuídos a um aluno específico (usado no painel do personal).
final treinosSugeridosPorAlunoProvider =
    StreamProvider.family<List<TreinoSugerido>, String>((ref, alunoUid) {
      if (alunoUid.trim().isEmpty) {
        return Stream.value(const []);
      }

      final firestore = ref.watch(firebaseFirestoreProvider);
      return firestore
          .collection(colecaoTreinosSugeridos)
          .where('alunoUid', isEqualTo: alunoUid)
          .snapshots()
          .map((snapshot) {
            return snapshot.docs
                .map((doc) => TreinoSugerido.fromJson(doc.data(), doc.id))
                .toList();
          });
    });

/// Cria ou atualiza um [TreinoSugerido] na coleção `TreinosSugeridos` sem
/// modificar os documentos globais da coleção `Exercicios`.
final salvarTreinoSugeridoProvider =
    Provider<Future<String> Function(TreinoSugerido treino)>((ref) {
      final firestore = ref.watch(firebaseFirestoreProvider);
      return (treino) async {
        final role = ref.read(userDataProvider).value?.role.trim().toLowerCase();
        if (!papeisPrescritoresTreino.contains(role)) {
          throw StateError(
            'Apenas personal trainers ou administradores podem prescrever treinos.',
          );
        }
        if (treino.alunoUid.trim().isEmpty) {
          throw ArgumentError('Selecione um aluno para atribuir o treino.');
        }
        if (treino.titulo.trim().isEmpty) {
          throw ArgumentError('Informe um título para o treino sugerido.');
        }
        if (treino.exerciciosOrdenadosIds.isEmpty) {
          throw ArgumentError(
            'Adicione pelo menos um exercício ao treino sugerido.',
          );
        }

        final dados = treino.toJson();
        final colecao = firestore.collection(colecaoTreinosSugeridos);
        if (treino.id.isEmpty) {
          final docRef = await colecao.add(dados);
          return docRef.id;
        }
        await colecao.doc(treino.id).set(dados);
        return treino.id;
      };
    });

/// Exclui um [TreinoSugerido] existente (restrito a personal/admin).
final excluirTreinoSugeridoProvider =
    Provider<Future<void> Function(String treinoId)>((ref) {
      final firestore = ref.watch(firebaseFirestoreProvider);
      return (treinoId) async {
        final role = ref.read(userDataProvider).value?.role.trim().toLowerCase();
        if (!papeisPrescritoresTreino.contains(role)) {
          throw StateError(
            'Apenas personal trainers ou administradores podem excluir treinos sugeridos.',
          );
        }
        await firestore
            .collection(colecaoTreinosSugeridos)
            .doc(treinoId)
            .delete();
      };
    });
