class Categoria {
  final String nome;
  final String icone;

  Categoria({required this.nome, required this.icone});

  factory Categoria.fromJson(Map<String, dynamic> json) {
    return Categoria(nome: json['nome'] ?? '', icone: json['icone'] ?? '');
  }

  Map<String, dynamic> toJson() {
    return {'nome': nome, 'icone': icone};
  }
}

class Tipo {
  final String nome;
  final String icone;

  Tipo({required this.nome, required this.icone});

  factory Tipo.fromJson(Map<String, dynamic> json) {
    return Tipo(nome: json['nome'] ?? '', icone: json['icone'] ?? '');
  }

  Map<String, dynamic> toJson() {
    return {'nome': nome, 'icone': icone};
  }
}

class Exercicio {
  final String id;
  final String codigo;
  final String nome;
  final String descricao;
  final String midia;
  final String gifUrl;
  final String midiaDescricao;
  final bool statusRealizado;
  final Categoria categoria;
  final Tipo tipo;
  final int intensidade;

  Exercicio({
    required this.id,
    this.codigo = '',
    required this.nome,
    required this.descricao,
    required this.midia,
    this.gifUrl = '',
    this.midiaDescricao = '',
    this.statusRealizado = false,
    required this.categoria,
    required this.tipo,
    required this.intensidade,
  }) {
    if (intensidade < 1 || intensidade > 10) {
      throw ArgumentError.value(
        intensidade,
        'intensidade',
        'deve estar entre 1 e 10',
      );
    }
  }

  /// Caminho de asset local ou URL remota efetiva da mídia demonstrativa.
  /// Prioriza [midia] e usa [gifUrl] como fallback para compatibilidade com Firestore.
  String get midiaEfetiva {
    final principal = midia.trim();
    if (principal.isNotEmpty) return principal;
    return gifUrl.trim();
  }

  /// Indica se a mídia efetiva é uma URL remota (`http://` ou `https://`).
  bool get possuiMidiaRemota {
    final fonte = midiaEfetiva.toLowerCase();
    return fonte.startsWith('http://') || fonte.startsWith('https://');
  }

  /// Indica se a mídia efetiva é um asset local empacotado no aplicativo.
  bool get possuiMidiaLocal => midiaEfetiva.isNotEmpty && !possuiMidiaRemota;

  /// Descrição semântica acessível da mídia para leitores de tela e TTS.
  String get descricaoMidiaAcessivel {
    final custom = midiaDescricao.trim();
    if (custom.isNotEmpty) return custom;
    final instrucao = descricao.trim();
    if (instrucao.isNotEmpty) {
      return 'Demonstração visual do exercício $nome. $instrucao';
    }
    return 'Demonstração visual do exercício $nome.';
  }

  factory Exercicio.fromJson(Map<String, dynamic> json, String documentId) {
    final effectiveId = documentId.isNotEmpty
        ? documentId
        : (json['codigo'] ?? '');
    final intensidade = json['intensidade'] as int? ?? 1;
    if (intensidade < 1 || intensidade > 10) {
      throw FormatException(
        'Intensidade inválida: $intensidade. Deve estar entre 1 e 10.',
      );
    }
    return Exercicio(
      id: effectiveId,
      codigo: json['codigo'] ?? effectiveId,
      nome: json['nome'] ?? '',
      descricao: json['descricao'] ?? '',
      midia: json['midia'] ?? '',
      gifUrl: json['gifUrl'] ?? '',
      midiaDescricao: json['midiaDescricao'] ?? '',
      statusRealizado: json['statusRealizado'] ?? false,
      categoria: Categoria.fromJson(json['categoria'] ?? {}),
      tipo: Tipo.fromJson(json['tipo'] ?? {}),
      intensidade: intensidade,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (codigo.isNotEmpty) 'codigo': codigo,
      'nome': nome,
      'descricao': descricao,
      'midia': midia,
      if (gifUrl.isNotEmpty) 'gifUrl': gifUrl,
      if (midiaDescricao.isNotEmpty) 'midiaDescricao': midiaDescricao,
      'statusRealizado': statusRealizado,
      'categoria': categoria.toJson(),
      'tipo': tipo.toJson(),
      'intensidade': intensidade,
    };
  }
}
