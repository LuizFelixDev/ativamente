import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_academia/models/exercicio.dart';
import 'package:app_academia/core/utils/intensity.dart';

void main() {
  group('Exercicio', () {
    final categoriaValida = Categoria(nome: 'Coracao', icone: 'favorite');
    final tipoValido = Tipo(nome: 'Cardio', icone: 'directions_run');

    Exercicio criarExercicioValido({int intensidade = 1}) {
      return Exercicio(
        id: 'test-id',
        codigo: 'test-code',
        nome: 'Teste',
        descricao: 'Descrição teste',
        midia: '',
        categoria: categoriaValida,
        tipo: tipoValido,
        intensidade: intensidade,
      );
    }

    test('construtor aceita intensidade válida de 1 a 10', () {
      for (var i = 1; i <= 10; i++) {
        expect(
          () => criarExercicioValido(intensidade: i),
          returnsNormally,
          reason: 'Intensidade $i deve ser aceita',
        );
      }
    });

    test('construtor falha com ArgumentError quando intensidade < 1', () {
      expect(() => criarExercicioValido(intensidade: 0), throwsArgumentError);
      expect(() => criarExercicioValido(intensidade: -1), throwsArgumentError);
    });

    test('construtor falha com ArgumentError quando intensidade > 10', () {
      expect(() => criarExercicioValido(intensidade: 11), throwsArgumentError);
      expect(() => criarExercicioValido(intensidade: 100), throwsArgumentError);
    });

    test('fromJson/toJson roundtrip preserva intensidade', () {
      const intensidadeTeste = 7;
      final exOriginal = criarExercicioValido(intensidade: intensidadeTeste);
      final json = exOriginal.toJson();
      final exRestaurado = Exercicio.fromJson(json, 'test-id');

      expect(exRestaurado.intensidade, intensidadeTeste);
      expect(exRestaurado.nome, exOriginal.nome);
      expect(exRestaurado.codigo, exOriginal.codigo);
      expect(exRestaurado.descricao, exOriginal.descricao);
      expect(exRestaurado.midia, exOriginal.midia);
      expect(exRestaurado.statusRealizado, exOriginal.statusRealizado);
      expect(exRestaurado.categoria.nome, exOriginal.categoria.nome);
      expect(exRestaurado.tipo.nome, exOriginal.tipo.nome);
    });

    test('fromJson usa intensidade padrão 1 quando ausente no JSON', () {
      final json = {
        'codigo': 'test',
        'nome': 'Teste',
        'descricao': 'Descrição',
        'midia': '',
        'statusRealizado': false,
        'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
        'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
      };
      final ex = Exercicio.fromJson(json, 'test-id');
      expect(ex.intensidade, 1);
    });

    test('toJson inclui intensidade no mapa', () {
      final ex = criarExercicioValido(intensidade: 8);
      final json = ex.toJson();
      expect(json['intensidade'], 8);
    });

    test('fromJson lança FormatException para intensidade fora de 1..10', () {
      for (final intensidade in [0, 11, 100, -1]) {
        final json = {
          'codigo': 'test',
          'nome': 'Teste',
          'descricao': 'Descrição',
          'midia': '',
          'statusRealizado': false,
          'intensidade': intensidade,
          'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
          'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
        };
        expect(
          () => Exercicio.fromJson(json, 'test-id'),
          throwsA(isA<FormatException>()),
          reason: 'Intensidade $intensidade deve rejeitar o parse',
        );
      }
    });

    test('preserva midia, gifUrl e midiaDescricao e identifica mídia local vs remota (Issue #86)', () {
      final local = Exercicio.fromJson({
        'codigo': 'musculo-forca-01a',
        'nome': 'Agachamento na Cadeira',
        'descricao': 'Sente e levante mantendo a coluna alinhada.',
        'midia': 'assets/images/exercises/musculo-forca-01a.jpg',
        'midiaDescricao': 'Sequência de fotos sentando e levantando da cadeira.',
        'intensidade': 6,
        'categoria': {'nome': 'Musculo', 'icone': 'fitness_center'},
        'tipo': {'nome': 'Forca', 'icone': 'fitness_center'},
      }, 'musculo-forca-01a');

      expect(local.midiaEfetiva, 'assets/images/exercises/musculo-forca-01a.jpg');
      expect(local.possuiMidiaLocal, isTrue);
      expect(local.possuiMidiaRemota, isFalse);
      expect(
        local.descricaoMidiaAcessivel,
        'Sequência de fotos sentando e levantando da cadeira.',
      );
      expect(local.toJson()['midiaDescricao'], local.midiaDescricao);

      final remotoViaGifUrl = Exercicio.fromJson({
        'codigo': 'ex-remoto',
        'nome': 'Caminhada',
        'descricao': 'Caminhe por 15 minutos.',
        'midia': '',
        'gifUrl': 'https://exemplo.com/caminhada.gif',
        'intensidade': 3,
        'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
        'tipo': {'nome': 'Cardio', 'icone': 'directions_run'},
      }, 'ex-remoto');

      expect(remotoViaGifUrl.midiaEfetiva, 'https://exemplo.com/caminhada.gif');
      expect(remotoViaGifUrl.possuiMidiaRemota, isTrue);
      expect(remotoViaGifUrl.possuiMidiaLocal, isFalse);
      expect(
        remotoViaGifUrl.descricaoMidiaAcessivel,
        'Demonstração visual do exercício Caminhada. Caminhe por 15 minutos.',
      );
      expect(remotoViaGifUrl.toJson()['gifUrl'], 'https://exemplo.com/caminhada.gif');
    });

    test('todos os exercícios de assets/data/exercises.json possuem asset de mídia existente e descrição acessível', () async {
      final raw = await File('assets/data/exercises.json').readAsString();
      final itens = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();

      expect(itens, isNotEmpty);
      for (final item in itens) {
        final ex = Exercicio.fromJson(item, item['codigo'] as String);
        expect(ex.possuiMidiaLocal, isTrue, reason: 'Mídia ausente em ${ex.codigo}');
        expect(
          File(ex.midiaEfetiva).existsSync(),
          isTrue,
          reason: 'Arquivo de mídia não encontrado: ${ex.midiaEfetiva}',
        );
        expect(
          ex.midiaDescricao.trim(),
          isNotEmpty,
          reason: 'midiaDescricao ausente em ${ex.codigo}',
        );
      }
    });
  });

  group('rotuloIntensidade', () {
    test('retorna Leve para intensidade 1-5', () {
      expect(rotuloIntensidade(1), 'Leve');
      expect(rotuloIntensidade(2), 'Leve');
      expect(rotuloIntensidade(3), 'Leve');
      expect(rotuloIntensidade(4), 'Leve');
      expect(rotuloIntensidade(5), 'Leve');
    });

    test('retorna Moderado para intensidade 6-8', () {
      expect(rotuloIntensidade(6), 'Moderado');
      expect(rotuloIntensidade(7), 'Moderado');
      expect(rotuloIntensidade(8), 'Moderado');
    });

    test('retorna Intenso para intensidade 9-10', () {
      expect(rotuloIntensidade(9), 'Intenso');
      expect(rotuloIntensidade(10), 'Intenso');
    });

    test('lança ArgumentError para valores > 10 (inválidos rejeitados)', () {
      expect(() => rotuloIntensidade(11), throwsArgumentError);
      expect(() => rotuloIntensidade(100), throwsArgumentError);
    });

    test('lança ArgumentError para valores < 1 (inválidos rejeitados)', () {
      expect(() => rotuloIntensidade(0), throwsArgumentError);
      expect(() => rotuloIntensidade(-5), throwsArgumentError);
    });
  });
}
