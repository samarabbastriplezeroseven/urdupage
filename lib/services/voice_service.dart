import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceLocaleOption {
  const VoiceLocaleOption(this.code, this.label, this.urduLabel);
  final String code;
  final String label;
  final String urduLabel;
}

class VoiceLocales {
  VoiceLocales._();

  static const List<VoiceLocaleOption> all = [
    VoiceLocaleOption('ur-PK', 'Urdu (Pakistan)', 'اردو'),
    VoiceLocaleOption('ar-SA', 'Arabic', 'العربية'),
    VoiceLocaleOption('en-US', 'English', 'English'),
  ];
}

class VoiceState {
  const VoiceState({
    this.isListening = false,
    this.isSpeaking = false,
    this.interimWords = '',
    this.errorMessage,
  });

  final bool isListening;
  final bool isSpeaking;
  final String interimWords;
  final String? errorMessage;

  VoiceState copyWith({
    bool? isListening,
    bool? isSpeaking,
    String? interimWords,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VoiceState(
      isListening: isListening ?? this.isListening,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      interimWords: interimWords ?? this.interimWords,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class VoiceController extends StateNotifier<VoiceState> {
  VoiceController() : super(const VoiceState()) {
    _tts.setCompletionHandler(() {
      state = state.copyWith(isSpeaking: false);
    });
    _tts.setCancelHandler(() {
      state = state.copyWith(isSpeaking: false);
    });
    _tts.setErrorHandler((_) {
      state = state.copyWith(isSpeaking: false);
    });
  }

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _sttInitialized = false;

  Future<bool> startListening({
    required String localeId,
    required void Function(String finalText) onFinalResult,
  }) async {
    if (state.isListening) {
      await stopListening();
      return false;
    }

    try {
      if (!_sttInitialized) {
        _sttInitialized = await _stt.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              state = state.copyWith(isListening: false, interimWords: '');
            }
          },
          onError: (err) {
            state = state.copyWith(
              isListening: false,
              interimWords: '',
              errorMessage: err.errorMsg,
            );
          },
        );
      }

      if (!_sttInitialized) {
        state = state.copyWith(
          isListening: false,
          errorMessage: 'Speech recognition is unavailable or permission was denied.',
        );
        return false;
      }

      state = state.copyWith(isListening: true, interimWords: '', clearError: true);
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: ListenMode.dictation,
          partialResults: true,
        ),
        onResult: (result) {
          if (result.finalResult) {
            final text = result.recognizedWords.trim();
            state = state.copyWith(interimWords: '');
            if (text.isNotEmpty) {
              onFinalResult(text);
            }
          } else {
            state = state.copyWith(interimWords: result.recognizedWords);
          }
        },
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isListening: false,
        interimWords: '',
        errorMessage: 'Could not start voice dictation: $e',
      );
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
    state = state.copyWith(isListening: false, interimWords: '');
  }

  Future<void> toggleSpeak({
    required String text,
    required String localeId,
    required double speechRate,
  }) async {
    if (state.isSpeaking) {
      await stopSpeaking();
      return;
    }
    final clean = text.trim();
    if (clean.isEmpty) {
      state = state.copyWith(errorMessage: 'Nothing to read aloud.');
      return;
    }

    try {
      await _tts.setLanguage(localeId);
      await _tts.setSpeechRate(speechRate.clamp(0.25, 1.0));
      state = state.copyWith(isSpeaking: true, clearError: true);
      await _tts.speak(clean);
    } catch (e) {
      state = state.copyWith(
        isSpeaking: false,
        errorMessage: 'Text-to-speech error: $e',
      );
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    state = state.copyWith(isSpeaking: false);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  @override
  void dispose() {
    _stt.cancel();
    _tts.stop();
    super.dispose();
  }
}

final voiceControllerProvider =
    StateNotifierProvider.autoDispose<VoiceController, VoiceState>((ref) {
  return VoiceController();
});
