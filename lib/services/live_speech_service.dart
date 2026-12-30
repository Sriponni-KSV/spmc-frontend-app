import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../utils/web_speech_recognizer.dart';

class LiveSpeechService {
  static final LiveSpeechService _instance = LiveSpeechService._internal();
  factory LiveSpeechService() => _instance;
  LiveSpeechService._internal();

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isSpeechInitialized = false;
  bool _isListening = false;
  bool _userWantsListening = false;
  String _activeLang = 'en-US';
  String _accumulatedFinal = '';
  String _sessionText = '';
  DateTime? _lastResultAt;
  Timer? _restartTimer;
  Timer? _webSoundSimulationTimer;

  void Function(String liveText)? _onResult;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;
  void Function(double level)? _onSoundLevel;

  bool get isListening => _isListening;

  void _commitSessionText() {
    final chunk = _sessionText.trim();
    if (chunk.isEmpty) {
      _sessionText = '';
      return;
    }
    if (_accumulatedFinal.isEmpty) {
      _accumulatedFinal = chunk;
    } else {
      final accLower = _accumulatedFinal.toLowerCase();
      final chunkLower = chunk.toLowerCase();
      if (chunkLower.startsWith(accLower)) {
        _accumulatedFinal = chunk;
      } else if (!accLower.endsWith(chunkLower)) {
        _accumulatedFinal = '$_accumulatedFinal $chunk';
      }
    }
    _sessionText = '';
  }

  String _buildCombinedText(String currentSegment) {
    final chunk = currentSegment.trim();
    if (_accumulatedFinal.isEmpty) return chunk;
    if (chunk.isEmpty) return _accumulatedFinal;
    final accLower = _accumulatedFinal.toLowerCase();
    final chunkLower = chunk.toLowerCase();
    if (chunkLower.startsWith(accLower)) return chunk;
    if (accLower.endsWith(chunkLower)) return _accumulatedFinal;
    return '$_accumulatedFinal $chunk';
  }

