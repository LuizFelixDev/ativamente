import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/intensity.dart';
import '../../core/utils/time_formatters.dart';
import '../../models/exercicio.dart';
import '../../models/treino_sugerido.dart';
import '../../providers/tts_provider.dart';
import '../../providers/firestore_provider.dart';
import '../../providers/active_exercise_provider.dart';

/// Fatia do estado de execução que a tela observa: muda só ao iniciar,
/// pausar, parar ou trocar de exercício — nunca a cada tick do cronômetro.
typedef _ExecucaoAtiva = ({String? exerciseId, bool isRunning});

/// Comportamento ao sair da tela (Issue #45): o cronômetro **continua
/// contando**. O `activeExerciseProvider` é global (sem `autoDispose`) de
/// propósito — é a mesma sessão de execução exibida na lista e no detalhe do
/// exercício, e o tempo é calculado pelo relógio, então segue correto mesmo
/// com o app em segundo plano. Ao voltar para esta tela, o cronômetro mostra o
/// tempo total decorrido e o exercício continua marcado como "Em execução".
/// Para encerrar, o usuário usa Pausar ou Parar. Ver `docs/cronometro-exercicio.md`.
class WorkoutScreen extends ConsumerStatefulWidget {
  final String? category;

  const WorkoutScreen({super.key, this.category});

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  String _selectedCategory = 'Coracao'; // Coracao or Musculo

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category ?? 'Coracao';
  }

  @override
  void didUpdateWidget(covariant WorkoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) {
      _selectedCategory = widget.category ?? 'Coracao';
    }
  }

  bool get _hasFixedCategory => widget.category != null;

  bool get _isSuggestedOnly => widget.category == 'Sugeridos';

  String get _categoryLabel {
    switch (_selectedCategory) {
      case 'Sugeridos':
        return 'Treinos Prescritos';
      case 'NaRua':
        return 'Ao Ar Livre';
      case 'Musculo':
        return 'Músculo';
      default:
        return 'Coração';
    }
  }
  void _filterByIntensity(int? intensidade) {
    ref.read(intensidadeFilterProvider.notifier).setIntensidade(intensidade);
  }

  Widget _buildExerciseTile(
    Exercicio exercicio,
    _ExecucaoAtiva execucao, {
    ItemTreinoSugerido? prescricao,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isActive = execucao.exerciseId == exercicio.id;
    final isRunning = isActive && execucao.isRunning;
    final resumoPrescricao = prescricao?.resumoPrescricao ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 16.0),
      elevation: isActive ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isActive
            ? BorderSide(color: colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        titleAlignment: ListTileTitleAlignment.center,
        title: Row(
          children: [
            Expanded(
              child: Text(
                exercicio.nome,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (isActive) Icon(Icons.timer, color: colorScheme.primary),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (resumoPrescricao.isNotEmpty) ...[
              Text(
                resumoPrescricao,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(exercicio.descricao, style: const TextStyle(fontSize: 16)),
            if (isActive) ...[
              const SizedBox(height: 8),
              Text(
                'Em execução',
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            intensityChip(
              intensidade: exercicio.intensidade,
              onPressed: () => _filterByIntensity(exercicio.intensidade),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(
                isRunning ? Icons.pause_circle_filled : Icons.play_circle_fill,
              ),
              color: colorScheme.primary,
              iconSize: 36,
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: isRunning ? 'Pausar exercício' : 'Iniciar exercício',
              onPressed: () => ref
                  .read(activeExerciseProvider.notifier)
                  .toggleExercise(exercicio.id),
            ),
          ],
        ),
        onTap: () => context.push('/exercise/${exercicio.id}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Observa só "qual exercício" e "se está rodando" (mudam ao iniciar,
    // pausar ou parar). O tick de cada segundo altera apenas elapsedSeconds,
    // que é observado isoladamente por _CronometroTexto — assim a lista de
    // exercícios não é reconstruída por segundo (Issue #45).
    final execucao = ref.watch(
      activeExerciseProvider.select(
        (s) => (exerciseId: s.exerciseId, isRunning: s.isRunning),
      ),
    );
    final selectedIntensity = ref.watch(intensidadeFilterProvider);
    final hasIntensityFilter = selectedIntensity != null;
    final treinosAtribuidos =
        ref.watch(treinosSugeridosAlunoProvider).value ??
        const <TreinoSugerido>[];

    final categoryText = _isSuggestedOnly
        ? 'Treinos prescritos pelo personal.'
        : _hasFixedCategory
        ? 'Exercícios ao ar livre.'
        : 'Categorias Coração e Músculo.';
    final screenText = hasIntensityFilter
        ? 'Tela de Treino. Tempo decorrido. $categoryText Filtrado por intensidade ${rotuloIntensidade(selectedIntensity)}. Lista de exercícios.'
        : 'Tela de Treino. Tempo decorrido. $categoryText Exercícios com níveis Leve, Moderado e Intenso. Lista de exercícios.';
    final readScreen = ref.watch(readScreenProvider(screenText));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => context.go('/home'),
        ),
        title: const Text(
          'Voltar',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (hasIntensityFilter)
            IconButton(
              icon: const Icon(Icons.filter_alt_off, size: 28),
              onPressed: () => _filterByIntensity(null),
              tooltip: 'Remover filtro de intensidade',
            ),
          IconButton(
            icon: const Icon(Icons.volume_up, size: 28),
            onPressed: readScreen,
            tooltip: 'Ler tela',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.primary,
            padding: const EdgeInsets.symmetric(vertical: 24.0),
            child: Column(
              children: [
                const _CronometroTexto(),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Tooltip(
                      message: execucao.isRunning
                          ? 'Pausar cronômetro'
                          : 'Iniciar cronômetro',
                      child: Semantics(
                        button: true,
                        label: execucao.isRunning
                            ? 'Pausar cronômetro'
                            : 'Iniciar cronômetro',
                        enabled: execucao.exerciseId != null,
                        child: InkWell(
                          onTap: () {
                            final activeId = execucao.exerciseId;
                            if (activeId != null) {
                              ref
                                  .read(activeExerciseProvider.notifier)
                                  .toggleExercise(activeId);
                            }
                          },
                          child: CircleAvatar(
                            radius: 30,
                            backgroundColor: execucao.exerciseId != null
                                ? Theme.of(context).colorScheme.onPrimary
                                : Theme.of(
                                    context,
                                  ).colorScheme.onPrimary.withValues(alpha: 0.4),
                            child: Icon(
                              execucao.isRunning ? Icons.pause : Icons.play_arrow,
                              size: 40,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Tooltip(
                      message: 'Parar cronômetro',
                      child: Semantics(
                        button: true,
                        label: 'Parar cronômetro',
                        enabled: execucao.exerciseId != null,
                        child: InkWell(
                          onTap: () {
                            if (execucao.exerciseId != null) {
                              ref
                                  .read(activeExerciseProvider.notifier)
                                  .stopExercise();
                            }
                          },
                          child: CircleAvatar(
                            radius: 30,
                            backgroundColor: execucao.exerciseId != null
                                ? Theme.of(context).colorScheme.onPrimary
                                : Theme.of(
                                    context,
                                  ).colorScheme.onPrimary.withValues(alpha: 0.4),
                            child: Icon(
                              Icons.stop,
                              size: 40,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!_hasFixedCategory)
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildCategoryTab(Icons.favorite, 'Coracao'),
                  _buildCategoryTab(Icons.fitness_center, 'Musculo'),
                ],
              ),
            ),
          if (hasIntensityFilter)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Row(
                children: [
                  Text(
                    'Filtrado por: ',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  intensityChip(
                    intensidade: selectedIntensity,
                    onPressed: () => _filterByIntensity(null),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _filterByIntensity(null),
                    child: const Text('Limpar filtro'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _categoryLabel,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ref
                        .watch(exerciciosFiltradosProvider(selectedIntensity))
                        .when(
                          data: (exercicios) {
                            final mapaExercicios = {
                              for (final e in exercicios) e.id: e,
                            };

                            if (_isSuggestedOnly) {
                              if (treinosAtribuidos.isEmpty) {
                                return Center(
                                  child: Text(
                                    'Nenhum treino sugerido foi atribuído a você ainda.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.bodyLarge,
                                  ),
                                );
                              }
                              return ListView(
                                children: _buildPrescribedWidgets(
                                  context,
                                  treinosAtribuidos,
                                  mapaExercicios,
                                  execucao,
                                  mostrarCabecalhoSecao: false,
                                ),
                              );
                            }

                            final filteredExercicios = exercicios
                                .where(
                                  (e) =>
                                      e.categoria.nome.toLowerCase() ==
                                      _selectedCategory.toLowerCase(),
                                )
                                .toList();

                            if (treinosAtribuidos.isEmpty) {
                              if (filteredExercicios.isEmpty) {
                                return Center(
                                  child: Text(
                                    'Nenhum exercício encontrado.',
                                    style: Theme.of(context).textTheme.bodyLarge,
                                  ),
                                );
                              }

                              return ListView.builder(
                                itemCount: filteredExercicios.length,
                                itemBuilder: (context, index) {
                                  return _buildExerciseTile(
                                    filteredExercicios[index],
                                    execucao,
                                  );
                                },
                              );
                            }

                            final prescribedWidgets = _buildPrescribedWidgets(
                              context,
                              treinosAtribuidos,
                              mapaExercicios,
                              execucao,
                              mostrarCabecalhoSecao: true,
                            );

                            return ListView(
                              children: [
                                ...prescribedWidgets,
                                const Divider(),
                                const SizedBox(height: 12),
                                Text(
                                  'Catálogo Geral — $_categoryLabel',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 12),
                                if (filteredExercicios.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    child: Text(
                                      'Nenhum exercício encontrado.',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyLarge,
                                    ),
                                  )
                                else
                                  for (final exercicio in filteredExercicios)
                                    _buildExerciseTile(exercicio, execucao),
                              ],
                            );
                          },
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (err, stack) {
                            debugPrint(
                              'Erro ao carregar exercícios filtrados: $err',
                            );
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Text(
                                  'Não foi possível carregar os exercícios no momento. Por favor, tente novamente mais tarde.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            );
                          },
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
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

  List<Widget> _buildPrescribedWidgets(
    BuildContext context,
    List<TreinoSugerido> treinos,
    Map<String, Exercicio> mapaExercicios,
    _ExecucaoAtiva execucao, {
    required bool mostrarCabecalhoSecao,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final widgets = <Widget>[];

    if (mostrarCabecalhoSecao) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(Icons.star, color: colorScheme.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Treinos Prescritos para Você',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    for (final treino in treinos) {
      final detalhes = <String>[
        if (treino.dificuldade.isNotEmpty) treino.dificuldade,
        if (treino.tempoMedio.isNotEmpty) treino.tempoMedio,
      ].join(' • ');

      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.primary, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                treino.titulo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              if (detalhes.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  detalhes,
                  style: TextStyle(
                    fontSize: 16,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      for (final exercicioId in treino.exerciciosOrdenadosIds) {
        final exercicio = mapaExercicios[exercicioId];
        final item = treino.itemPorExercicioId(exercicioId);
        if (exercicio != null) {
          widgets.add(
            _buildExerciseTile(exercicio, execucao, prescricao: item),
          );
        }
      }
    }

    return widgets;
  }

  Widget _buildCategoryTab(IconData icon, String category) {
    final bool isSelected = _selectedCategory == category;
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = category;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.surfaceContainerHighest
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: colorScheme.primary, width: 2)
              : null,
        ),
        child: CircleAvatar(
          radius: 30,
          backgroundColor: colorScheme.primary,
          child: Icon(icon, color: colorScheme.onPrimary, size: 30),
        ),
      ),
    );
  }
}

/// Mostra o tempo decorrido. É o único widget da tela que observa
/// `elapsedSeconds`, então o tick de 1 s reconstrói só este texto.
class _CronometroTexto extends ConsumerWidget {
  const _CronometroTexto();

  static String formatarTempo(int seconds) => formatarSegundos(seconds);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elapsed = ref.watch(
      activeExerciseProvider.select((s) => s.elapsedSeconds),
    );
    return Text(
      formatarTempo(elapsed),
      style: TextStyle(
        color: Theme.of(context).colorScheme.onPrimary,
        fontSize: 72,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}
