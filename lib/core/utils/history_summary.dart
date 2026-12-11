import '../../models/registro_ativ_dia.dart';

/// Resumo de um único dia dentro da janela semanal de 7 dias.
class DiaAtividadeResumo {
  final DateTime data;
  final String siglaDia;
  final String nomeDia;
  final int quantidadeExercicios;

  const DiaAtividadeResumo({
    required this.data,
    required this.siglaDia,
    required this.nomeDia,
    required this.quantidadeExercicios,
  });

  bool get ativo => quantidadeExercicios > 0;
}

/// Grupo de registros concluídos em uma mesma data.
class GrupoHistoricoDia {
  final String dataLabel;
  final DateTime? dataOrdenacao;
  final List<RegistroAtivDia> registros;
  final int tempoTotalSegundos;

  const GrupoHistoricoDia({
    required this.dataLabel,
    required this.dataOrdenacao,
    required this.registros,
    required this.tempoTotalSegundos,
  });
}

/// Agregado do histórico geral e do resumo semanal (últimos 7 dias).
class ResumoHistorico {
  final int diasAtivosSemana;
  final int totalExerciciosSemana;
  final int tempoSemanaSegundos;
  final int diasTreinadosTotal;
  final int totalExercicios;
  final int tempoTotalSegundos;
  final List<DiaAtividadeResumo> diasSemana;
  final List<GrupoHistoricoDia> gruposPorData;

  const ResumoHistorico({
    required this.diasAtivosSemana,
    required this.totalExerciciosSemana,
    required this.tempoSemanaSegundos,
    required this.diasTreinadosTotal,
    required this.totalExercicios,
    required this.tempoTotalSegundos,
    required this.diasSemana,
    required this.gruposPorData,
  });
}

const _siglasDias = {
  DateTime.monday: 'Seg',
  DateTime.tuesday: 'Ter',
  DateTime.wednesday: 'Qua',
  DateTime.thursday: 'Qui',
  DateTime.friday: 'Sex',
  DateTime.saturday: 'Sáb',
  DateTime.sunday: 'Dom',
};

const _nomesDias = {
  DateTime.monday: 'Segunda-feira',
  DateTime.tuesday: 'Terça-feira',
  DateTime.wednesday: 'Quarta-feira',
  DateTime.thursday: 'Quinta-feira',
  DateTime.friday: 'Sexta-feira',
  DateTime.saturday: 'Sábado',
  DateTime.sunday: 'Domingo',
};

/// Converte datas nos formatos `DD/MM/AAAA` ou `AAAA-MM-DD` em [DateTime].
DateTime? parseDataRegistro(String raw) {
  final texto = raw.trim();
  if (texto.isEmpty) return null;

  final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(texto);
  if (br != null) {
    final dia = int.parse(br.group(1)!);
    final mes = int.parse(br.group(2)!);
    final ano = int.parse(br.group(3)!);
    final data = DateTime(ano, mes, dia);
    if (data.year == ano && data.month == mes && data.day == dia) {
      return data;
    }
    return null;
  }

  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(texto);
  if (iso != null) {
    final ano = int.parse(iso.group(1)!);
    final mes = int.parse(iso.group(2)!);
    final dia = int.parse(iso.group(3)!);
    final data = DateTime(ano, mes, dia);
    if (data.year == ano && data.month == mes && data.day == dia) {
      return data;
    }
  }
  return null;
}

/// Converte durações (`HH:MM:SS`, `MM:SS`, `15 min`, `90 seg`) para segundos.
int parseDuracaoSegundos(String raw) {
  final texto = raw.trim().toLowerCase();
  if (texto.isEmpty) return 0;

  if (texto.contains(':')) {
    final partes = texto.split(':').map((p) => int.tryParse(p.trim())).toList();
    if (partes.every((p) => p != null && p >= 0)) {
      if (partes.length == 3) {
        return partes[0]! * 3600 + partes[1]! * 60 + partes[2]!;
      }
      if (partes.length == 2) {
        return partes[0]! * 60 + partes[1]!;
      }
    }
  }

  final horasMatch = RegExp(r'(\d+)\s*h').firstMatch(texto);
  final minMatch = RegExp(r'(\d+)\s*min').firstMatch(texto);
  final segMatch = RegExp(r'(\d+)\s*s(eg)?').firstMatch(texto);
  if (horasMatch != null || minMatch != null || segMatch != null) {
    final horas = horasMatch != null ? int.parse(horasMatch.group(1)!) : 0;
    final mins = minMatch != null ? int.parse(minMatch.group(1)!) : 0;
    final segs = segMatch != null ? int.parse(segMatch.group(1)!) : 0;
    return horas * 3600 + mins * 60 + segs;
  }

  final numeroPuro = int.tryParse(texto);
  if (numeroPuro != null && numeroPuro > 0) {
    return numeroPuro * 60;
  }

  return 0;
}