  void _scheduleNativeRestart({int delayMs = 350}) {
    _restartTimer?.cancel();
    if (!_userWantsListening || kIsWeb) return;
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      _restartTimer = null;
      if (_userWantsListening) {
        _startNativeListenSession();
      }
    });
  }

  bool _isRecoverableError(String errorMsg) {
    final msg = errorMsg.toLowerCase();
    return msg.contains('error_speech_timeout') ||
        msg.contains('error_no_match') ||
        msg.contains('error_busy') ||
        msg.contains('error_client') ||
        msg.contains('error_recognizer_busy') ||
        msg.contains('error_network_timeout');
  }

  bool _looksLikeNewUtterance(String prev, String next, Duration gap) {
    final p = prev.trim().toLowerCase();
    final n = next.trim().toLowerCase();
    if (p.isEmpty || n.isEmpty) return false;
    if (n == p || n.startsWith(p) || p.startsWith(n)) return false;

    final pTokens = p.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final nTokens = n.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (pTokens.isEmpty || nTokens.isEmpty) return false;

    final pSet = pTokens.toSet();
    final overlap = nTokens.where(pSet.contains).length;

    // After a pause >= 1.5s, if Android started returning a different phrase
    // (low token overlap with previous partial), commit previous first.
    if (gap.inMilliseconds >= 1500 && overlap < (pTokens.length / 2)) {
      return true;
    }

    // Even with a shorter gap, if a multi-word phrase was replaced by a
    // completely unrelated phrase (zero overlap), commit previous first.
    if (pTokens.length >= 2 && overlap == 0) {
      return true;
    }

    return false;
  }

  Future<void> _startNativeListenSession() async {
    if (!_userWantsListening || kIsWeb) return;
    try {
      _isListening = true;
      await _speech.listen(
        onResult: (result) {
          if (!_userWantsListening) return;
          final now = DateTime.now();
          final gap = _lastResultAt == null
              ? Duration.zero
              : now.difference(_lastResultAt!);
          _lastResultAt = now;

          final words = result.recognizedWords.trim();
          debugPrint(
            '[SPMC-STT] final=${result.finalResult} gap=${gap.inMilliseconds}ms words="$words" acc="$_accumulatedFinal" prev="$_sessionText"',
          );
          if (words.isEmpty && !result.finalResult) return;

          if (_sessionText.isNotEmpty &&
              words.isNotEmpty &&
              _looksLikeNewUtterance(_sessionText, words, gap)) {
            _commitSessionText();
          }

          _sessionText = words;
          final combined = _buildCombinedText(words);
          if (combined.isNotEmpty) {
            _onResult?.call(combined);
          }
          if (result.finalResult) {
            _commitSessionText();
          }
        },
        onSoundLevelChange: (level) {
          _onSoundLevel?.call(level);
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: _activeLang,
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          listenFor: const Duration(minutes: 10),
          pauseFor: const Duration(seconds: 90),
        ),
      );
    } catch (e) {
      if (_userWantsListening && _isRecoverableError(e.toString())) {
        _commitSessionText();
        _scheduleNativeRestart(delayMs: 500);
        return;
      }
      _userWantsListening = false;
      _isListening = false;
      _onError?.call(e.toString());
    }
  }

  Future<bool> initialize() async {
    if (kIsWeb) {
      return isWebSpeechAvailable();
    }
    if (_isSpeechInitialized) return true;
    try {
      _isSpeechInitialized = await _speech.initialize(
        onError: (val) {
          final errMsg = val.errorMsg;
          debugPrint('[SPMC-STT] onError="$errMsg" wantListening=$_userWantsListening');
          if (_userWantsListening && _isRecoverableError(errMsg)) {
            _commitSessionText();
            _scheduleNativeRestart(delayMs: 400);
            return;
          }
          _commitSessionText();
          _userWantsListening = false;
          _isListening = false;
          _restartTimer?.cancel();
          _onError?.call(errMsg);
          _onStatus?.call('notListening');
        },
        onStatus: (status) {
          debugPrint('[SPMC-STT] onStatus="$status" wantListening=$_userWantsListening');
          if (status == 'listening') {
            _isListening = true;
            _onStatus?.call('listening');
          } else if (status == 'notListening' || status == 'done') {
            _commitSessionText();
            if (_userWantsListening) {
              // Android ended a single utterance after a pause — restart
              // seamlessly while preserving all previously recognized text.
              _scheduleNativeRestart(delayMs: 300);
            } else {
              _isListening = false;
              _onStatus?.call(status);
            }
          }
        },
      );
      return _isSpeechInitialized;
    } catch (_) {
      _isSpeechInitialized = false;
      return false;
    }
  }

  Future<bool> startListening({
    required void Function(String liveText) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
    void Function(double level)? onSoundLevel,
    String lang = 'en-US',
  }) async {
    _restartTimer?.cancel();
    if (_isListening) {
      if (kIsWeb) {
        _isListening = false;
        _webSoundSimulationTimer?.cancel();
        stopWebSpeechRecognition();
      } else {
        await stopListening();
        await Future.delayed(const Duration(milliseconds: 60));
      }
    }

    _onResult = onResult;
    _onStatus = onStatus;
    _onError = onError;
    _onSoundLevel = onSoundLevel;
    _activeLang = lang;
    _accumulatedFinal = '';
    _sessionText = '';
    _lastResultAt = null;

    if (kIsWeb) {
      _userWantsListening = true;
      _isListening = true;
      onStatus?.call('listening');

      // Start simulated sound waves for UI feedback
      _webSoundSimulationTimer?.cancel();
      _webSoundSimulationTimer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
        if (!_isListening) {
          timer.cancel();
          return;
        }
        final tick = timer.tick % 6;
        final level = 1.0 + (tick * 1.5);
        onSoundLevel?.call(level);
      });

      final started = startWebSpeechRecognition(
        onResult: (text) {
          onResult(text);
        },
        onStatus: (status) {
          if (status == 'notListening' || status == 'done') {
            _isListening = false;
            _userWantsListening = false;
            _webSoundSimulationTimer?.cancel();
          } else if (status == 'listening') {
            _isListening = true;
          }
          onStatus?.call(status);
        },
        onError: (err) {
          _isListening = false;
          _userWantsListening = false;
          _webSoundSimulationTimer?.cancel();
          abort();
          onError?.call(err);
        },
        lang: lang,
      );

      if (!started) {
        _isListening = false;
        _userWantsListening = false;
        _webSoundSimulationTimer?.cancel();
        return false;
      }
      return true;
    }

    // Mobile / Native platforms
    final available = await initialize();
    if (!available) {
      _userWantsListening = false;
      onError?.call('Speech recognition is not available on this device.');
      return false;
    }

    _userWantsListening = true;
    _isListening = true;
    await _startNativeListenSession();
    return _userWantsListening;
  }

  Future<void> stopListening() async {
    _userWantsListening = false;
    _isListening = false;
    _restartTimer?.cancel();
    _restartTimer = null;
    _webSoundSimulationTimer?.cancel();
    _webSoundSimulationTimer = null;

    if (kIsWeb) {
      stopWebSpeechRecognition();
      await Future.delayed(const Duration(milliseconds: 40));
      return;
    }

    _commitSessionText();
    if (_accumulatedFinal.isNotEmpty) {
      _onResult?.call(_accumulatedFinal);
    }

    try {
      await _speech.stop();
      await Future.delayed(const Duration(milliseconds: 40));
    } catch (_) {}
  }

  Future<void> abort() async {
    _userWantsListening = false;
    _isListening = false;
    _restartTimer?.cancel();
    _restartTimer = null;
    _accumulatedFinal = '';
    _sessionText = '';
    _lastResultAt = null;
    _webSoundSimulationTimer?.cancel();
    _webSoundSimulationTimer = null;

    if (kIsWeb) {
      abortWebSpeechRecognition();
      await Future.delayed(const Duration(milliseconds: 40));
      return;
    }

    try {
      await _speech.cancel();
      await Future.delayed(const Duration(milliseconds: 40));
    } catch (_) {}
  }
}
