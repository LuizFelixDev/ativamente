import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_academia/providers/accessibility_provider.dart';
import 'package:app_academia/providers/tts_provider.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ttsProvider', () {
    const canal = MethodChannel('flutter_tts');
    late List<MethodCall> chamadas;

    setUp(() {
      chamadas = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, (call) async {
            chamadas.add(call);
            return 1;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, null);
    });

    test('configura idioma pt-BR, velocidade, volume e tom', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(ttsProvider);
      await pumpEventQueue();

      final porMetodo = {for (final c in chamadas) c.method: c.arguments};
      expect(porMetodo['setLanguage'], 'pt-BR');
      expect(porMetodo['setSpeechRate'], 0.5);
      expect(porMetodo['setVolume'], 1.0);
      expect(porMetodo['setPitch'], 1.0);
    });

    test('usa a velocidade de fala salva no SharedPreferences ao inicializar', () async {
      SharedPreferences.setMockInitialValues({
        SpeechRateNotifier.keySpeechRate: 0.65,
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      container.read(ttsProvider);
      await pumpEventQueue();

      final taxas = chamadas
          .where((c) => c.method == 'setSpeechRate')
          .map((c) => c.arguments)
          .toList();
      expect(taxas, [0.65]);
    });

    test('atualiza setSpeechRate automaticamente ao alterar speechRateProvider', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      container.read(ttsProvider);
      await pumpEventQueue();

      await container.read(speechRateProvider.notifier).setSpeechRate(0.35);
      await pumpEventQueue();

      final taxas = chamadas
          .where((c) => c.method == 'setSpeechRate')
          .map((c) => c.arguments)
          .toList();
      expect(taxas, [0.5, 0.35]);
    });
  });

  group('readScreenProvider', () {
    test('interrompe a fala atual antes de ler o novo texto', () async {
      final tts = FakeFlutterTts();
      final container = ProviderContainer(
        overrides: [ttsProvider.overrideWithValue(tts)],
      );
      addTearDown(container.dispose);

      final lerTela = container.read(readScreenProvider('Tela inicial.'));
      lerTela();
      await pumpEventQueue();

      expect(tts.chamadas, ['stop', 'speak:Tela inicial.']);
    });

    test('cada texto gera uma função de leitura própria', () async {
      final tts = FakeFlutterTts();
      final container = ProviderContainer(
        overrides: [ttsProvider.overrideWithValue(tts)],
      );
      addTearDown(container.dispose);

      container.read(readScreenProvider('A'))();
      await pumpEventQueue();
      container.read(readScreenProvider('B'))();
      await pumpEventQueue();

      expect(tts.chamadas, ['stop', 'speak:A', 'stop', 'speak:B']);
    });
  });
}
