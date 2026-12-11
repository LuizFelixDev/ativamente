import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/exercise_constants.dart';
import '../../core/utils/history_summary.dart';
import '../../models/exercicio.dart';
import '../../models/pessoa.dart';
import '../../models/registro_ativ_dia.dart';
import '../../providers/auth_provider.dart';
import '../../providers/firestore_provider.dart';
import '../../providers/tts_provider.dart';

const _valorProprioHistorico = '__self__';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _selectedAlunoUid = _valorProprioHistorico;
  String _selectedAlunoNome = '';

  bool get _visualizandoAluno => _selectedAlunoUid != _valorProprioHistorico;

  @override
  Widget build(BuildContext context) {
    final userDataAsync = ref.watch(userDataProvider);
    final role = userDataAsync.asData?.value?.role.trim().toLowerCase();
    final isPersonalOuAdmin = papeisAcompanhamentoAlunos.contains(role);

    final historicoAsync = isPersonalOuAdmin && _visualizandoAluno
        ? ref.watch(historicoPorPessoaProvider(_selectedAlunoUid))
        : ref.watch(historicoUsuarioProvider);

    final exercicios =
        ref.watch(exerciciosProvider).asData?.value ?? const <Exercicio>[];
    final mapaExercicios = {for (final e in exercicios) e.id: e.nome};

    final referencia = ref.watch(historicoReferenciaDataProvider)();
    final registros = historicoAsync.asData?.value ?? const <RegistroAtivDia>[];
    final resumo = calcularResumoHistorico(registros, referencia: referencia);

    final screenText = _montarTextoLeitura(
      resumo,
      visualizandoAluno: isPersonalOuAdmin && _visualizandoAluno,
      nomeAluno: _selectedAlunoNome,
    );
    final readScreen = ref.watch(readScreenProvider(screenText));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Histórico e Progresso',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.volume_up, size: 28),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Ler tela',
            onPressed: readScreen,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          if (isPersonalOuAdmin) ...[
            _buildSeletorAlunoCard(context),
            const SizedBox(height: 20),
          ],
          if (historicoAsync.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (historicoAsync.hasError)
            _buildEstadoErro(context)
          else ...[
            _buildResumoSemanalCard(context, resumo),
            const SizedBox(height: 24),
            _buildCabecalhoHistorico(
              context,
              visualizandoAluno: isPersonalOuAdmin && _visualizandoAluno,
              nomeAluno: _selectedAlunoNome,
            ),
            const SizedBox(height: 12),
            if (resumo.gruposPorData.isEmpty)
              _buildEstadoVazio(
                context,
                visualizandoAluno: isPersonalOuAdmin && _visualizandoAluno,
              )
            else
              for (final grupo in resumo.gruposPorData)
                _buildGrupoDia(context, grupo, mapaExercicios),
          ],
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 0) context.go('/home');
          if (index == 2) context.go('/profile');
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Início'),
          BottomNavigationBarItem(icon: Icon(Icons.update), label: 'Progresso'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }

  String _montarTextoLeitura(
    ResumoHistorico resumo, {
    required bool visualizandoAluno,
    required String nomeAluno,
  }) {
    final sujeito = visualizandoAluno && nomeAluno.isNotEmpty
        ? 'Histórico do aluno $nomeAluno.'
        : 'Tela de Histórico e Progresso.';

    if (resumo.totalExercicios == 0) {
      return '$sujeito Nenhum treino concluído registrado ainda.';
    }

    final tempoTotal = formatarTempoAcumulado(resumo.tempoTotalSegundos);
    return '$sujeito Resumo dos últimos 7 dias: ${resumo.diasAtivosSemana} de 7 dias ativos. '
        'Total acumulado: ${resumo.totalExercicios} exercícios concluídos em ${resumo.diasTreinadosTotal} dias treinados, '
        'somando $tempoTotal.';
  }

  Widget _buildSeletorAlunoCard(BuildContext context) {
    final alunosAsync = ref.watch(alunosAcompanhadosProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.primary, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.groups, color: colorScheme.primary, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Acompanhar Aluno',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          alunosAsync.when(
            data: (alunos) => _buildDropdownAlunos(context, alunos),
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(
              'Não foi possível carregar a lista de alunos.',
              style: TextStyle(color: colorScheme.error, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownAlunos(BuildContext context, List<Pessoa> alunos) {
    final idsValidos = {
      _valorProprioHistorico,
      for (final aluno in alunos) aluno.id,
    };
    final valorAtual = idsValidos.contains(_selectedAlunoUid)
        ? _selectedAlunoUid
        : _valorProprioHistorico;

    return DropdownButtonFormField<String>(
      initialValue: valorAtual,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Visualizar histórico de',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(
          value: _valorProprioHistorico,
          child: Text(
            'Meu próprio histórico',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 18),
          ),
        ),
        for (final aluno in alunos)
          DropdownMenuItem(
            value: aluno.id,
            child: Text(
              aluno.nomeLogin.isNotEmpty
                  ? '${aluno.nome} (${aluno.nomeLogin})'
                  : aluno.nome,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
          ),
      ],
      onChanged: (uid) {
        if (uid == null) return;
        setState(() {
          _selectedAlunoUid = uid;
          if (uid == _valorProprioHistorico) {
            _selectedAlunoNome = '';
          } else {
            final aluno = alunos.firstWhere((a) => a.id == uid);
            _selectedAlunoNome = aluno.nome;
          }
        });
      },
    );
  }

  Widget _buildResumoSemanalCard(
    BuildContext context,
    ResumoHistorico resumo,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.primary, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_today, color: colorScheme.primary, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Resumo Semanal',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildMetricaTile(
                context,
                rotulo: 'Dias ativos (7d)',
                valor: '${resumo.diasAtivosSemana} / 7',
                icone: Icons.event_available,
              ),
              _buildMetricaTile(
                context,
                rotulo: 'Exercícios concluídos',
                valor: '${resumo.totalExercicios}',
                icone: Icons.check_circle_outline,
              ),
              _buildMetricaTile(
                context,
                rotulo: 'Tempo acumulado',
                valor: formatarTempoAcumulado(resumo.tempoTotalSegundos),
                icone: Icons.timer_outlined,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Frequência nos últimos 7 dias',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final dia in resumo.diasSemana)
                Expanded(child: _buildDiaIndicador(context, dia)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricaTile(
    BuildContext context, {
    required String rotulo,
    required String valor,
    required IconData icone,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(minWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.primary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 20, color: colorScheme.onPrimaryContainer),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  rotulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            valor,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiaIndicador(BuildContext context, DiaAtividadeResumo dia) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusTexto = dia.ativo
        ? '${dia.nomeDia}: treinou (${dia.quantidadeExercicios} exercício(s))'
        : '${dia.nomeDia}: sem treino';

    return Semantics(
      label: statusTexto,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            dia.siglaDia,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dia.ativo
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              border: Border.all(
                color: dia.ativo ? colorScheme.primary : colorScheme.outline,
                width: 2,
              ),
            ),
            child: Center(
              child: dia.ativo
                  ? Icon(Icons.check, size: 20, color: colorScheme.onPrimary)
                  : Text(
                      '${dia.data.day}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCabecalhoHistorico(
    BuildContext context, {
    required bool visualizandoAluno,
    required String nomeAluno,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final titulo = visualizandoAluno && nomeAluno.isNotEmpty
        ? 'Dias Treinados — $nomeAluno'
        : 'Dias Treinados';

    return Text(
      titulo,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildEstadoVazio(
    BuildContext context, {
    required bool visualizandoAluno,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(
            Icons.history,
            size: 56,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            visualizandoAluno
                ? 'Este aluno ainda não possui treinos concluídos registrados.'
                : 'Nenhum treino concluído ainda. Conclua seu primeiro exercício para acompanhar seu progresso aqui!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoErro(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.error, width: 2),
      ),
      child: Text(
        'Não foi possível carregar o histórico no momento. Tente novamente mais tarde.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: colorScheme.onErrorContainer,
        ),
      ),
    );
  }

  Widget _buildGrupoDia(
    BuildContext context,
    GrupoHistoricoDia grupo,
    Map<String, String> mapaExercicios,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final qtd = grupo.registros.length;
    final tempoDia = formatarTempoAcumulado(grupo.tempoTotalSegundos);

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.event, color: colorScheme.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  grupo.dataLabel,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              Text(
                '$qtd ${qtd == 1 ? 'exercício' : 'exercícios'} • $tempoDia',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final registro in grupo.registros)
            _buildRegistroCard(context, registro, mapaExercicios),
        ],
      ),
    );
  }

  Widget _buildRegistroCard(
    BuildContext context,
    RegistroAtivDia registro,
    Map<String, String> mapaExercicios,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final nomeExercicio =
        mapaExercicios[registro.ownerExercicioId] ??
        (registro.ownerExercicioId.isNotEmpty
            ? registro.ownerExercicioId
            : 'Exercício concluído');

    final duracaoSegs = parseDuracaoSegundos(registro.duracao);
    final duracaoTexto = duracaoSegs > 0
        ? formatarTempoAcumulado(duracaoSegs)
        : (registro.duracao.trim().isNotEmpty ? registro.duracao : 'Não informada');

    final detalhes = <String>[
      if (registro.horaInicio.trim().isNotEmpty) 'Início: ${registro.horaInicio}',
      'Duração: $duracaoTexto',
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: CircleAvatar(
          backgroundColor: colorScheme.primary,
          child: Icon(
            Icons.fitness_center,
            color: colorScheme.onPrimary,
          ),
        ),
        title: Text(
          nomeExercicio,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            detalhes,
            style: TextStyle(
              fontSize: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
