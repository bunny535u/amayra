import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class AmayraVoiceService {
  AmayraVoiceService._();
  static final AmayraVoiceService instance = AmayraVoiceService._();

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  bool _ttsReady = false;
  bool _sttReady = false;
  bool isSpeaking = false;
  VoidCallback? onSpeakStateChanged;

  Future<void> initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;

    await _tts.setLanguage('en-IN');
    // Youthful, warm 19-year-old Indian female pitch & natural pacing
    await _tts.setPitch(1.14);
    await _tts.setSpeechRate(0.47);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);

    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        Map? bestFemale;
        for (final v in voices) {
          if (v is Map) {
            final locale = (v['locale'] ?? '').toString().toLowerCase();
            final name = (v['name'] ?? '').toString().toLowerCase();
            if (locale.contains('in') &&
                (name.contains('ene') ||
                    name.contains('enc') ||
                    name.contains('hie') ||
                    name.contains('female') ||
                    name.contains('woman'))) {
              bestFemale = v;
              break;
            }
          }
        }
        bestFemale ??= voices.cast<Map?>().firstWhere(
              (v) =>
                  v != null &&
                  (v['locale'] ?? '').toString().toLowerCase().contains('en-in'),
              orElse: () => null,
            );

        if (bestFemale != null) {
          await _tts.setVoice({
            'name': bestFemale['name'].toString(),
            'locale': bestFemale['locale'].toString(),
          });
        }
      }
    } catch (_) {}

    _tts.setStartHandler(() {
      isSpeaking = true;
      onSpeakStateChanged?.call();
    });
    _tts.setCompletionHandler(() {
      isSpeaking = false;
      onSpeakStateChanged?.call();
    });
    _tts.setCancelHandler(() {
      isSpeaking = false;
      onSpeakStateChanged?.call();
    });
  }

  String _cleanForSpeech(String raw) {
    // Strip markdown symbols and emojis so TTS speaks naturally in Hinglish
    return raw
        .replaceAll(RegExp(r'[*_`#>]'), '')
        .replaceAll(
          RegExp(
            r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
            unicode: true,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> speak(String text) async {
    await initTts();
    await _tts.stop();
    final cleaned = _cleanForSpeech(text);
    if (cleaned.isEmpty) return;
    isSpeaking = true;
    onSpeakStateChanged?.call();
    await _tts.speak(cleaned);
    isSpeaking = false;
    onSpeakStateChanged?.call();
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
    isSpeaking = false;
    onSpeakStateChanged?.call();
  }

  Future<bool> initStt() async {
    if (_sttReady) return true;
    _sttReady = await _stt.initialize(
      onError: (_) {},
      onStatus: (_) {},
    );
    return _sttReady;
  }

  Future<void> startListening({
    required ValueChanged<String> onResult,
    String localeId = 'en_IN',
  }) async {
    final ok = await initStt();
    if (!ok) return;
    await _stt.listen(
      onResult: (res) => onResult(res.recognizedWords),
      localeId: localeId,
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
    );
  }

  Future<void> stopListening() async {
    if (_stt.isListening) {
      await _stt.stop();
    }
  }
}
