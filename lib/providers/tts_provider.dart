import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'accessibility_provider.dart';

final ttsProvider = Provider<FlutterTts>((ref) {
  final flutterTts = FlutterTts();
  flutterTts.setLanguage('pt-BR');
  flutterTts.setVolume(1.0);
  flutterTts.setPitch(1.0);

  var initialRate = SpeechRateNotifier.defaultSpeechRate;
  try {
    initialRate = ref.read(speechRateProvider);
    ref.listen<double>(speechRateProvider, (_, next) {
      flutterTts.setSpeechRate(next);
    });
  } catch (_) {
    // Em testes isolados que não sobrescrevem sharedPreferencesProvider,
    // mantém a velocidade padrão (0.5).
  }
  flutterTts.setSpeechRate(initialRate);

  return flutterTts;
});

final readScreenProvider = Provider.family<void Function(), String>((
  ref,
  textToRead,
) {
  final tts = ref.watch(ttsProvider);
  return () async {
    await tts.stop();
    await tts.speak(textToRead);
  };
});
