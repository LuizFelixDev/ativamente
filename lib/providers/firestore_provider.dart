import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/exercise_constants.dart';
import '../models/exercicio.dart';
import '../models/pessoa.dart';
import '../models/registro_ativ_dia.dart';
import 'auth_provider.dart';

/// Nome da coleção Firestore onde ficam os registros diários de atividades concluídas.
const colecaoRegistrosAtivDia = 'RegistrosAtivDia';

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

/// Data de referência para cálculo do resumo semanal (sobrescrevível em testes).
final historicoReferenciaDataProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Lista os alunos idosos cadastrados (usuários com papel comum) ordenados por nome,
/// usada pelo personal trainer/admin para acompanhar a frequência no histórico.
final alunosAcompanhadosProvider = StreamProvider<List<Pessoa>>((ref) {
  return ref
      .watch(firebaseFirestoreProvider)
      .collection('Pessoas')
      .snapshots()
      .map((snapshot) {
        final alunos = snapshot.docs
            .map((doc) => Pessoa.fromJson(doc.data(), doc.id))
            .where((pessoa) {
              final papel = pessoa.role.trim().toLowerCase();
              return !papeisAcompanhamentoAlunos.contains(papel);
            })
            .toList();
        alunos.sort(
          (a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()),
        );
        return alunos;
      });
});

/// Histórico de atividades concluídas de uma pessoa específica (`ownerPessoa_id`).
final historicoPorPessoaProvider =
    StreamProvider.family<List<RegistroAtivDia>, String>((ref, pessoaUid) {
      if (pessoaUid.trim().isEmpty) {
        return Stream.value(const []);
      }

      final firestore = ref.watch(firebaseFirestoreProvider);
      return firestore
          .collection(colecaoRegistrosAtivDia)
          .where('ownerPessoa_id', isEqualTo: pessoaUid)
          .snapshots()
          .map((snapshot) {
            return snapshot.docs
                .map((doc) => RegistroAtivDia.fromJson(doc.data(), doc.id))
                .toList();
          });
    });

/// Histórico de atividades concluídas do usuário atualmente autenticado.
final historicoUsuarioProvider = StreamProvider<List<RegistroAtivDia>>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) {
    return Stream.value(const []);
  }

  final firestore = ref.watch(firebaseFirestoreProvider);
  return firestore
      .collection(colecaoRegistrosAtivDia)
      .where('ownerPessoa_id', isEqualTo: user.uid)
      .snapshots()
      .map((snapshot) {
        return snapshot.docs
            .map((doc) => RegistroAtivDia.fromJson(doc.data(), doc.id))
            .toList();
      });
});
