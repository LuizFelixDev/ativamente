import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_academia/providers/accessibility_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('highContrastProvider inicia como false se nada foi salvo', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(highContrastProvider), false);
  });

  test('highContrastProvider inicia como true se salvo como true', () async {
    SharedPreferences.setMockInitialValues({
      HighContrastNotifier.keyHighContrast: true,
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(highContrastProvider), true);
  });

  test('setHighContrast altera estado e persiste no SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(highContrastProvider), false);

    await container.read(highContrastProvider.notifier).setHighContrast(true);

    expect(container.read(highContrastProvider), true);
    expect(prefs.getBool(HighContrastNotifier.keyHighContrast), true);

    await container.read(highContrastProvider.notifier).setHighContrast(false);

    expect(container.read(highContrastProvider), false);
    expect(prefs.getBool(HighContrastNotifier.keyHighContrast), false);
  });

  group('fontScaleProvider (US15)', () {
    test('inicia como 1.0 se nada foi salvo', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(fontScaleProvider), FontScaleNotifier.defaultFontScale);
    });

    test('carrega valor persistido e aplica clamp nos limites', () async {
      SharedPreferences.setMockInitialValues({
        FontScaleNotifier.keyFontScale: 1.3,
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(fontScaleProvider), 1.3);

      SharedPreferences.setMockInitialValues({
        FontScaleNotifier.keyFontScale: 5.0,
      });
      final prefsAlto = await SharedPreferences.getInstance();
      final containerAlto = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsAlto)],
      );
      addTearDown(containerAlto.dispose);
      expect(containerAlto.read(fontScaleProvider), FontScaleNotifier.maxFontScale);
    });

    test('setFontScale altera estado, aplica clamp e persiste no SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await container.read(fontScaleProvider.notifier).setFontScale(1.15);
      expect(container.read(fontScaleProvider), 1.15);
      expect(prefs.getDouble(FontScaleNotifier.keyFontScale), 1.15);

      await container.read(fontScaleProvider.notifier).setFontScale(0.2);
      expect(container.read(fontScaleProvider), FontScaleNotifier.minFontScale);
      expect(
        prefs.getDouble(FontScaleNotifier.keyFontScale),
        FontScaleNotifier.minFontScale,
      );
    });

    test('fontScaleLabel retorna rótulos amigáveis em PT-BR', () {
      expect(fontScaleLabel(0.9), 'Pequeno');
      expect(fontScaleLabel(1.0), 'Padrão');
      expect(fontScaleLabel(1.15), 'Grande');
      expect(fontScaleLabel(1.3), 'Muito Grande');
      expect(fontScaleLabel(1.45), 'Extra Grande');
    });
  });

  group('speechRateProvider (US15)', () {
    test('inicia como 0.5 se nada foi salvo', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(speechRateProvider),
        SpeechRateNotifier.defaultSpeechRate,
      );
    });

    test('carrega valor persistido e aplica clamp nos limites', () async {
      SharedPreferences.setMockInitialValues({
        SpeechRateNotifier.keySpeechRate: 0.65,
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(speechRateProvider), 0.65);

      SharedPreferences.setMockInitialValues({
        SpeechRateNotifier.keySpeechRate: 0.01,
      });
      final prefsBaixo = await SharedPreferences.getInstance();
      final containerBaixo = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsBaixo)],
      );
      addTearDown(containerBaixo.dispose);
      expect(
        containerBaixo.read(speechRateProvider),
        SpeechRateNotifier.minSpeechRate,
      );
    });

    test('setSpeechRate altera estado, aplica clamp e persiste no SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await container.read(speechRateProvider.notifier).setSpeechRate(0.8);
      expect(container.read(speechRateProvider), 0.8);
      expect(prefs.getDouble(SpeechRateNotifier.keySpeechRate), 0.8);

      await container.read(speechRateProvider.notifier).setSpeechRate(2.0);
      expect(container.read(speechRateProvider), SpeechRateNotifier.maxSpeechRate);
      expect(
        prefs.getDouble(SpeechRateNotifier.keySpeechRate),
        SpeechRateNotifier.maxSpeechRate,
      );
    });

    test('speechRateLabel retorna rótulos amigáveis em PT-BR', () {
      expect(speechRateLabel(0.25), 'Muito Lenta');
      expect(speechRateLabel(0.35), 'Lenta');
      expect(speechRateLabel(0.5), 'Normal');
      expect(speechRateLabel(0.65), 'Rápida');
      expect(speechRateLabel(0.8), 'Muito Rápida');
    });
  });
}
