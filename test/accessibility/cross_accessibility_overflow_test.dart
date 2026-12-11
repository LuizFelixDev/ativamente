import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_academia/models/exercicio.dart';
import 'package:app_academia/models/pessoa.dart';
import 'package:app_academia/providers/accessibility_provider.dart';
import 'package:app_academia/providers/auth_provider.dart';
import 'package:app_academia/providers/firestore_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/admin/add_user_screen.dart';
import 'package:app_academia/screens/auth/login_screen.dart';
import 'package:app_academia/screens/auth/register_screen.dart';
import 'package:app_academia/screens/auth/welcome_screen.dart';
import 'package:app_academia/screens/home/home_screen.dart';
import 'package:app_academia/screens/profile/edit_profile_screen.dart';
import 'package:app_academia/screens/profile/profile_screen.dart';
import 'package:app_academia/screens/workout/edit_exercise_screen.dart';
import 'package:app_academia/screens/workout/exercise_detail_screen.dart';
import 'package:app_academia/screens/workout/workout_screen.dart';
import 'package:app_academia/theme.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final exerciciosExemplo = [
    Exercicio(
      id: 'ex-coracao',
      codigo: 'ex-coracao',
      nome: 'Caminhada Estacionária com Elevação de Joelhos',
      descricao:
          'Eleve um joelho de cada vez em ritmo confortável mantendo a postura ereta e respiração controlada.',
      midia: '',
      categoria: Categoria(nome: 'Coracao', icone: 'favorite'),
      tipo: Tipo(nome: 'Cardio', icone: 'directions_walk'),
      intensidade: 4,
    ),
    Exercicio(
      id: 'ex-rua',
      codigo: 'ex-rua',
      nome: 'Caminhada Leve ao Ar Livre na Praça',
      descricao:
          'Caminhe em terreno plano usando calçado confortável por 15 minutos.',
      midia: '',
      categoria: Categoria(nome: 'NaRua', icone: 'park'),
      tipo: Tipo(nome: 'Cardio', icone: 'directions_walk'),
      intensidade: 3,
    ),
  ];

  final pessoaIdoso = Pessoa(
    id: 'uid-idoso',
    role: 'idoso',
    nome: 'Maria das Graças da Silva Oliveira',
    cpf: '123.456.789-00',
    nomeLogin: 'maria@labican.ufrn.br',
    numTelefone: '(84) 99999-9999',
    dataNascimento: '10/05/1955',
    altura: 162,
    peso: 68,
    genero: 'Feminino',
    cidade: 'Natal',
    comorbidade: 'Hipertensão controlada',
    freqAtivFisica: '3 vezes por semana',
    histEsportivo: 'Caminhada leve',
  );

  final pessoaPersonal = Pessoa(
    id: 'uid-personal',
    role: 'trainer',
    nome: 'Carlos Eduardo Personal',
    nomeLogin: 'personal@labican.ufrn.br',
  );

  /// Monta [tela] em viewport móvel compacto (360×640) com Alto Contraste,
  /// Fonte Máxima (1.5x) e TTS ativo simultaneamente, falhando caso haja
  /// qualquer erro de layout (`RenderFlex overflow`) ou exceção Flutter.
  Future<void> validarTelaAcessibilidadeMaxima(
    WidgetTester tester, {
    required String rotaInicial,
    required Widget tela,
    Pessoa? usuario,
    List<Override> extraOverrides = const [],
    bool testarBotaoTts = true,
  }) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({
      HighContrastNotifier.keyHighContrast: true,
    });
    final prefs = await SharedPreferences.getInstance();

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;

    final ttsFalados = <String>[];
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(FakeUser())),
        userDataProvider.overrideWith(
          (ref) => Stream.value(usuario ?? pessoaIdoso),
        ),
        exerciciosProvider.overrideWith(
          (ref) => Stream.value(exerciciosExemplo),
        ),
        readScreenProvider.overrideWith(
          (ref, text) =>
              () => ttsFalados.add(text),
        ),
        fakeAuthControllerOverride((_) {}),
        ...extraOverrides,
      ],
    );

    final router = GoRouter(
      initialLocation: rotaInicial,
      routes: [
        for (final path in {...rotasDoApp, rotaInicial})
          GoRoute(
            path: path,
            builder: (context, state) => path == rotaInicial
                ? tela
                : Scaffold(body: Text(rotuloRota(path))),
          ),
      ],
    );

    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.highContrastTheme,
            routerConfig: router,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(textScaler: const TextScaler.linear(1.5)),
                child: child!,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (testarBotaoTts) {
        final botaoLerTela = find.byTooltip('Ler tela');
        expect(
          botaoLerTela,
          findsOneWidget,
          reason: 'Botão "Ler tela" (TTS) deve estar acessível em $rotaInicial',
        );
        await tester.tap(botaoLerTela);
        await tester.pumpAndSettle();
        expect(
          ttsFalados,
          isNotEmpty,
          reason: 'TTS deve ser acionado ao tocar em "Ler tela" em $rotaInicial',
        );
      }

      expect(
        tester.takeException(),
        isNull,
        reason:
            'Nenhum RenderFlex overflow ou exceção deve ocorrer em $rotaInicial '
            'com Alto Contraste + Fonte 1.5x + TTS',
      );
    } finally {
      router.dispose();
      container.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  }

  group(
    'Acessibilidade cruzada (Alto Contraste + Fonte Máxima 1.5x + TTS) — Issue #89',
    () {
      testWidgets('WelcomeScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/',
          tela: const WelcomeScreen(),
        );
      });

      testWidgets('LoginScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/login',
          tela: const LoginScreen(),
        );
      });

      testWidgets('RegisterScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/register',
          tela: const RegisterScreen(),
        );
      });

      testWidgets('HomeScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/home',
          tela: const HomeScreen(),
        );
      });

      testWidgets('WorkoutScreen (Treinos em Casa) não sofre overflow', (
        tester,
      ) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/workout',
          tela: const WorkoutScreen(),
        );
      });

      testWidgets('WorkoutScreen (Treinos na Rua) não sofre overflow', (
        tester,
      ) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/workout/outdoor',
          tela: const WorkoutScreen(category: 'NaRua'),
        );
      });

      testWidgets('ExerciseDetailScreen (idoso) não sofre overflow', (
        tester,
      ) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/exercise/ex-coracao',
          tela: const ExerciseDetailScreen(exerciseId: 'ex-coracao'),
        );
      });

      testWidgets('ExerciseDetailScreen (personal/trainer) não sofre overflow', (
        tester,
      ) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/exercise/ex-coracao',
          tela: const ExerciseDetailScreen(exerciseId: 'ex-coracao'),
          usuario: pessoaPersonal,
        );
      });

      testWidgets('EditExerciseScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/exercise/ex-coracao/edit',
          tela: const EditExerciseScreen(exerciseId: 'ex-coracao'),
          usuario: pessoaPersonal,
        );
      });

      testWidgets('ProfileScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/profile',
          tela: const ProfileScreen(),
        );
      });

      testWidgets('EditProfileScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/edit-profile',
          tela: const EditProfileScreen(),
        );
      });

      testWidgets('AddUserScreen não sofre overflow', (tester) async {
        await validarTelaAcessibilidadeMaxima(
          tester,
          rotaInicial: '/add-user',
          tela: const AddUserScreen(),
        );
      });
    },
  );
}

