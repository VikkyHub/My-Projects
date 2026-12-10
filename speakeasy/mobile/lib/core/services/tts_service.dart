import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../config/app_config.dart';

/// English pronunciation playback.
class TtsService {
  TtsService() {
    _init = _configure();
  }

  final FlutterTts _tts = FlutterTts();
  late final Future<void> _init;
  double _rate = 0.45;

  Future<void> _configure() async {
    await _tts.setLanguage(AppConfig.ttsLanguage);
    await _tts.setSpeechRate(_rate);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  /// [slow] plays at a beginner-friendly speed.
  Future<void> speak(String text, {bool slow = false}) async {
    await _init;
    await _tts.stop();
    await _tts.setSpeechRate(slow ? 0.3 : _rate);
    await _tts.speak(text);
  }

  Future<void> setRate(double rate) async {
    _rate = rate;
    await _tts.setSpeechRate(rate);
  }

  Future<void> stop() => _tts.stop();
}

final ttsServiceProvider = Provider<TtsService>((ref) {
  final s = TtsService();
  ref.onDispose(s.stop);
  return s;
});
