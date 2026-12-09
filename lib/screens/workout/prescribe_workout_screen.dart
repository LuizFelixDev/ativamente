import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/exercise_constants.dart';
import '../../core/utils/intensity.dart';
import '../../models/exercicio.dart';
import '../../models/pessoa.dart';
import '../../models/treino_sugerido.dart';
import '../../providers/auth_provider.dart';
import '../../providers/firestore_provider.dart';
import '../../providers/tts_provider.dart';

const _dificuldades = ['Leve', 'Moderado', 'Intenso'];

void _voltar(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/profile');
  }
}

class _DraftItem {
  _DraftItem({
    required this.exercicioId,
    required this.exercicioNome,
    int series = 3,
    int repeticoes = 10,
    String tempoAlvo = '',
  }) : seriesController = TextEditingController(
         text: series > 0 ? '$series' : '',
       ),
       repeticoesController = TextEditingController(
         text: repeticoes > 0 ? '$repeticoes' : '',
       ),
       tempoAlvoController = TextEditingController(text: tempoAlvo);

  final String exercicioId;
  final String exercicioNome;
  final TextEditingController seriesController;
  final TextEditingController repeticoesController;
  final TextEditingController tempoAlvoController;

  ItemTreinoSugerido toModel() {
    return ItemTreinoSugerido(
      exercicioId: exercicioId,
      exercicioNome: exercicioNome,
      series: int.tryParse(seriesController.text.trim()) ?? 0,
      repeticoes: int.tryParse(repeticoesController.text.trim()) ?? 0,
      tempoAlvo: tempoAlvoController.text.trim(),
    );
  }

  void dispose() {
    seriesController.dispose();
    repeticoesController.dispose();
    tempoAlvoController.dispose();
  }
}

class PrescribeWorkoutScreen extends ConsumerStatefulWidget {
  const PrescribeWorkoutScreen({super.key});

  @override
  ConsumerState<PrescribeWorkoutScreen> createState() =>
      _PrescribeWorkoutScreenState();
}

