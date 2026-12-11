import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_environment.dart';
import '../../providers/accessibility_provider.dart';
import '../../providers/tts_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/seed_provider.dart';
import '../../utils/auth_errors.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const screenText =
        'Tela de Perfil. Configurações de acessibilidade. Sair da conta. Excluir minha conta.';
    final readScreen = ref.watch(readScreenProvider(screenText));
    final userDataAsync = ref.watch(userDataProvider);
    final isHighContrast = ref.watch(highContrastProvider);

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
            trailing: const Icon(Icons.format_size),
            onTap: () {},
          ),
          ListTile(
            title: const Text('Velocidade da Leitura (Voz)', style: TextStyle(fontSize: 18)),
            trailing: const Icon(Icons.record_voice_over),
            onTap: () {},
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
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: Theme.of(context).colorScheme.error,
              side: BorderSide(
                color: Theme.of(context).colorScheme.error,
                width: 2,
              ),
            ),
            icon: const Icon(Icons.delete_forever_outlined, size: 26),
            label: const Text(
              'Excluir minha conta',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            onPressed: () => _confirmDeleteAccount(context, ref),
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

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    var isDeleting = false;

    final result = await showDialog<({bool deleted, String? errorMessage})>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final colorScheme = Theme.of(context).colorScheme;
            return AlertDialog(
              title: const Text(
                'Excluir minha conta?',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              content: const Text(
                'Esta ação é permanente. Todos os seus dados pessoais serão removidos e sua conta será encerrada. Deseja continuar?',
                style: TextStyle(fontSize: 18),
              ),
              actions: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: isDeleting
                      ? null
                      : () => Navigator.of(
                          dialogContext,
                        ).pop((deleted: false, errorMessage: null)),
                  child: const Text('Cancelar', style: TextStyle(fontSize: 18)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: colorScheme.error,
                    foregroundColor: colorScheme.onError,
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() => isDeleting = true);
                          try {
                            await ref
                                .read(authControllerProvider)
                                .deleteAccount();
                            if (dialogContext.mounted) {
                              Navigator.of(
                                dialogContext,
                              ).pop((deleted: true, errorMessage: null));
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop((
                                deleted: false,
                                errorMessage: getFriendlyErrorMessage(e),
                              ));
                            }
                          }
                        },
                  child: isDeleting
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: colorScheme.onError,
                          ),
                        )
                      : const Text(
                          'Sim, excluir conta',
                          style: TextStyle(fontSize: 18),
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    if (!context.mounted || result == null) return;

    if (result.deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sua conta foi excluída com sucesso.',
            style: TextStyle(fontSize: 18),
          ),
        ),
      );
      context.go('/');
    } else if (result.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage!,
            style: const TextStyle(fontSize: 18),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }
}
