import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/app_environment.dart';
import 'firebase_options.dart';
import 'providers/accessibility_provider.dart';
import 'providers/seed_provider.dart';
import 'routes.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sharedPreferences = await SharedPreferences.getInstance();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (AppEnvironment.useEmulators) {
    debugPrint('🔥 [Firebase] Conectando aos emuladores em ${AppEnvironment.emulatorHost} (Auth: ${AppEnvironment.authPort}, Firestore: ${AppEnvironment.firestorePort})...');
    await FirebaseAuth.instance.useAuthEmulator(
      AppEnvironment.emulatorHost,
      AppEnvironment.authPort,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      AppEnvironment.emulatorHost,
      AppEnvironment.firestorePort,
    );
  } else {
    debugPrint('☁️ [Firebase] Usando ambiente de NUVEM (Emuladores desativados).');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const AppAcademia(),
    ),
  );
}

class AppAcademia extends ConsumerStatefulWidget {
  const AppAcademia({super.key});

  @override
  ConsumerState<AppAcademia> createState() => _AppAcademiaState();
}

class _AppAcademiaState extends ConsumerState<AppAcademia> {
  @override
  void initState() {
    super.initState();
    // Executa seed automático e idempotente somente em desenvolvimento com emuladores
    if (kDebugMode && AppEnvironment.useEmulators) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await ref.read(seedDatabaseProvider)();
        } catch (e) {
          debugPrint('Erro no seed automático de inicialização: $e');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final goRouter = ref.watch(goRouterProvider);
    final isHighContrast = ref.watch(highContrastProvider);
    final fontScale = ref.watch(fontScaleProvider);

    return MaterialApp.router(
      title: 'App Academia',
      theme: isHighContrast ? AppTheme.highContrastTheme : AppTheme.theme,
      routerConfig: goRouter,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(fontScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