class _PrescribeWorkoutScreenState
    extends ConsumerState<PrescribeWorkoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _tempoMedioController = TextEditingController();

  String? _selectedAlunoUid;
  String _selectedAlunoNome = '';
  String _selectedDificuldade = 'Leve';
  String _editingTreinoId = '';
  final List<_DraftItem> _itens = [];
  bool _isSaving = false;

  @override
  void dispose() {
    _tituloController.dispose();
    _tempoMedioController.dispose();
    for (final item in _itens) {
      item.dispose();
    }
    super.dispose();
  }

  void _limparFormulario({bool manterAluno = true}) {
    setState(() {
      _editingTreinoId = '';
      _tituloController.clear();
      _tempoMedioController.clear();
      _selectedDificuldade = 'Leve';
      for (final item in _itens) {
        item.dispose();
      }
      _itens.clear();
      if (!manterAluno) {
        _selectedAlunoUid = null;
        _selectedAlunoNome = '';
      }
    });
  }

  void _carregarTreinoParaEdicao(
    TreinoSugerido treino,
    List<Exercicio> catalogo,
  ) {
    final mapaExercicios = {for (final e in catalogo) e.id: e};
    setState(() {
      _editingTreinoId = treino.id;
      _tituloController.text = treino.titulo;
      _tempoMedioController.text = treino.tempoMedio;
      _selectedDificuldade = _dificuldades.contains(treino.dificuldade)
          ? treino.dificuldade
          : 'Leve';

      for (final item in _itens) {
        item.dispose();
      }
      _itens.clear();

      if (treino.itens.isNotEmpty) {
        for (final item in treino.itens) {
          final nome = item.exercicioNome.isNotEmpty
              ? item.exercicioNome
              : (mapaExercicios[item.exercicioId]?.nome ?? item.exercicioId);
          _itens.add(
            _DraftItem(
              exercicioId: item.exercicioId,
              exercicioNome: nome,
              series: item.series,
              repeticoes: item.repeticoes,
              tempoAlvo: item.tempoAlvo,
            ),
          );
        }
      } else {
        for (final id in treino.exerciciosIds) {
          final nome = mapaExercicios[id]?.nome ?? id;
          _itens.add(
            _DraftItem(
              exercicioId: id,
              exercicioNome: nome,
              series: treino.numSerie,
              repeticoes: treino.numRepeticao,
              tempoAlvo: treino.tempoMedio,
            ),
          );
        }
      }
    });
  }

  void _moverItem(int index, int delta) {
    final destino = index + delta;
    if (destino < 0 || destino >= _itens.length) return;
    setState(() {
      final item = _itens.removeAt(index);
      _itens.insert(destino, item);
    });
  }

  void _removerItem(int index) {
    setState(() {
      final removido = _itens.removeAt(index);
      removido.dispose();
    });
  }

  Future<void> _abrirSeletorExercicio(List<Exercicio> catalogo) async {
    final escolhido = await showModalBottomSheet<Exercicio>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Selecionar Exercício do Catálogo',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                if (catalogo.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Nenhum exercício cadastrado no catálogo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: catalogo.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final exercicio = catalogo[index];
                        return Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            title: Text(
                              exercicio.nome,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${exercicio.categoria.nome} • ${rotuloIntensidade(exercicio.intensidade)}',
                              style: const TextStyle(fontSize: 15),
                            ),
                            trailing: Icon(
                              Icons.add_circle,
                              color: colorScheme.primary,
                              size: 32,
                            ),
                            onTap: () => Navigator.of(sheetContext).pop(exercicio),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (escolhido != null && mounted) {
      setState(() {
        _itens.add(
          _DraftItem(
            exercicioId: escolhido.id,
            exercicioNome: escolhido.nome,
          ),
        );
      });
    }
  }

  Future<void> _salvarTreino() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    if (_selectedAlunoUid == null || _selectedAlunoUid!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione um aluno idoso para o treino.')),
      );
      return;
    }

    if (_itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Adicione pelo menos um exercício à ficha de treino.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final itensModelo = _itens.map((draft) => draft.toModel()).toList();
      final primeiraSerie = itensModelo.firstWhere(
        (i) => i.series > 0,
        orElse: () => itensModelo.first,
      );
      final primeiraRepeticao = itensModelo.firstWhere(
        (i) => i.repeticoes > 0,
        orElse: () => itensModelo.first,
      );
      final personalUid = ref.read(userDataProvider).value?.id ?? '';

      final treino = TreinoSugerido(
        id: _editingTreinoId,
        titulo: _tituloController.text.trim(),
        numSerie: primeiraSerie.series,
        numRepeticao: primeiraRepeticao.repeticoes,
        tempoMedio: _tempoMedioController.text.trim(),
        dificuldade: _selectedDificuldade,
        exerciciosIds: itensModelo.map((i) => i.exercicioId).toList(),
        alunoUid: _selectedAlunoUid!,
        alunoNome: _selectedAlunoNome,
        personalUid: personalUid,
        itens: itensModelo,
      );

      await ref.read(salvarTreinoSugeridoProvider)(treino);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _editingTreinoId.isEmpty
                  ? 'Treino sugerido prescrito com sucesso!'
                  : 'Treino sugerido atualizado com sucesso!',
              style: const TextStyle(fontSize: 18),
            ),
          ),
        );
        _limparFormulario(manterAluno: true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao salvar treino sugerido: $e',
              style: const TextStyle(fontSize: 18),
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _excluirTreino(TreinoSugerido treino) async {
    try {
      await ref.read(excluirTreinoSugeridoProvider)(treino.id);
      if (_editingTreinoId == treino.id) {
        _limparFormulario(manterAluno: true);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Treino sugerido excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao excluir treino: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pessoaAsync = ref.watch(userDataProvider);
    final colorScheme = Theme.of(context).colorScheme;

    const screenText =
        'Tela de prescrição de treinos sugeridos. Selecione um aluno idoso, defina o título, adicione exercícios do catálogo na ordem desejada com séries, repetições ou tempo alvo e salve.';
    final readScreen = ref.watch(readScreenProvider(screenText));

    if (pessoaAsync.isLoading) {
      return Scaffold(
        appBar: _buildAppBar(context, readScreen),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final role = pessoaAsync.value?.role.trim().toLowerCase();
    if (!papeisPrescritoresTreino.contains(role)) {
      return Scaffold(
        appBar: _buildAppBar(context, readScreen),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Você não tem permissão para prescrever treinos sugeridos.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
      );
    }

    final alunosAsync = ref.watch(alunosIdososProvider);
    final catalogoAsync = ref.watch(exerciciosProvider);
    final catalogo = catalogoAsync.value ?? const <Exercicio>[];

    return Scaffold(
      appBar: _buildAppBar(context, readScreen),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              '1. Selecione o aluno idoso',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            alunosAsync.when(
              data: (alunos) => _buildSeletorAluno(alunos),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text(
                'Não foi possível carregar os alunos cadastrados.',
                style: TextStyle(color: colorScheme.error, fontSize: 18),
              ),
            ),
            if (_selectedAlunoUid != null && _selectedAlunoUid!.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildFichasExistentesAluno(_selectedAlunoUid!, catalogo),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _editingTreinoId.isEmpty
                        ? '2. Dados da nova ficha'
                        : '2. Editando ficha selecionada',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                if (_editingTreinoId.isNotEmpty)
                  TextButton(
                    onPressed: () => _limparFormulario(manterAluno: true),
                    child: const Text('Nova ficha'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tituloController,
              decoration: const InputDecoration(
                labelText: 'Título do treino',
                hintText: 'Ex.: Treino Matinal Leve',
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 18),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Informe o título do treino';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedDificuldade,
                    decoration: const InputDecoration(
                      labelText: 'Dificuldade',
                      border: OutlineInputBorder(),
                    ),
                    items: _dificuldades
                        .map(
                          (dif) => DropdownMenuItem(
                            value: dif,
                            child: Text(dif, style: const TextStyle(fontSize: 18)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedDificuldade = value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _tempoMedioController,
                    decoration: const InputDecoration(
                      labelText: 'Tempo médio',
                      hintText: 'Ex.: 20 min',
                      border: OutlineInputBorder(),
                    ),
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              '3. Exercícios da ficha (ordem de execução)',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.add),
              label: const Text(
                'Adicionar exercício do catálogo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              onPressed: () => _abrirSeletorExercicio(catalogo),
            ),
            const SizedBox(height: 16),
            if (_itens.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: const Text(
                  'Nenhum exercício adicionado ainda. Toque no botão acima para montar a ficha a partir do catálogo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              )
            else
              for (var i = 0; i < _itens.length; i++)
                _buildItemCard(context, i, _itens[i]),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _isSaving ? null : _salvarTreino,
              icon: _isSaving
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : const Icon(Icons.save),
              label: Text(
                _editingTreinoId.isEmpty
                    ? 'Salvar Treino Sugerido'
                    : 'Atualizar Treino Sugerido',
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context, VoidCallback readScreen) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios),
        tooltip: 'Voltar',
        onPressed: () => _voltar(context),
      ),
      title: const Text(
        'Prescrever Treino',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.volume_up, size: 28),
          tooltip: 'Ler tela',
          onPressed: readScreen,
        ),
      ],
    );
  }

  Widget _buildSeletorAluno(List<Pessoa> alunos) {
    if (alunos.isEmpty) {
      return const Text(
        'Nenhum aluno idoso cadastrado ainda.',
        style: TextStyle(fontSize: 18),
      );
    }

    final valorAtual = alunos.any((a) => a.id == _selectedAlunoUid)
        ? _selectedAlunoUid
        : null;

    return DropdownButtonFormField<String>(
      initialValue: valorAtual,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Aluno idoso',
        hintText: 'Escolha o aluno',
        border: OutlineInputBorder(),
      ),
      items: alunos
          .map(
            (aluno) => DropdownMenuItem(
              value: aluno.id,
              child: Text(
                aluno.nomeLogin.isNotEmpty
                    ? '${aluno.nome} (${aluno.nomeLogin})'
                    : aluno.nome,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          )
          .toList(),
      onChanged: (uid) {
        if (uid == null) return;
        final selecionado = alunos.firstWhere((a) => a.id == uid);
        setState(() {
          _selectedAlunoUid = selecionado.id;
          _selectedAlunoNome = selecionado.nome;
          _editingTreinoId = '';
        });
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Selecione um aluno';
        }
        return null;
      },
    );
  }

  Widget _buildFichasExistentesAluno(
    String alunoUid,
    List<Exercicio> catalogo,
  ) {
    final fichasAsync = ref.watch(treinosSugeridosPorAlunoProvider(alunoUid));
    final colorScheme = Theme.of(context).colorScheme;

    return fichasAsync.when(
      data: (fichas) {
        if (fichas.isEmpty) {
          return Text(
            'Este aluno ainda não possui fichas atribuídas.',
            style: TextStyle(
              fontSize: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fichas já atribuídas a este aluno',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            for (final ficha in fichas)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: _editingTreinoId == ficha.id
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                    width: _editingTreinoId == ficha.id ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  title: Text(
                    ficha.titulo,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${ficha.exerciciosOrdenadosIds.length} exercício(s)'
                    '${ficha.dificuldade.isNotEmpty ? ' • ${ficha.dificuldade}' : ''}',
                    style: const TextStyle(fontSize: 15),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        tooltip: 'Editar ficha ${ficha.titulo}',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () =>
                            _carregarTreinoParaEdicao(ficha, catalogo),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          color: colorScheme.error,
                        ),
                        tooltip: 'Excluir ficha ${ficha.titulo}',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => _excluirTreino(ficha),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildItemCard(BuildContext context, int index, _DraftItem item) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: colorScheme.primary,
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.exercicioNome,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_upward),
                  tooltip: 'Mover exercício para cima',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: index > 0 ? () => _moverItem(index, -1) : null,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward),
                  tooltip: 'Mover exercício para baixo',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: index < _itens.length - 1
                      ? () => _moverItem(index, 1)
                      : null,
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: colorScheme.error),
                  tooltip: 'Remover exercício',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => _removerItem(index),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: item.seriesController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Séries',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: item.repeticoesController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Repetições',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: item.tempoAlvoController,
                    decoration: const InputDecoration(
                      labelText: 'Tempo alvo',
                      hintText: '10 min',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