/// Formata um total de segundos de forma legível para o público idoso.
String formatarTempoAcumulado(int totalSegundos) {
  if (totalSegundos <= 0) return '0 min';
  if (totalSegundos < 60) return '$totalSegundos seg';

  final horas = totalSegundos ~/ 3600;
  final minutos = (totalSegundos % 3600) ~/ 60;
  final segundos = totalSegundos % 60;

  if (horas > 0) {
    return minutos > 0 ? '${horas}h ${minutos}min' : '${horas}h';
  }
  if (segundos > 0 && minutos < 10) {
    return '${minutos}min ${segundos}s';
  }
  return '$minutos min';
}

String _chaveData(DateTime data) =>
    '${data.year.toString().padLeft(4, '0')}-${data.month.toString().padLeft(2, '0')}-${data.day.toString().padLeft(2, '0')}';

String _formatarDataBr(DateTime data) =>
    '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year.toString().padLeft(4, '0')}';

/// Calcula o resumo semanal (últimos 7 dias) e o histórico agrupado por data.
ResumoHistorico calcularResumoHistorico(
  List<RegistroAtivDia> registros, {
  DateTime? referencia,
}) {
  final agora = referencia ?? DateTime.now();
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicioJanela = hoje.subtract(const Duration(days: 6));

  final contagemPorDiaSemana = <String, int>{};
  final agrupado = <String, List<RegistroAtivDia>>{};
  final dataOrdenacaoPorChave = <String, DateTime?>{};
  final rotuloPorChave = <String, String>{};

  var totalTempoGeral = 0;
  var totalTempoSemana = 0;
  var totalExerciciosSemana = 0;

  for (final registro in registros) {
    final duracaoSegs = parseDuracaoSegundos(registro.duracao);
    totalTempoGeral += duracaoSegs;

    final dataParsed = parseDataRegistro(registro.data);
    final chave = dataParsed != null
        ? _chaveData(dataParsed)
        : (registro.data.trim().isNotEmpty ? registro.data.trim() : 'Sem data');
    final rotulo = dataParsed != null ? _formatarDataBr(dataParsed) : chave;

    agrupado.putIfAbsent(chave, () => []).add(registro);
    dataOrdenacaoPorChave[chave] = dataParsed;
    rotuloPorChave[chave] = rotulo;

    if (dataParsed != null &&
        !dataParsed.isBefore(inicioJanela) &&
        !dataParsed.isAfter(hoje)) {
      contagemPorDiaSemana[chave] = (contagemPorDiaSemana[chave] ?? 0) + 1;
      totalExerciciosSemana++;
      totalTempoSemana += duracaoSegs;
    }
  }

  final diasSemana = <DiaAtividadeResumo>[];
  var diasAtivosSemana = 0;
  for (var i = 0; i < 7; i++) {
    final dia = inicioJanela.add(Duration(days: i));
    final qtd = contagemPorDiaSemana[_chaveData(dia)] ?? 0;
    if (qtd > 0) diasAtivosSemana++;
    diasSemana.add(
      DiaAtividadeResumo(
        data: dia,
        siglaDia: _siglasDias[dia.weekday] ?? '',
        nomeDia: _nomesDias[dia.weekday] ?? '',
        quantidadeExercicios: qtd,
      ),
    );
  }

  final grupos = agrupado.entries.map((entry) {
    final lista = List<RegistroAtivDia>.from(entry.value)
      ..sort((a, b) => b.horaInicio.compareTo(a.horaInicio));
    final tempoDia = lista.fold<int>(
      0,
      (acc, r) => acc + parseDuracaoSegundos(r.duracao),
    );
    return GrupoHistoricoDia(
      dataLabel: rotuloPorChave[entry.key] ?? entry.key,
      dataOrdenacao: dataOrdenacaoPorChave[entry.key],
      registros: lista,
      tempoTotalSegundos: tempoDia,
    );
  }).toList();

  grupos.sort((a, b) {
    if (a.dataOrdenacao != null && b.dataOrdenacao != null) {
      return b.dataOrdenacao!.compareTo(a.dataOrdenacao!);
    }
    if (a.dataOrdenacao != null) return -1;
    if (b.dataOrdenacao != null) return 1;
    return b.dataLabel.compareTo(a.dataLabel);
  });

  return ResumoHistorico(
    diasAtivosSemana: diasAtivosSemana,
    totalExerciciosSemana: totalExerciciosSemana,
    tempoSemanaSegundos: totalTempoSemana,
    diasTreinadosTotal: grupos.length,
    totalExercicios: registros.length,
    tempoTotalSegundos: totalTempoGeral,
    diasSemana: diasSemana,
    gruposPorData: grupos,
  );
}
