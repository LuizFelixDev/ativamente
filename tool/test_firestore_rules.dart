import 'dart:convert';
import 'dart:io';

/// Valida `firestore.rules` contra o Firebase Firestore Emulator real.
///
/// Execução:
/// ```bash
/// firebase emulators:exec --only firestore --project demo-ativamente \
///   "dart run tool/test_firestore_rules.dart"
/// ```
const _projectId = 'demo-ativamente';
const _host = '127.0.0.1';
const _port = 8080;
const _basePath = '/v1/projects/$_projectId/databases/(default)/documents';

final _client = HttpClient();
int _passed = 0;
int _failed = 0;

/// Gera um JWT não assinado aceito pelo Firestore Emulator (`alg: none`).
String _emulatorJwt({
  required String uid,
  Map<String, dynamic> claims = const {},
}) {
  String b64(Map<String, dynamic> data) =>
      base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');

  final header = {'alg': 'none', 'typ': 'JWT'};
  final payload = <String, dynamic>{
    'iss': 'https://securetoken.google.com/$_projectId',
    'aud': _projectId,
    'sub': uid,
    'user_id': uid,
    'iat': 1700000000,
    'exp': 4102444800,
    ...claims,
  };
  return '${b64(header)}.${b64(payload)}.';
}

Map<String, dynamic> _toFirestoreValue(dynamic value) {
  if (value == null) return {'nullValue': null};
  if (value is bool) return {'booleanValue': value};
  if (value is int) return {'integerValue': value.toString()};
  if (value is double) return {'doubleValue': value};
  if (value is String) return {'stringValue': value};
  if (value is List) {
    return {
      'arrayValue': {'values': value.map(_toFirestoreValue).toList()},
    };
  }
  if (value is Map<String, dynamic>) {
    return {
      'mapValue': {
        'fields': value.map((k, v) => MapEntry(k, _toFirestoreValue(v))),
      },
    };
  }
  throw ArgumentError('Tipo não suportado: ${value.runtimeType}');
}

Map<String, dynamic> _docBody(Map<String, dynamic> fields) => {
  'fields': fields.map((k, v) => MapEntry(k, _toFirestoreValue(v))),
};

Future<int> _request(
  String method,
  String docPath, {
  String? bearerToken,
  Map<String, dynamic>? fields,
  String? query,
}) async {
  final path = '$_basePath/$docPath${query != null ? '?$query' : ''}';
  final uri = Uri.http('$_host:$_port', '$_basePath/$docPath', {
    if (query != null)
      for (final part in query.split('&'))
        part.split('=')[0]: part.split('=')[1],
  });
  final req = await _client.openUrl(method, uri);
  if (bearerToken != null) {
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearerToken');
  }
  if (fields != null) {
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(_docBody(fields)));
  }
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  if (res.statusCode >= 500) {
    stderr.writeln('ERRO 5xx em $method $path: $body');
  }
  return res.statusCode;
}

Future<void> _seedDoc(String docPath, Map<String, dynamic> fields) async {
  final status = await _request(
    'PATCH',
    docPath,
    bearerToken: 'owner',
    fields: fields,
  );
  if (status < 200 || status >= 300) {
    throw StateError('Falha ao semear $docPath (HTTP $status)');
  }
}

Future<void> _expectAllowed(String name, Future<int> Function() action) async {
  final status = await action();
  if (status >= 200 && status < 300) {
    _passed++;
    stdout.writeln('  [OK] $name (HTTP $status)');
  } else {
    _failed++;
    stderr.writeln('  [FALHA] $name — esperado 2xx, obtido HTTP $status');
  }
}

Future<void> _expectDenied(String name, Future<int> Function() action) async {
  final status = await action();
  if (status == 403 || status == 401) {
    _passed++;
    stdout.writeln('  [OK] $name (negado HTTP $status)');
  } else {
    _failed++;
    stderr.writeln('  [FALHA] $name — esperado 401/403, obtido HTTP $status');
  }
}

