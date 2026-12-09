import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/treino_sugerido.dart';
import '../../providers/tts_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/firestore_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treinosSugeridos =
        ref.watch(treinosSugeridosAlunoProvider).value ??
        const <TreinoSugerido>[];
    final screenText = treinosSugeridos.isNotEmpty
        ? 'AtivaMente. Tela inicial. Seus treinos prescritos em destaque. Botão Treinos em Casa. Botão Treinos na Rua. Botão Treinos Sugeridos.'
        : 'AtivaMente. Tela inicial. Botão Treinos em Casa. Botão Treinos na Rua. Botão Treinos Sugeridos.';
    final readScreen = ref.watch(readScreenProvider(screenText));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AtivaMente',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.volume_up),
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
            padding: const EdgeInsets.only(bottom: 24.0),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Theme.of(context).colorScheme.onPrimary,
                  child: Icon(
                    Icons.person,
                    size: 80,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ref.watch(userDisplayNameProvider),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24.0),
              children: [
                if (treinosSugeridos.isNotEmpty) ...[
                  _buildPrescribedSection(context, treinosSugeridos),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 16),
                ],
                _buildMenuCard(
                  context,
                  'Treinos em\nCasa',
                  Icons.accessibility_new,
                  () => context.go('/workout'),
                ),
                const SizedBox(height: 16),
                _buildMenuCard(
                  context,
                  'Treinos na\nRua',
                  Icons.directions_run,
                  () => context.go('/workout/outdoor'),
                ),
                const SizedBox(height: 16),
                _buildMenuCard(
                  context,
                  'Treinos\nSugeridos',
                  Icons.assignment_turned_in,
                  () => context.go('/workout/suggested'),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        onTap: (index) {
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

  Widget _buildPrescribedSection(
    BuildContext context,
    List<TreinoSugerido> treinos,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.star, color: colorScheme.primary, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Seus Treinos Prescritos',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final treino in treinos)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: colorScheme.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colorScheme.primary, width: 2),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.go('/workout/suggested'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.assignment_turned_in,
                        size: 36,
                        color: colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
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
                            const SizedBox(height: 4),
                            Text(
                              _resumoTreino(treino),
                              style: TextStyle(
                                fontSize: 16,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _resumoTreino(TreinoSugerido treino) {
    final qtd = treino.exerciciosOrdenadosIds.length;
    final partes = <String>[
      '$qtd ${qtd == 1 ? 'exercício' : 'exercícios'}',
      if (treino.dificuldade.isNotEmpty) treino.dificuldade,
      if (treino.tempoMedio.isNotEmpty) treino.tempoMedio,
    ];
    return partes.join(' • ');
  }

  Widget _buildMenuCard(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(24.0),
        decoration: BoxDecoration(
          color: colorScheme.primary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.onPrimary, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                color: colorScheme.onPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            CircleAvatar(
              radius: 40,
              backgroundColor: colorScheme.onPrimary,
              child: Icon(icon, size: 50, color: colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}
