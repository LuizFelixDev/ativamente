import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_academia/models/exercicio.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/seed_provider.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late FakeAuthController authController;
  late List<String> logs;
  late DebugPrintCallback debugPrintOriginal;

  ProviderContainer criarContainer({
    Object? erroAuth,
    Future<String> Function()? jsonLoader,
  }) {
    final container = ProviderContainer(
      overrides: [
        firebaseFirestoreProvider.overrideWithValue(firestore),
        fakeAuthControllerOverride((c) => authController = c, erro: erroAuth),
        if (jsonLoader != null)
          seedExercisesJsonProvider.overrideWithValue(jsonLoader),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    firestore = FakeFirebaseFirestore();
    logs = [];
    debugPrintOriginal = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
  });

  tearDown(() => debugPrint = debugPrintOriginal);

  test(
    'catálogo assets/data/exercises.json cobre 100% dos 23 exercícios do Manual Ativo Idoso 2 com intensidades válidas (Issue #88)',
    () async {
      final rawJson = await rootBundle.loadString('assets/data/exercises.json');
      final itens = (jsonDecode(rawJson) as List).cast<Map<String, dynamic>>();

      // Extrai todos os códigos catalogados na matriz de docs/catalogo-exercicios-manual.md
      final docCatalogo = await File(
        'docs/catalogo-exercicios-manual.md',
      ).readAsString();
      final regexLinhaMatriz = RegExp(
        r'^\|\s*\*\*[^|]+\*\*\s*\|\s*[^|]+\|\s*`([a-z0-9-]+)`\s*\|\s*[^|]+\|\s*(\d+)\s*\(',
        multiLine: true,
      );
      final intensidadesEsperadasPorCodigo = <String, int>{
        for (final match in regexLinhaMatriz.allMatches(docCatalogo))
          match.group(1)!: int.parse(match.group(2)!),
      };

      expect(intensidadesEsperadasPorCodigo, hasLength(23));
      expect(itens, hasLength(23));

      final codigosJson = <String>{};
      for (final item in itens) {
        final codigo = (item['codigo'] as String? ?? '').trim();
        expect(codigo, isNotEmpty);
        expect(
          codigosJson.add(codigo),
          isTrue,
          reason: 'Código duplicado encontrado em exercises.json: $codigo',
        );

        final exercicio = Exercicio.fromJson(item, codigo);
        expect(exercicio.nome.trim(), isNotEmpty);
        expect(exercicio.descricao.trim(), isNotEmpty);
        expect(exercicio.categoria.nome.trim(), isNotEmpty);
        expect(exercicio.tipo.nome.trim(), isNotEmpty);
        expect(exercicio.intensidade, inInclusiveRange(1, 10));
        expect(
          exercicio.intensidade,
          equals(intensidadesEsperadasPorCodigo[codigo]),
          reason: 'Intensidade divergente do manual para $codigo',
        );
      }

      expect(codigosJson, equals(intensidadesEsperadasPorCodigo.keys.toSet()));
    },
  );

  test(
    'semeia os exercícios do JSON usando codigo como id do documento',
    () async {
      final esperado =
          (jsonDecode(await rootBundle.loadString('assets/data/exercises.json'))
                  as List)
              .cast<Map<String, dynamic>>();

      final container = criarContainer();
      await container.read(seedDatabaseProvider)();

      final docs = await firestore.collection('Exercicios').get();
      expect(docs.size, esperado.length);

      final primeiro = esperado.first;
      final doc = await firestore
          .collection('Exercicios')
          .doc(primeiro['codigo'] as String)
          .get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['nome'], primeiro['nome']);
      expect(logs.any((l) => l.contains('exercícios semeados')), isTrue);
    },
  );

  test(
    'é idempotente: rodar múltiplas vezes não duplica exercícios no Firestore',
    () async {
      final container = criarContainer();
      await container.read(seedDatabaseProvider)();
      final primeiraVez = await firestore.collection('Exercicios').get();
      final idsPrimeiraVez = primeiraVez.docs.map((d) => d.id).toSet();

      await container.read(seedDatabaseProvider)();
      await container.read(seedDatabaseProvider)();
      final terceiraVez = await firestore.collection('Exercicios').get();
      final idsTerceiraVez = terceiraVez.docs.map((d) => d.id).toSet();

      expect(terceiraVez.size, equals(primeiraVez.size));
      expect(terceiraVez.size, equals(23));
      expect(idsTerceiraVez, equals(idsPrimeiraVez));
    },
  );

  test(
    'realiza upsert por ID fixo após atualização do catálogo sem duplicar e preservando campos extras (Issue #88)',
    () async {
      final v1 = jsonEncode([
        {
          'codigo': 'coracao-cardio-01a',
          'nome': 'Caminhada Orientada',
          'descricao': 'Versão antiga da descrição.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 3,
          'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
          'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
        },
      ]);

      final v2 = jsonEncode([
        {
          'codigo': 'coracao-cardio-01a',
          'nome': 'Caminhada Orientada',
          'descricao': 'Versão atualizada da descrição.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 4,
          'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
          'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
        },
        {
          'codigo': 'cognitivo-relax-01a',
          'nome': 'Relaxamento Consciente com Música Calma',
          'descricao': '10 min de relaxamento guiado.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 1,
          'categoria': {'nome': 'Mente', 'icone': 'self_improvement'},
          'tipo': {'nome': 'Relaxamento', 'icone': 'self_improvement'},
        },
      ]);

      // 1ª execução (v1)
      final c1 = criarContainer(jsonLoader: () async => v1);
      await c1.read(seedDatabaseProvider)();

      // Simula campo extra salvo posteriormente no documento (ex.: gifUrl)
      await firestore.collection('Exercicios').doc('coracao-cardio-01a').update({
        'gifUrl': 'https://exemplo.com/caminhada.gif',
      });

      // 2ª execução após atualização do app (v2)
      final c2 = criarContainer(jsonLoader: () async => v2);
      await c2.read(seedDatabaseProvider)();

      final snapshot = await firestore.collection('Exercicios').get();
      expect(snapshot.size, equals(2));

      final atualizado = await firestore
          .collection('Exercicios')
          .doc('coracao-cardio-01a')
          .get();
      expect(atualizado.data()!['descricao'], 'Versão atualizada da descrição.');
      expect(atualizado.data()!['intensidade'], 4);
      expect(
        atualizado.data()!['gifUrl'],
        'https://exemplo.com/caminhada.gif',
      );

      final novo = await firestore
          .collection('Exercicios')
          .doc('cognitivo-relax-01a')
          .get();
      expect(novo.exists, isTrue);
      expect(novo.data()!['intensidade'], 1);
    },
  );

  test(
    'ignora itens sem codigo fixo ou com codigo duplicado no JSON sem gerar IDs aleatórios',
    () async {
      final jsonComAnomalias = jsonEncode([
        {
          'codigo': '  pulmonar-resp-01a  ',
          'nome': 'Respiração Profunda',
          'descricao': 'Inspire pelo nariz e expire pela boca.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 2,
          'categoria': {'nome': 'Pulmonar', 'icone': 'air'},
          'tipo': {'nome': 'Respiracao', 'icone': 'air'},
        },
        {
          'codigo': 'pulmonar-resp-01a',
          'nome': 'Duplicado que deve ser ignorado',
          'descricao': 'Não deve sobrescrever.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 2,
          'categoria': {'nome': 'Pulmonar', 'icone': 'air'},
          'tipo': {'nome': 'Respiracao', 'icone': 'air'},
        },
        {
          'codigo': '   ',
          'nome': 'Sem código fixo',
          'descricao': 'Não deve gerar documento aleatório.',
          'midia': '',
          'statusRealizado': false,
          'intensidade': 2,
          'categoria': {'nome': 'Pulmonar', 'icone': 'air'},
          'tipo': {'nome': 'Respiracao', 'icone': 'air'},
        },
      ]);

      final container = criarContainer(
        jsonLoader: () async => jsonComAnomalias,
      );
      await container.read(seedDatabaseProvider)();
      await container.read(seedDatabaseProvider)();

      final snapshot = await firestore.collection('Exercicios').get();
      expect(snapshot.size, equals(1));
      expect(snapshot.docs.single.id, equals('pulmonar-resp-01a'));
      expect(snapshot.docs.single.data()['nome'], equals('Respiração Profunda'));
    },
  );

  test('cria as contas padrão de admin e personal trainer', () async {
    final container = criarContainer();
    await container.read(seedDatabaseProvider)();

    expect(authController.chamadas, [
      [
        'createSecondaryUser',
        'Admin Ativamente',
        'ativamente@ativamente.org',
        'dev123456',
        'admin',
      ],
      [
        'createSecondaryUser',
        'Personal Trainer',
        'personal@ativamente.org',
        'dev123456',
        'trainer',
      ],
    ]);
    expect(logs.last, contains('concluído'));
  });

  test(
    'falha ao criar contas (ex.: já existem) não interrompe o seed',
    () async {
      final container = criarContainer(
        erroAuth: Exception('email-already-in-use'),
      );

      await expectLater(container.read(seedDatabaseProvider)(), completes);

      expect(authController.chamadas, hasLength(2));
      expect(
        logs.where((l) => l.contains('might already exist')),
        hasLength(2),
      );
      expect(
        (await firestore.collection('Exercicios').get()).size,
        equals(23),
      );
    },
  );
}