Map<String, dynamic> _exercicioValido({
  String codigo = 'ex-01',
  String nome = 'Caminhada Leve',
  int intensidade = 3,
}) => {
  'codigo': codigo,
  'nome': nome,
  'descricao': 'Caminhada em passo confortável.',
  'midia': '',
  'intensidade': intensidade,
  'categoria': {'nome': 'Coracao', 'icone': 'favorite'},
  'tipo': {'nome': 'Cardio', 'icone': 'directions_walk'},
};

Map<String, dynamic> _treinoValido({String? alunoUid}) => {
  'titulo': 'Treino Mobilidade',
  'exercicios_ids': ['ex-01'],
  'numRepeticao': 10,
  'numSerie': 3,
  'tempoMedio': '15 min',
  'dificuldade': 'Leve',
  'alunoUid': ?alunoUid,
};

Map<String, dynamic> _registroValido(String ownerUid) => {
  'data': '2026-12-11',
  'horaInicio': '09:00',
  'duracao': '00:15:00',
  'ownerPessoa_id': ownerUid,
  'ownerExercicio_id': 'ex-01',
  'ownerTreinoSugerido_id': '',
};

Future<void> main() async {
  stdout.writeln('=== Validação das Regras Firestore no Emulador ===');

  // Perfis semeados com privilégio owner (bypass administrativo do emulador)
  await _seedDoc('Pessoas/uid-idoso', {
    'nome': 'Dona Maria',
    'role': 'idoso',
    'email': 'maria@teste.com',
  });
  await _seedDoc('Pessoas/uid-outro-idoso', {
    'nome': 'Seu João',
    'role': 'idoso',
    'email': 'joao@teste.com',
  });
  await _seedDoc('Pessoas/uid-personal', {
    'nome': 'Personal Carla',
    'role': 'personal',
    'email': 'carla@teste.com',
  });
  await _seedDoc('Pessoas/uid-trainer', {
    'nome': 'Trainer Bruno',
    'role': 'trainer',
    'email': 'bruno@teste.com',
  });
  await _seedDoc('Pessoas/uid-admin', {
    'nome': 'Admin Labican',
    'role': 'admin',
    'email': 'admin@teste.com',
  });
  await _seedDoc('Exercicios/ex-base', _exercicioValido(codigo: 'ex-base'));
  await _seedDoc('TreinosSugeridos/treino-global', _treinoValido());
  await _seedDoc(
    'TreinosSugeridos/treino-maria',
    _treinoValido(alunoUid: 'uid-idoso'),
  );
  await _seedDoc(
    'TreinosSugeridos/treino-joao',
    _treinoValido(alunoUid: 'uid-outro-idoso'),
  );
  await _seedDoc(
    'RegistrosAtivDia/reg-maria',
    _registroValido('uid-idoso'),
  );
  await _seedDoc(
    'RegistrosAtivDia/reg-joao',
    _registroValido('uid-outro-idoso'),
  );

  final tokIdoso = _emulatorJwt(uid: 'uid-idoso');
  final tokPersonal = _emulatorJwt(uid: 'uid-personal');
  final tokTrainer = _emulatorJwt(uid: 'uid-trainer');
  final tokAdmin = _emulatorJwt(uid: 'uid-admin');
  final tokNovoIdoso = _emulatorJwt(uid: 'uid-novo-idoso');

  // 1. Exercicios
  stdout.writeln('\n[Exercicios]');
  await _expectDenied(
    'Não autenticado não lê Exercicios',
    () => _request('GET', 'Exercicios/ex-base'),
  );
  await _expectAllowed(
    'Idoso lê Exercicios',
    () => _request('GET', 'Exercicios/ex-base', bearerToken: tokIdoso),
  );
  await _expectDenied(
    'Idoso não cria Exercicio',
    () => _request(
      'PATCH',
      'Exercicios/ex-idoso',
      bearerToken: tokIdoso,
      fields: _exercicioValido(codigo: 'ex-idoso'),
    ),
  );
  await _expectDenied(
    'Idoso não atualiza Exercicio',
    () => _request(
      'PATCH',
      'Exercicios/ex-base',
      bearerToken: tokIdoso,
      fields: _exercicioValido(codigo: 'ex-base', nome: 'Alterado'),
    ),
  );
  await _expectDenied(
    'Idoso não exclui Exercicio',
    () => _request('DELETE', 'Exercicios/ex-base', bearerToken: tokIdoso),
  );
  await _expectAllowed(
    'Personal cria Exercicio válido',
    () => _request(
      'PATCH',
      'Exercicios/ex-personal',
      bearerToken: tokPersonal,
      fields: _exercicioValido(codigo: 'ex-personal'),
    ),
  );
  await _expectDenied(
    'Personal não cria Exercicio com intensidade inválida (11)',
    () => _request(
      'PATCH',
      'Exercicios/ex-invalido',
      bearerToken: tokPersonal,
      fields: _exercicioValido(codigo: 'ex-invalido', intensidade: 11),
    ),
  );
  await _expectAllowed(
    'Personal atualiza Exercicio preservando codigo imutável',
    () => _request(
      'PATCH',
      'Exercicios/ex-personal',
      bearerToken: tokPersonal,
      fields: _exercicioValido(codigo: 'ex-personal', nome: 'Caminhada Guiada'),
    ),
  );
  await _expectDenied(
    'Personal não altera campo imutável codigo',
    () => _request(
      'PATCH',
      'Exercicios/ex-personal',
      bearerToken: tokPersonal,
      fields: _exercicioValido(codigo: 'outro-codigo'),
    ),
  );
  await _expectAllowed(
    'Trainer (alias legado) exclui Exercicio',
    () => _request('DELETE', 'Exercicios/ex-personal', bearerToken: tokTrainer),
  );
  await _expectAllowed(
    'Admin cria e exclui Exercicio',
    () async {
      final c = await _request(
        'PATCH',
        'Exercicios/ex-admin',
        bearerToken: tokAdmin,
        fields: _exercicioValido(codigo: 'ex-admin'),
      );
      if (c < 200 || c >= 300) return c;
      return _request('DELETE', 'Exercicios/ex-admin', bearerToken: tokAdmin);
    },
  );

  // 2. TreinosSugeridos
  stdout.writeln('\n[TreinosSugeridos]');
  await _expectDenied(
    'Não autenticado não lê TreinosSugeridos',
    () => _request('GET', 'TreinosSugeridos/treino-global'),
  );
  await _expectAllowed(
    'Idoso lê treino sugerido global',
    () => _request(
      'GET',
      'TreinosSugeridos/treino-global',
      bearerToken: tokIdoso,
    ),
  );
  await _expectAllowed(
    'Idoso lê treino atribuído ao seu UID',
    () => _request(
      'GET',
      'TreinosSugeridos/treino-maria',
      bearerToken: tokIdoso,
    ),
  );
  await _expectDenied(
    'Idoso não lê treino atribuído a outro aluno',
    () => _request(
      'GET',
      'TreinosSugeridos/treino-joao',
      bearerToken: tokIdoso,
    ),
  );
  await _expectDenied(
    'Idoso não cria TreinoSugerido',
    () => _request(
      'PATCH',
      'TreinosSugeridos/treino-idoso',
      bearerToken: tokIdoso,
      fields: _treinoValido(alunoUid: 'uid-idoso'),
    ),
  );
  await _expectDenied(
    'Idoso não edita TreinoSugerido',
    () => _request(
      'PATCH',
      'TreinosSugeridos/treino-maria',
      bearerToken: tokIdoso,
      fields: _treinoValido(alunoUid: 'uid-idoso'),
    ),
  );
  await _expectDenied(
    'Idoso não exclui TreinoSugerido',
    () => _request(
      'DELETE',
      'TreinosSugeridos/treino-maria',
      bearerToken: tokIdoso,
    ),
  );
  await _expectAllowed(
    'Personal cria, edita e exclui TreinoSugerido',
    () async {
      final c = await _request(
        'PATCH',
        'TreinosSugeridos/treino-personal',
        bearerToken: tokPersonal,
        fields: _treinoValido(alunoUid: 'uid-idoso'),
      );
      if (c < 200 || c >= 300) return c;
      final u = await _request(
        'PATCH',
        'TreinosSugeridos/treino-personal',
        bearerToken: tokPersonal,
        fields: {
          ..._treinoValido(alunoUid: 'uid-idoso'),
          'titulo': 'Treino Atualizado',
        },
      );
      if (u < 200 || u >= 300) return u;
      return _request(
        'DELETE',
        'TreinosSugeridos/treino-personal',
        bearerToken: tokPersonal,
      );
    },
  );
  await _expectAllowed(
    'Admin cria e exclui TreinoSugerido',
    () async {
      final c = await _request(
        'PATCH',
        'TreinosSugeridos/treino-admin',
        bearerToken: tokAdmin,
        fields: _treinoValido(),
      );
      if (c < 200 || c >= 300) return c;
      return _request(
        'DELETE',
        'TreinosSugeridos/treino-admin',
        bearerToken: tokAdmin,
      );
    },
  );

  // 3. Pessoas
  stdout.writeln('\n[Pessoas]');
  await _expectAllowed(
    'Idoso lê próprio perfil',
    () => _request('GET', 'Pessoas/uid-idoso', bearerToken: tokIdoso),
  );
  await _expectDenied(
    'Idoso não lê perfil de outro usuário',
    () => _request('GET', 'Pessoas/uid-outro-idoso', bearerToken: tokIdoso),
  );
  await _expectAllowed(
    'Idoso cria próprio perfil com papel idoso',
    () => _request(
      'PATCH',
      'Pessoas/uid-novo-idoso',
      bearerToken: tokNovoIdoso,
      fields: {'nome': 'Novo Idoso', 'role': 'idoso'},
    ),
  );
  await _expectDenied(
    'Idoso não cria perfil com escalada de privilégio (role: admin)',
    () => _request(
      'PATCH',
      'Pessoas/uid-escalada',
      bearerToken: _emulatorJwt(uid: 'uid-escalada'),
      fields: {'nome': 'Invasor', 'role': 'admin'},
    ),
  );
  await _expectDenied(
    'Idoso não cria perfil com escalada de privilégio (role: personal)',
    () => _request(
      'PATCH',
      'Pessoas/uid-escalada-personal',
      bearerToken: _emulatorJwt(uid: 'uid-escalada-personal'),
      fields: {'nome': 'Invasor Personal', 'role': 'personal'},
    ),
  );
  await _expectAllowed(
    'Idoso atualiza próprio perfil mantendo role',
    () => _request(
      'PATCH',
      'Pessoas/uid-idoso',
      bearerToken: tokIdoso,
      fields: {'nome': 'Dona Maria Silva', 'role': 'idoso', 'cidade': 'Natal'},
    ),
  );
  await _expectDenied(
    'Idoso não pode promover próprio role para personal',
    () => _request(
      'PATCH',
      'Pessoas/uid-idoso',
      bearerToken: tokIdoso,
      fields: {'nome': 'Dona Maria', 'role': 'personal'},
    ),
  );
  await _expectDenied(
    'Idoso não atualiza perfil de terceiro',
    () => _request(
      'PATCH',
      'Pessoas/uid-outro-idoso',
      bearerToken: tokIdoso,
      fields: {'nome': 'Hackeado', 'role': 'idoso'},
    ),
  );
  await _expectDenied(
    'Idoso não exclui perfil de terceiro',
    () => _request('DELETE', 'Pessoas/uid-outro-idoso', bearerToken: tokIdoso),
  );
  await _expectAllowed(
    'Idoso exclui próprio perfil (LGPD)',
    () => _request(
      'DELETE',
      'Pessoas/uid-novo-idoso',
      bearerToken: tokNovoIdoso,
    ),
  );
  await _expectAllowed(
    'Personal lê perfil de aluno',
    () => _request('GET', 'Pessoas/uid-idoso', bearerToken: tokPersonal),
  );
  await _expectDenied(
    'Personal não altera perfil de aluno',
    () => _request(
      'PATCH',
      'Pessoas/uid-idoso',
      bearerToken: tokPersonal,
      fields: {'nome': 'Alterado pelo personal', 'role': 'idoso'},
    ),
  );
  await _expectDenied(
    'Personal não exclui perfil de aluno',
    () => _request('DELETE', 'Pessoas/uid-idoso', bearerToken: tokPersonal),
  );
  await _expectAllowed(
    'Admin atualiza role de outro usuário',
    () => _request(
      'PATCH',
      'Pessoas/uid-outro-idoso',
      bearerToken: tokAdmin,
      fields: {'nome': 'Seu João', 'role': 'idoso', 'cidade': 'Natal'},
    ),
  );

  // 4. RegistrosAtivDia
  stdout.writeln('\n[RegistrosAtivDia]');
  await _expectAllowed(
    'Idoso lê próprio RegistroAtivDia',
    () => _request('GET', 'RegistrosAtivDia/reg-maria', bearerToken: tokIdoso),
  );
  await _expectDenied(
    'Idoso não lê RegistroAtivDia de terceiro',
    () => _request('GET', 'RegistrosAtivDia/reg-joao', bearerToken: tokIdoso),
  );
  await _expectAllowed(
    'Idoso cria próprio RegistroAtivDia',
    () => _request(
      'PATCH',
      'RegistrosAtivDia/reg-maria-novo',
      bearerToken: tokIdoso,
      fields: _registroValido('uid-idoso'),
    ),
  );
  await _expectDenied(
    'Idoso não cria RegistroAtivDia em nome de outro usuário',
    () => _request(
      'PATCH',
      'RegistrosAtivDia/reg-forjado',
      bearerToken: tokIdoso,
      fields: _registroValido('uid-outro-idoso'),
    ),
  );
  await _expectAllowed(
    'Idoso atualiza próprio RegistroAtivDia mantendo ownerPessoa_id',
    () => _request(
      'PATCH',
      'RegistrosAtivDia/reg-maria-novo',
      bearerToken: tokIdoso,
      fields: {..._registroValido('uid-idoso'), 'duracao': '00:20:00'},
    ),
  );
  await _expectDenied(
    'Idoso não transfere ownerPessoa_id em update',
    () => _request(
      'PATCH',
      'RegistrosAtivDia/reg-maria-novo',
      bearerToken: tokIdoso,
      fields: _registroValido('uid-outro-idoso'),
    ),
  );
  await _expectDenied(
    'Idoso não exclui RegistroAtivDia de terceiro',
    () =>
        _request('DELETE', 'RegistrosAtivDia/reg-joao', bearerToken: tokIdoso),
  );
  await _expectAllowed(
    'Idoso exclui próprio RegistroAtivDia',
    () => _request(
      'DELETE',
      'RegistrosAtivDia/reg-maria-novo',
      bearerToken: tokIdoso,
    ),
  );
  await _expectAllowed(
    'Personal lê RegistroAtivDia do aluno',
    () =>
        _request('GET', 'RegistrosAtivDia/reg-maria', bearerToken: tokPersonal),
  );
  await _expectDenied(
    'Personal não sobrescreve RegistroAtivDia de aluno',
    () => _request(
      'PATCH',
      'RegistrosAtivDia/reg-maria',
      bearerToken: tokPersonal,
      fields: {..._registroValido('uid-idoso'), 'duracao': '00:99:00'},
    ),
  );
  await _expectDenied(
    'Personal não exclui RegistroAtivDia de aluno',
    () => _request(
      'DELETE',
      'RegistrosAtivDia/reg-maria',
      bearerToken: tokPersonal,
    ),
  );
  await _expectAllowed(
    'Admin cria e exclui RegistroAtivDia',
    () async {
      final c = await _request(
        'PATCH',
        'RegistrosAtivDia/reg-admin',
        bearerToken: tokAdmin,
        fields: _registroValido('uid-idoso'),
      );
      if (c < 200 || c >= 300) return c;
      return _request(
        'DELETE',
        'RegistrosAtivDia/reg-admin',
        bearerToken: tokAdmin,
      );
    },
  );

  // 5. Default Deny
  stdout.writeln('\n[Default Deny]');
  await _expectDenied(
    'Coleção não mapeada é negada até para admin (read)',
    () => _request('GET', 'ColecaoSecreta/doc1', bearerToken: tokAdmin),
  );
  await _expectDenied(
    'Coleção não mapeada é negada até para admin (write)',
    () => _request(
      'PATCH',
      'ColecaoSecreta/doc1',
      bearerToken: tokAdmin,
      fields: {'chave': 'valor'},
    ),
  );

  _client.close();
  stdout.writeln('\n=== Resultado: $_passed passaram, $_failed falharam ===');
  if (_failed > 0) {
    exitCode = 1;
  }
}
