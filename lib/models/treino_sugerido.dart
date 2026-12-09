/// Item individual dentro de um [TreinoSugerido], permitindo ao personal
/// definir séries, repetições ou tempo alvo por exercício sem alterar o
/// documento global da coleção `Exercicios`.
class ItemTreinoSugerido {
  final String exercicioId;
  final String exercicioNome;
  final int series;
  final int repeticoes;
  final String tempoAlvo;
  final String observacoes;

  const ItemTreinoSugerido({
    required this.exercicioId,
    this.exercicioNome = '',
    this.series = 0,
    this.repeticoes = 0,
    this.tempoAlvo = '',
    this.observacoes = '',
  });

  ItemTreinoSugerido copyWith({
    String? exercicioId,
    String? exercicioNome,
    int? series,
    int? repeticoes,
    String? tempoAlvo,
    String? observacoes,
  }) {
    return ItemTreinoSugerido(
      exercicioId: exercicioId ?? this.exercicioId,
      exercicioNome: exercicioNome ?? this.exercicioNome,
      series: series ?? this.series,
      repeticoes: repeticoes ?? this.repeticoes,
      tempoAlvo: tempoAlvo ?? this.tempoAlvo,
      observacoes: observacoes ?? this.observacoes,
    );
  }

  /// Resumo legível para o aluno idoso (ex.: "3 séries × 10 rep • 10 min").
  String get resumoPrescricao {
    final partes = <String>[];
    if (series > 0 && repeticoes > 0) {
      partes.add('$series séries × $repeticoes repetições');
    } else if (series > 0) {
      partes.add('$series ${series == 1 ? 'série' : 'séries'}');
    } else if (repeticoes > 0) {
      partes.add('$repeticoes ${repeticoes == 1 ? 'repetição' : 'repetições'}');
    }
    if (tempoAlvo.trim().isNotEmpty) {
      partes.add('Tempo alvo: ${tempoAlvo.trim()}');
    }
    return partes.join(' • ');
  }

  factory ItemTreinoSugerido.fromJson(Map<String, dynamic> json) {
    return ItemTreinoSugerido(
      exercicioId: (json['exercicioId'] ?? json['exercicio_id'] ?? '') as String,
      exercicioNome: (json['exercicioNome'] ?? '') as String,
      series: (json['series'] as num?)?.toInt() ?? 0,
      repeticoes: (json['repeticoes'] as num?)?.toInt() ?? 0,
      tempoAlvo: (json['tempoAlvo'] ?? '') as String,
      observacoes: (json['observacoes'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exercicioId': exercicioId,
      if (exercicioNome.isNotEmpty) 'exercicioNome': exercicioNome,
      'series': series,
      'repeticoes': repeticoes,
      if (tempoAlvo.isNotEmpty) 'tempoAlvo': tempoAlvo,
      if (observacoes.isNotEmpty) 'observacoes': observacoes,
    };
  }
}

class TreinoSugerido {
  final String id;
  final String titulo;
  final int numRepeticao;
  final int numSerie;
  final String tempoMedio;
  final String dificuldade;
  final List<String> exerciciosIds;
  final String alunoUid;
  final String alunoNome;
  final String personalUid;
  final List<ItemTreinoSugerido> itens;

  TreinoSugerido({
    required this.id,
    required this.titulo,
    this.numRepeticao = 0,
    this.numSerie = 0,
    this.tempoMedio = '',
    this.dificuldade = '',
    this.exerciciosIds = const [],
    this.alunoUid = '',
    this.alunoNome = '',
    this.personalUid = '',
    this.itens = const [],
  });

  /// Lista ordenada de IDs de exercícios, priorizando a ordem de [itens]
  /// quando preenchidos e mantendo compatibilidade com [exerciciosIds].
  List<String> get exerciciosOrdenadosIds {
    if (itens.isNotEmpty) {
      return itens.map((item) => item.exercicioId).toList(growable: false);
    }
    return exerciciosIds;
  }

  /// Busca a prescrição específica de um exercício dentro da ficha, se existir.
  ItemTreinoSugerido? itemPorExercicioId(String exercicioId) {
    for (final item in itens) {
      if (item.exercicioId == exercicioId) return item;
    }
    return null;
  }

  factory TreinoSugerido.fromJson(
    Map<String, dynamic> json,
    String documentId,
  ) {
    final rawItens = json['itens'];
    final parsedItens = rawItens is List
        ? rawItens
            .whereType<Map>()
            .map(
              (item) => ItemTreinoSugerido.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : const <ItemTreinoSugerido>[];

    final parsedIds = List<String>.from(json['exercicios_ids'] ?? const []);
    final effectiveIds = parsedIds.isNotEmpty
        ? parsedIds
        : parsedItens.map((item) => item.exercicioId).toList();

    return TreinoSugerido(
      id: documentId,
      titulo: (json['titulo'] ?? '') as String,
      numRepeticao: (json['numRepeticao'] as num?)?.toInt() ?? 0,
      numSerie: (json['numSerie'] as num?)?.toInt() ?? 0,
      tempoMedio: (json['tempoMedio'] ?? '') as String,
      dificuldade: (json['dificuldade'] ?? '') as String,
      exerciciosIds: effectiveIds,
      alunoUid: (json['alunoUid'] ?? '') as String,
      alunoNome: (json['alunoNome'] ?? '') as String,
      personalUid: (json['personalUid'] ?? '') as String,
      itens: parsedItens,
    );
  }

  Map<String, dynamic> toJson() {
    final orderedIds = exerciciosIds.isNotEmpty
        ? exerciciosIds
        : itens.map((item) => item.exercicioId).toList();

    return {
      'titulo': titulo,
      'numRepeticao': numRepeticao,
      'numSerie': numSerie,
      'tempoMedio': tempoMedio,
      'dificuldade': dificuldade,
      'exercicios_ids': orderedIds,
      if (alunoUid.isNotEmpty) 'alunoUid': alunoUid,
      if (alunoNome.isNotEmpty) 'alunoNome': alunoNome,
      if (personalUid.isNotEmpty) 'personalUid': personalUid,
      if (itens.isNotEmpty)
        'itens': itens.map((item) => item.toJson()).toList(),
    };
  }
}
