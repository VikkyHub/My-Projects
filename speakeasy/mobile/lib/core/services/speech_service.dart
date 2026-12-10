import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../config/app_config.dart';

/// Speech-to-text for voice answers (on-device Android recogniser).
class SpeechService {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;

  bool get isListening => _stt.isListening;

  Future<bool> ensureReady() async {
    if (_ready) return true;
    _ready = await _stt.initialize(onError: (_) {}, onStatus: (_) {});
    return _ready;
  }

  /// Streams partial transcripts to [onText]; [onDone] gets the final text.
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(String text) onDone,
  }) async {
    if (!await ensureReady()) return false;
    await _stt.listen(
      listenOptions: SpeechListenOptions(
        localeId: AppConfig.speechLocale,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (SpeechRecognitionResult r) {
        onText(r.recognizedWords);
        if (r.finalResult) onDone(r.recognizedWords);
      },
    );
    return true;
  }

  Future<void> stop() => _stt.stop();
  Future<void> cancel() => _stt.cancel();
}

final speechServiceProvider = Provider<SpeechService>((ref) => SpeechService());
