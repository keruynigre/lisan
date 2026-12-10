import 'package:speech_to_text/speech_to_text.dart';

/// Konuşma tanıma için küçük yardımcı (İngilizce).
class VoiceInput {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  bool get isListening => _stt.isListening;

  /// Başarısızsa false döner (izin yok / tanıma servisi yok).
  Future<bool> start({
    required void Function(String words, bool isFinal) onResult,
    required void Function() onStop,
  }) async {
    if (!_ready) {
      _ready = await _stt.initialize(
        onStatus: (s) {
          if (s == 'done' || s == 'notListening') onStop();
        },
        onError: (_) => onStop(),
      );
      if (!_ready) return false;
    }
    await _stt.listen(
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        localeId: 'en_US',
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 20),
      ),
    );
    return true;
  }

  Future<void> stop() => _stt.stop();
  Future<void> cancel() => _stt.cancel();
}

const micUnavailableMessage =
    'Mikrofon kullanılamıyor. Mikrofon iznini ver ve telefonda Google uygulamasının yüklü olduğundan emin ol.';
