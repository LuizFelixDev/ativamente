import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_academia/providers/tts_provider.dart';
import 'package:app_academia/screens/auth/login_screen.dart';
import 'package:app_academia/theme.dart';
import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Tela de Login possui campos de E-mail e Senha com estilos padronizados (Issues #20 e #21)', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const LoginScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('E-mail'), findsOneWidget);
    expect(find.text('Digite seu e-mail...'), findsOneWidget);
    expect(find.text('Senha '), findsOneWidget);

    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));

    final userField = tester.widget<TextField>(textFields.first);
    final passwordField = tester.widget<TextField>(textFields.last);

    // Ambos os campos devem ter preenchimento com a cor semântica surfaceContainerLow
    expect(userField.decoration?.filled, true);
    expect(passwordField.decoration?.filled, true);
    expect(userField.decoration?.fillColor, AppTheme.theme.colorScheme.surfaceContainerLow);
    expect(passwordField.decoration?.fillColor, AppTheme.theme.colorScheme.surfaceContainerLow);

    // Estilos de texto consistentes usando tokens do tema
    expect(userField.style?.color, AppTheme.theme.colorScheme.onSurface);
    expect(passwordField.style?.color, AppTheme.theme.colorScheme.onSurface);
    expect(userField.style?.fontSize, 18);
    expect(passwordField.style?.fontSize, 18);

    // O cursor e foco no campo de usuário funcionam perfeitamente
    await tester.tap(textFields.first);
    await tester.pump();
    expect(tester.binding.focusManager.primaryFocus, isNotNull);
  });

  group('Recuperação de senha — Esqueci minha senha (Issue #87)', () {
    testWidgets(
      'pré-preenche o e-mail, envia reset e exibe confirmação clara e acessível',
      (WidgetTester tester) async {
        late FakeAuthController fakeAuth;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              fakeAuthControllerOverride((c) => fakeAuth = c),
              readScreenProvider.overrideWith((ref, text) => () {}),
            ],
            child: MaterialApp(
              theme: AppTheme.theme,
              home: const LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Digita o e-mail na tela de login antes de clicar em "Esqueci minha senha"
        await tester.enterText(
          find.byType(TextField).first,
          'dona.ana@ativamente.org',
        );
        await tester.tap(find.text('Esqueci minha senha'));
        await tester.pumpAndSettle();

        expect(find.text('Redefinir senha'), findsOneWidget);
        expect(find.text('dona.ana@ativamente.org'), findsNWidgets(2));

        await tester.tap(find.text('Enviar e-mail'));
        await tester.pumpAndSettle();

        expect(fakeAuth.chamadas, [
          ['sendPasswordResetEmail', 'dona.ana@ativamente.org'],
        ]);
        expect(
          find.text(
            'Enviamos um e-mail de redefinição de senha para dona.ana@ativamente.org. Verifique sua caixa de entrada e o spam.',
          ),
          findsNWidgets(2), // card de sucesso + SnackBar
        );
      },
    );

    testWidgets(
      'valida e-mail vazio e exibe erro amigável no diálogo quando o envio falha',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              fakeAuthControllerOverride(
                (_) {},
                erro: FirebaseAuthException(code: 'user-not-found'),
              ),
              readScreenProvider.overrideWith((ref, text) => () {}),
            ],
            child: MaterialApp(
              theme: AppTheme.theme,
              home: const LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Esqueci minha senha'));
        await tester.pumpAndSettle();

        // Tenta enviar vazio
        await tester.tap(find.text('Enviar e-mail'));
        await tester.pumpAndSettle();
        expect(
          find.text('Informe seu e-mail para continuar.'),
          findsOneWidget,
        );

        // Preenche e-mail inexistente e tenta novamente
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'inexistente@ativamente.org',
        );
        await tester.tap(find.text('Enviar e-mail'));
        await tester.pumpAndSettle();

        expect(
          find.text('Usuário não encontrado. Verifique seu e-mail.'),
          findsOneWidget,
        );
      },
    );
  });
}
