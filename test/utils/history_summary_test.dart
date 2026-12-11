import 'package:flutter_test/flutter_test.dart';

import 'package:app_academia/core/utils/history_summary.dart';
import 'package:app_academia/models/registro_ativ_dia.dart';

void main() {
  group('history_summary — parsers e formatação', () {
    test('parseDataRegistro aceita DD/MM/AAAA e AAAA-MM-DD e rejeita inválidas', () {
      expect(parseDataRegistro('11/12/2026'), DateTime(2026, 12, 11));
      expect(parseDataRegistro('2026-12-09'), DateTime(2026, 12, 9));
      expect(parseDataRegistro('31/02/2026'), isNull);
      expect(parseDataRegistro(''), isNull);
    });

    test('parseDuracaoSegundos converte HH:MM:SS, MM:SS e formatos textuais', () {
      expect(parseDuracaoSegundos('00:15:00'), 900);
      expect(parseDuracaoSegundos('01:10:30'), 4230);
      expect(parseDuracaoSegundos('12:30'), 750);
      expect(parseDuracaoSegundos('20 min'), 1200);
      expect(parseDuracaoSegundos('45 seg'), 45);
      expect(parseDuracaoSegundos('1h 15min'), 4500);
      expect(parseDuracaoSegundos(''), 0);
    });

    test('formatarTempoAcumulado gera texto amigável em PT-BR', () {
      expect(formatarTempoAcumulado(0), '0 min');
      expect(formatarTempoAcumulado(45), '45 seg');
      expect(formatarTempoAcumulado(900), '15 min');
      expect(formatarTempoAcumulado(3600), '1h');
      expect(formatarTempoAcumulado(4500), '1h 15min');
    });
  });

  group('calcularResumoHistorico', () {
    test('retorna zeros e 7 dias inativos quando a lista está vazia', () {
      final resumo = calcularResumoHistorico(
        const [],
        referencia: DateTime(2026, 12, 11),
      );

      expect(resumo.diasAtivosSemana, 0);
      expect(resumo.totalExercicios, 0);
      expect(resumo.tempoTotalSegundos, 0);
      expect(resumo.diasSemana, hasLength(7));
      expect(resumo.diasSemana.every((d) => !d.ativo), isTrue);
      expect(resumo.gruposPorData, isEmpty);
    });

    test('calcula dias ativos nos últimos 7 dias, acumula tempo e agrupa por data decrescente', () {
      final registros = [
        RegistroAtivDia(
          id: 'r1',
          data: '11/12/2026',
          horaInicio: '08:00',
          duracao: '00:15:00',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-1',
          ownerTreinoSugeridoId: '',
        ),
        RegistroAtivDia(
          id: 'r2',
          data: '11/12/2026',
          horaInicio: '08:30',
          duracao: '00:10:00',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-2',
          ownerTreinoSugeridoId: '',
        ),
        RegistroAtivDia(
          id: 'r3',
          data: '08/12/2026',
          horaInicio: '09:00',
          duracao: '20 min',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-1',
          ownerTreinoSugeridoId: '',
        ),
        // Fora da janela de 7 dias, mas conta no acumulado geral
        RegistroAtivDia(
          id: 'r4',
          data: '01/12/2026',
          horaInicio: '07:45',
          duracao: '00:30:00',
          ownerPessoaId: 'u1',
          ownerExercicioId: 'ex-2',
          ownerTreinoSugeridoId: '',
        ),
      ];

      final resumo = calcularResumoHistorico(
        registros,
        referencia: DateTime(2026, 12, 11),
      );

      expect(resumo.diasAtivosSemana, 2); // 08/12 e 11/12
      expect(resumo.totalExerciciosSemana, 3);
      expect(resumo.tempoSemanaSegundos, 45 * 60);
      expect(resumo.diasTreinadosTotal, 3);
      expect(resumo.totalExercicios, 4);
      expect(resumo.tempoTotalSegundos, 75 * 60);

      expect(
        resumo.gruposPorData.map((g) => g.dataLabel).toList(),
        ['11/12/2026', '08/12/2026', '01/12/2026'],
      );
      expect(resumo.gruposPorData.first.registros.first.id, 'r2');
    });
  });
}

