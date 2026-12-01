import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _speech = SpeechToText();

  bool _initialized = false;
  String _lastFinalSentence = "";

  bool get isListening => _speech.isListening;

  Future<bool> initialize() async {
    _initialized = await _speech.initialize();

    return _initialized;
  }

  Future<void> startListening({
    required Function(String) onResult,
  }) async {

    if (!_initialized) {

      final ok = await initialize();

      if (!ok) return;

    }

    // Reset for every new listening session
    _lastFinalSentence = "";

    await _speech.listen(

      listenMode: ListenMode.confirmation,

      partialResults: true,

      onResult: (result) async {

        // Ignore partial results
        if (!result.finalResult) return;

        final sentence = result.recognizedWords.trim();

        // Ignore duplicate callbacks
        if (sentence == _lastFinalSentence) return;

        _lastFinalSentence = sentence;

        await _speech.stop();

        onResult(sentence);

      },

    );

  }

  Future<void> stopListening() async {
    await _speech.stop();
  }
}