import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_environment.dart';
import '../../providers/accessibility_provider.dart';
import '../../providers/tts_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/seed_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const screenText =
        'Tela de Perfil. Configurações de acessibilidade: Modo Alto Contraste, Tamanho da Fonte e Velocidade da Leitura. Sair da conta.';
    final readScreen = ref.watch(readScreenProvider(screenText));
    final userDataAsync = ref.watch(userDataProvider);
    final isHighContrast = ref.watch(highContrastProvider);
    final fontScale = ref.watch(fontScaleProvider);
    final speechRate = ref.watch(speechRateProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, size: 28),
            tooltip: 'Editar perfil',
            onPressed: () => context.push('/edit-profile'),
          ),
          IconButton(
            icon: const Icon(Icons.volume_up, size: 28),
            onPressed: readScreen,
            tooltip: 'Ler tela',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          CircleAvatar(
            radius: 60,
            backgroundColor: Theme.of(context).colorScheme.primary,
            child: Icon(Icons.person, size: 80, color: Theme.of(context).colorScheme.onPrimary),
          ),
          const SizedBox(height: 24),
          userDataAsync.when(
            data: (pessoa) {
              final nome = ref.watch(userDisplayNameProvider);
              final dataNasc = (pessoa?.dataNascimento != null && pessoa!.dataNascimento.isNotEmpty)
                  ? pessoa.dataNascimento
                  : 'Não informada';
              final telefone = (pessoa?.numTelefone != null && pessoa!.numTelefone.isNotEmpty)
                  ? pessoa.numTelefone
                  : 'Não informado';
              final peso = (pessoa?.peso != null && pessoa!.peso > 0)
                  ? '${pessoa.peso} kg'
                  : 'Não informado';
              final altura = (pessoa?.altura != null && pessoa!.altura > 0)
                  ? '${pessoa.altura} m'
                  : 'Não informada';

              return Column(
                children: [
                  Text(
                    nome,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nascimento: $dataNasc',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Telefone: $telefone',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Peso: $peso',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Altura: $altura',
                    style: const TextStyle(fontSize: 20),
                  ),
                ],
              );
            },
            loading: () => Column(
              children: [
                Text(
                  ref.watch(userDisplayNameProvider),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator()),
              ],
            ),
            error: (err, stack) => Text(
              ref.watch(userDisplayNameProvider),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 48),
          Text(
            'Acessibilidade',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Modo Alto Contraste', style: TextStyle(fontSize: 18)),
            value: isHighContrast,
            onChanged: (value) {
              ref.read(highContrastProvider.notifier).setHighContrast(value);
            },
          ),
          ListTile(
            title: const Text('Tamanho da Fonte', style: TextStyle(fontSize: 18)),
            subtitle: Text(
              fontScaleLabel(fontScale),
              style: const TextStyle(fontSize: 16),
            ),
            trailing: const Icon(Icons.format_size),
            onTap: () => _showFontScaleDialog(context),
          ),
          ListTile(
            title: const Text('Velocidade da Leitura (Voz)', style: TextStyle(fontSize: 18)),
            subtitle: Text(
              speechRateLabel(speechRate),
              style: const TextStyle(fontSize: 16),
            ),
            trailing: const Icon(Icons.record_voice_over),
            onTap: () => _showSpeechRateDialog(context),
          ),
          const SizedBox(height: 48),
          userDataAsync.maybeWhen(
            data: (pessoa) {
              if (pessoa?.role == 'admin') {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Admin (Testes)',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                    ),
                    const Divider(),
                    ElevatedButton(
                      onPressed: () {
                        context.push('/add-user');
                      },
                      child: const Text('Adicionar Usuário'),
                    ),
                    if (kDebugMode && AppEnvironment.useEmulators) ...[
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () async {
                          try {
                            await ref.read(seedDatabaseProvider)();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Banco Semeado com sucesso!')),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Erro: $e')),
                              );
                            }
                          }
                        },
                        child: const Text('Seed Database (Exercícios & Contas)'),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                );
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () async {
              await ref.read(authControllerProvider).logout();
              if (context.mounted) context.go('/');
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Sair', style: TextStyle(fontSize: 20)),
                SizedBox(width: 8),
                Icon(Icons.logout),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 2,
        onTap: (index) {
          if (index == 0) context.go('/home');
          if (index == 1) {} // TODO: Progresso
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Início'),
          BottomNavigationBarItem(icon: Icon(Icons.update), label: 'Progresso'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }

  Future<void> _showFontScaleDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, ref, _) {
            final currentScale = ref.watch(fontScaleProvider);
            final colorScheme = Theme.of(context).colorScheme;
            final mediaQuery = MediaQuery.of(context);

            return AlertDialog(
              title: const Text(
                'Tamanho da Fonte',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outline),
                      ),
                      child: MediaQuery(
                        data: mediaQuery.copyWith(
                          textScaler: TextScaler.linear(currentScale),
                        ),
                        child: Text(
                          'Exemplo de texto no tamanho selecionado.',
                          style: TextStyle(
                            fontSize: 18,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final option in FontScaleNotifier.options)
                      _buildOptionTile(
                        context: context,
                        label: option.label,
                        isSelected: (currentScale - option.value).abs() < 0.01,
                        onTap: () {
                          ref
                              .read(fontScaleProvider.notifier)
                              .setFontScale(option.value);
                        },
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Fechar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showSpeechRateDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, ref, _) {
            final currentRate = ref.watch(speechRateProvider);

            return AlertDialog(
              title: const Text(
                'Velocidade da Leitura (Voz)',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final option in SpeechRateNotifier.options)
                      _buildOptionTile(
                        context: context,
                        label: option.label,
                        isSelected: (currentRate - option.value).abs() < 0.01,
                        onTap: () {
                          ref
                              .read(speechRateProvider.notifier)
                              .setSpeechRate(option.value);
                        },
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.volume_up),
                      label: const Text(
                        'Ouvir exemplo',
                        style: TextStyle(fontSize: 18),
                      ),
                      onPressed: () async {
                        final tts = ref.read(ttsProvider);
                        await tts.stop();
                        await tts.speak(
                          'Exemplo de leitura na velocidade selecionada.',
                        );
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Fechar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildOptionTile({
    required BuildContext context,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      isSelected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: isSelected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isSelected
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
