import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opção de acessibilidade com rótulo amigável em PT-BR e valor numérico.
typedef AccessibilityOption = ({String label, double value});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider deve ser sobrescrito no main()',
  );
});

class HighContrastNotifier extends Notifier<bool> {
  static const String keyHighContrast = 'high_contrast_mode';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(keyHighContrast) ?? false;
  }

  Future<void> setHighContrast(bool value) async {
    state = value;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(keyHighContrast, value);
  }
}

final highContrastProvider = NotifierProvider<HighContrastNotifier, bool>(
  HighContrastNotifier.new,
);

class FontScaleNotifier extends Notifier<double> {
  static const String keyFontScale = 'font_scale';
  static const double defaultFontScale = 1.0;
  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.5;

  static const List<AccessibilityOption> options = [
    (label: 'Pequeno', value: 0.9),
    (label: 'Padrão', value: 1.0),
    (label: 'Grande', value: 1.15),
    (label: 'Muito Grande', value: 1.3),
    (label: 'Extra Grande', value: 1.45),
  ];

  @override
  double build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getDouble(keyFontScale) ?? defaultFontScale;
    return saved.clamp(minFontScale, maxFontScale).toDouble();
  }

  Future<void> setFontScale(double value) async {
    final clamped = value.clamp(minFontScale, maxFontScale).toDouble();
    state = clamped;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(keyFontScale, clamped);
  }
}

final fontScaleProvider = NotifierProvider<FontScaleNotifier, double>(
  FontScaleNotifier.new,
);

/// Retorna o rótulo amigável em PT-BR correspondente à escala de fonte.
String fontScaleLabel(double scale) {
  if (scale <= 0.95) return 'Pequeno';
  if (scale <= 1.07) return 'Padrão';
  if (scale <= 1.22) return 'Grande';
  if (scale <= 1.37) return 'Muito Grande';
  return 'Extra Grande';
}

class SpeechRateNotifier extends Notifier<double> {
  static const String keySpeechRate = 'tts_speech_rate';
  static const double defaultSpeechRate = 0.5;
  static const double minSpeechRate = 0.25;
  static const double maxSpeechRate = 1.0;

  static const List<AccessibilityOption> options = [
    (label: 'Muito Lenta', value: 0.25),
    (label: 'Lenta', value: 0.35),
    (label: 'Normal', value: 0.5),
    (label: 'Rápida', value: 0.65),
    (label: 'Muito Rápida', value: 0.8),
  ];

  @override
  double build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getDouble(keySpeechRate) ?? defaultSpeechRate;
    return saved.clamp(minSpeechRate, maxSpeechRate).toDouble();
  }

  Future<void> setSpeechRate(double value) async {
    final clamped = value.clamp(minSpeechRate, maxSpeechRate).toDouble();
    state = clamped;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(keySpeechRate, clamped);
  }
}

final speechRateProvider = NotifierProvider<SpeechRateNotifier, double>(
  SpeechRateNotifier.new,
);

/// Retorna o rótulo amigável em PT-BR correspondente à velocidade da voz.
String speechRateLabel(double rate) {
  if (rate <= 0.30) return 'Muito Lenta';
  if (rate <= 0.42) return 'Lenta';
  if (rate <= 0.57) return 'Normal';
  if (rate <= 0.72) return 'Rápida';
  return 'Muito Rápida';
}
