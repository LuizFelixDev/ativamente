import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/app_environment.dart';
import '../models/pessoa.dart';
import '../utils/auth_errors.dart';
import 'firestore_provider.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

/// Retorna o nome de exibição do usuário aplicando precedência com fallback robusto:
/// 1. Pessoa.nome (se preenchido)
/// 2. User.displayName do Firebase Auth (se preenchido)
/// 3. Prefixo do e-mail do Firebase Auth
/// 4. Fallback genérico 'Usuário'
String getEffectiveDisplayName(Pessoa? pessoa, User? user) {
  if (pessoa != null && pessoa.nome.trim().isNotEmpty) {
    return pessoa.nome.trim();
  }
  if (user != null) {
    if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }
    if (user.email != null && user.email!.trim().isNotEmpty) {
      final emailPrefix = user.email!.split('@').first.trim();
      if (emailPrefix.isNotEmpty) {
        return emailPrefix;
      }
    }
  }
  return 'Usuário';
}

final userDisplayNameProvider = Provider<String>((ref) {
  final user = ref.watch(authStateProvider).value;
  final pessoa = ref.watch(userDataProvider).value;
  return getEffectiveDisplayName(pessoa, user);
});

final userDataProvider = StreamProvider<Pessoa?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(null);
  }
  final firestore = ref.watch(firebaseFirestoreProvider);
  return firestore
      .collection('Pessoas')
      .doc(user.uid)
      .snapshots()
      .asyncMap((snapshot) async {
    if (snapshot.exists && snapshot.data() != null) {
      return Pessoa.fromJson(snapshot.data()!, snapshot.id);
    }
    // Auto-criação on-demand para contas sem documento Pessoas no Firestore.
    // Grava apenas campos de identidade e perfil básico com merge: true,
    // sem definir ou sobrescrever 'role' implicitamente no banco, preservando
    // autorizações de administrador/trainer geridas externamente ou por claims.
    final fallbackName = getEffectiveDisplayName(null, user);
    final dadosIdentidade = {
      'nome': fallbackName,
      'nomeLogin': user.email ?? '',
      'dataNascimento': '',
      'peso': 0.0,
      'altura': 0.0,
      'notificacoes': [],
    };
    try {
      await firestore
          .collection('Pessoas')
          .doc(user.uid)
          .set(dadosIdentidade, SetOptions(merge: true));
    } catch (_) {
      // Ignora falhas de escrita (ex.: offline/regras em execução local)
    }
    return Pessoa(
      id: user.uid,
      nome: fallbackName,
      nomeLogin: user.email ?? '',
      dataNascimento: '',
      peso: 0.0,
      altura: 0.0,
      notificacoes: [],
    );
  });
});

final authControllerProvider = Provider<AuthController>((ref) {
  return AuthController(ref);
});

Future<FirebaseAuth>? _seedTempAuthFuture;

Future<FirebaseAuth> _getSeedTempAuth() async {
  final existing = _seedTempAuthFuture;
  if (existing != null) return existing;

  final initializing = _initializeSeedTempAuth();
  _seedTempAuthFuture = initializing;
  try {
    return await initializing;
  } catch (_) {
    if (identical(_seedTempAuthFuture, initializing)) {
      _seedTempAuthFuture = null;
    }
    rethrow;
  }
}

Future<FirebaseAuth> _initializeSeedTempAuth() async {
  final app = await Firebase.initializeApp(
    name: 'tempApp',
    options: Firebase.app().options,
  );
  final auth = FirebaseAuth.instanceFor(app: app);
  if (AppEnvironment.useEmulators) {
    await auth.useAuthEmulator(
      AppEnvironment.emulatorHost,
      AppEnvironment.authPort,
    );
  }
  return auth;
}

class AuthController {
  final Ref ref;
  AuthController(this.ref);

  Future<void> login(String email, String password) async {
    try {
      await ref.read(firebaseAuthProvider).signInWithEmailAndPassword(
            email: email,
            password: password,
          );
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: getFriendlyErrorMessage(e),
      );
    } catch (e) {
      throw Exception(getFriendlyErrorMessage(e));
    }
  }

  Future<void> register(String name, String email, String password) async {
    try {
      final userCredential = await ref.read(firebaseAuthProvider).createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
      
      // Create the Pessoa document in Firestore
      if (userCredential.user != null) {
        final pessoa = Pessoa(
          id: userCredential.user!.uid,
          nome: name,
          nomeLogin: email, // Assuming email is used as login
          dataNascimento: '', // Placeholder, update in profile
          peso: 0.0,
          altura: 0.0,
          notificacoes: [],
        );
        await ref
            .read(firebaseFirestoreProvider)
            .collection('Pessoas')
            .doc(userCredential.user!.uid)
            .set(pessoa.toJson());
      }
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: getFriendlyErrorMessage(e),
      );
    } catch (e) {
      throw Exception(getFriendlyErrorMessage(e));
    }
  }

  Future<void> createSecondaryUser(String name, String email, String password, String role) async {
    // Reusa um único app/auth secundário para criar usuários sem derrubar a
    // sessão atual. Antes, Firebase.initializeApp(name: 'tempApp') rodava por
    // chamada e o 2º usuário falhava com duplicate-app (issue #38).
    final tempAuth = await _getSeedTempAuth();
    final userCredential = await tempAuth.createUserWithEmailAndPassword(
        email: email, password: password);

    final pessoa = Pessoa(
      id: userCredential.user!.uid,
      nome: name,
      role: role,
      nomeLogin: email,
      dataNascimento: '',
      peso: 0.0,
      altura: 0.0,
      notificacoes: [],
    );

    await ref
        .read(firebaseFirestoreProvider)
        .collection('Pessoas')
        .doc(userCredential.user!.uid)
        .set(pessoa.toJson());
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-email',
        message: getFriendlyErrorMessage(
          FirebaseAuthException(code: 'missing-email'),
        ),
      );
    }
    try {
      await ref
          .read(firebaseAuthProvider)
          .sendPasswordResetEmail(email: trimmedEmail);
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: getFriendlyErrorMessage(e),
      );
    } catch (e) {
      throw Exception(getFriendlyErrorMessage(e));
    }
  }

  /// Exclui os dados do usuário em `Pessoas/{uid}` e encerra a conta no Firebase Auth.
  /// Caso o Firebase Auth rejeite (ex.: `requires-recent-login`), restaura o
  /// documento do Firestore para não deixar a conta inconsistente.
  Future<void> deleteAccount() async {
    final auth = ref.read(firebaseAuthProvider);
    final user = auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: getFriendlyErrorMessage(
          FirebaseAuthException(code: 'user-not-found'),
        ),
      );
    }

    final docRef = ref
        .read(firebaseFirestoreProvider)
        .collection('Pessoas')
        .doc(user.uid);
    Map<String, dynamic>? backupDados;

    try {
      final snapshot = await docRef.get();
      if (snapshot.exists && snapshot.data() != null) {
        backupDados = Map<String, dynamic>.from(snapshot.data()!);
        await docRef.delete();
      }
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (backupDados != null) {
        try {
          await docRef.set(backupDados);
        } catch (_) {
          // Melhor esforço para restaurar dados em caso de falha de autenticação.
        }
      }
      throw FirebaseAuthException(
        code: e.code,
        message: getFriendlyErrorMessage(e),
      );
    } catch (e) {
      if (backupDados != null) {
        try {
          await docRef.set(backupDados);
        } catch (_) {}
      }
      throw Exception(getFriendlyErrorMessage(e));
    }
  }

  Future<void> logout() async {
    await ref.read(firebaseAuthProvider).signOut();
  }
}
