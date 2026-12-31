import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../utils/web_speech_recognizer.dart';

class LiveSpeechService {
  static final LiveSpeechService _instance = LiveSpeechService._internal();
  factory LiveSpeechService() => _instance;
  LiveSpeechService._internal();

  /// Shared voice recognition language synced from Central Voice Assistant
  /// ('en-IN' for Mixed EN/TA & Indian English, 'ta-IN' for Tamil).
  static String preferredLang = 'en-IN';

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
  int _sessionGeneration = 0;

  void Function(String liveText)? _onResult;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;
  void Function(double level)? _onSoundLevel;

  static const Map<String, int> _tamilUnits = {
    'பூஜ்ஜியம்': 0, 'பூஜ்யம்': 0, 'சைபர்': 0, 'ஜீரோ': 0,
    'ஒன்று': 1, 'ஒன்னு': 1, 'ஒண்ணு': 1, 'ஒண்னு': 1, 'ஒனு': 1, 'ஒரு': 1,
    'இரண்டு': 2, 'ரெண்டு': 2, 'ரண்டு': 2, 'ரேண்டு': 2,
    'மூன்று': 3, 'மூணு': 3, 'மூனு': 3, 'முனு': 3,
    'நான்கு': 4, 'நாலு': 4, 'நாளு': 4,
    'ஐந்து': 5, 'அஞ்சு': 5, 'அஞ்சி': 5, 'ஆஞ்சு': 5,
    'ஆறு': 6, 'ஆரு': 6,
    'ஏழு': 7, 'ஏலு': 7, 'எழு': 7,
    'எட்டு': 8, 'ஏட்டு': 8,
    'ஒன்பது': 9, 'ஒம்பது': 9, 'ஒம்போது': 9, 'ஒன்போது': 9,
  };

  static const Map<String, String> _standaloneTamilDigits = {
    'பூஜ்ஜியம்': '0', 'பூஜ்யம்': '0', 'சைபர்': '0', 'ஜீரோ': '0',
    'ஒன்று': '1', 'ஒன்னு': '1', 'ஒண்ணு': '1', 'ஒண்னு': '1', 'ஒனு': '1',
    'இரண்டு': '2', 'ரெண்டு': '2', 'ரண்டு': '2', 'ரேண்டு': '2',
    'மூன்று': '3', 'மூணு': '3', 'மூனு': '3', 'முனு': '3',
    'நான்கு': '4', 'நாலு': '4', 'நாளு': '4',
    'ஐந்து': '5', 'அஞ்சு': '5', 'அஞ்சி': '5', 'ஆஞ்சு': '5',
    'ஆறு': '6', 'ஆரு': '6',
    'ஏழு': '7', 'ஏலு': '7',
    'எட்டு': '8', 'ஏட்டு': '8',
    'ஒன்பது': '9', 'ஒம்பது': '9', 'ஒம்போது': '9', 'ஒன்போது': '9',
  };

  static const Map<String, String> _standaloneTanglishDigits = {
    'zero': '0',
    'onnu': '1', 'ondru': '1', 'onnuu': '1',
    'rendu': '2', 'rend': '2', 'irandu': '2',
    'moonu': '3', 'munu': '3', 'moondru': '3',
    'naalu': '4', 'nalu': '4', 'naangu': '4',
    'anju': '5', 'anji': '5', 'aindhu': '5',
    'aaru': '6', 'aru': '6',
    'ezhu': '7', 'elu': '7',
    'ettu': '8', 'yettu': '8',
    'onbadhu': '9', 'ombadhu': '9', 'ombodhu': '9', 'onbodu': '9',
    'pathu': '10', 'paththu': '10',
  };

  static const List<List<Object>> _tamilTeens = [
    ['பத்தொன்பது', '19'], ['பத்தொம்பது', '19'], ['பத்தொம்போது', '19'],
    ['பதினெட்டு', '18'], ['பதினேட்டு', '18'],
    ['பதினேழு', '17'], ['பதினேலு', '17'],
    ['பதினாறு', '16'], ['பதினாரு', '16'],
    ['பதினைந்து', '15'], ['பதினஞ்சு', '15'], ['பதினஞ்சி', '15'],
    ['பதினான்கு', '14'], ['பதினாலு', '14'],
    ['பதிமூன்று', '13'], ['பதிமூணு', '13'], ['பதிமூனு', '13'],
    ['பன்னிரண்டு', '12'], ['பன்னெண்டு', '12'], ['பனெண்டு', '12'],
    ['பதினொன்று', '11'], ['பதினொன்னு', '11'], ['பதினொண்ணு', '11'], ['பதினொண்னு', '11'],
    ['பத்து', '10'],
  ];

  static const List<List<Object>> _tamilTens = [
    ['தொண்ணூற்றி', 90], ['தொண்ணூத்தி', 90], ['தொன்னூத்தி', 90], ['தொண்ணூத்து', 90], ['தொன்னூத்து', 90], ['தொண்ணூறு', 90], ['தொன்னூறு', 90],
    ['எண்பத்தி', 80], ['எம்பத்தி', 80], ['என்பத்தி', 80], ['எண்பத்து', 80], ['எம்பத்து', 80], ['எண்பது', 80], ['எம்பது', 80],
    ['எழுபத்தி', 70], ['எழுபத்து', 70], ['எலுபத்தி', 70], ['எழுபது', 70], ['எலுபது', 70],
    ['அறுபத்தி', 60], ['அறுபத்து', 60], ['அருபத்தி', 60], ['அறுபது', 60], ['அருபது', 60],
    ['ஐம்பத்தி', 50], ['அம்பத்தி', 50], ['ஐம்பத்து', 50], ['அம்பத்து', 50], ['ஐம்பது', 50], ['அம்பது', 50],
    ['நாற்பத்தி', 40], ['நாப்பத்தி', 40], ['நாற்பத்து', 40], ['நாப்பத்து', 40], ['நாற்பது', 40], ['நாப்பது', 40],
    ['முப்பத்தி', 30], ['முப்பத்து', 30], ['முப்பது', 30],
    ['இருபத்தி', 20], ['இருவத்தி', 20], ['இருபத்து', 20], ['இருவது', 20], ['இருபது', 20],
  ];

  static const List<List<Object>> _tamilHundreds = [
    ['முந்நூற்று', 300], ['முந்நூற்றி', 300], ['முந்நூத்தி', 300], ['முந்நூத்து', 300], ['முந்நூறு', 300],
    ['இருநூற்று', 200], ['இருநூற்றி', 200], ['இருநூத்தி', 200], ['இருநூத்து', 200], ['இருநூறு', 200],
    ['நூற்று', 100], ['நூற்றி', 100], ['நூத்தி', 100], ['நூத்து', 100], ['நூறு', 100],
  ];

  /// Converts spoken colloquial/formal Tamil & Tanglish number words to digits live.
  static String normalizeSpokenNumbers(String text) {
    if (text.trim().isEmpty) return text;
    var out = text;

    // 1. Compound tens + units (e.g. "எண்பத்தி ரெண்டு" -> "82")
    final unitKeys = _tamilUnits.keys.join('|');
    for (final entry in _tamilTens) {
      final word = entry[0] as String;
      final val = entry[1] as int;
      if (word.endsWith('தி') || word.endsWith('றி') || word.endsWith('து')) {
        final re = RegExp('$word\\s*($unitKeys)');
        out = out.replaceAllMapped(re, (m) {
          final u = m.group(1) ?? '';
          return '${val + (_tamilUnits[u] ?? 0)}';
        });
      }
    }
    for (final entry in _tamilTens) {
      final word = entry[0] as String;
      final val = entry[1] as int;
      out = out.replaceAll(word, '$val');
    }

    // 2. Teens & 10
    for (final entry in _tamilTeens) {
      out = out.replaceAll(entry[0] as String, entry[1] as String);
    }

    // 3. Hundreds + remainder (e.g. "நூத்தி 20" -> "120")
    for (final entry in _tamilHundreds) {
      final word = entry[0] as String;
      final val = entry[1] as int;
      final reNum = RegExp('$word\\s*(\\d{1,2})\\b');
      out = out.replaceAllMapped(reNum, (m) {
        final rem = int.tryParse(m.group(1) ?? '0') ?? 0;
        return '${val + rem}';
      });
      final reUnit = RegExp('$word\\s*($unitKeys)');
      out = out.replaceAllMapped(reUnit, (m) {
        final u = m.group(1) ?? '';
        return '${val + (_tamilUnits[u] ?? 0)}';
      });
      out = out.replaceAll(word, '$val');
    }

    // 4. Standalone colloquial & formal Tamil digits (skip "ஒரு" article)
    final tamilKeys = (_standaloneTamilDigits.keys.toList()
          ..sort((a, b) => b.length.compareTo(a.length)))
        .join('|');
    final tamilRe = RegExp(
      r'(^|[\s,;:/()\-\.])(' + tamilKeys + r')(?=$|[\s,;:/()\-\.])',
    );
    out = out.replaceAllMapped(tamilRe, (m) {
      final prefix = m.group(1) ?? '';
      final word = m.group(2) ?? '';
      return '$prefix${_standaloneTamilDigits[word] ?? word}';
    });

    // 5. Standalone Tanglish digits (e.g. "onnu" -> "1", "anju" -> "5")
    final tanglishKeys = (_standaloneTanglishDigits.keys.toList()
          ..sort((a, b) => b.length.compareTo(a.length)))
        .join('|');
    final tanglishRe = RegExp(r'\b(' + tanglishKeys + r')\b', caseSensitive: false);
    out = out.replaceAllMapped(tanglishRe, (m) {
      final word = (m.group(1) ?? '').toLowerCase();
      return _standaloneTanglishDigits[word] ?? word;
    });

    // 6. Spoken decimals ("98 புள்ளி 6" -> "98.6")
    out = out.replaceAllMapped(
      RegExp(r'(\d{1,3})\s*(?:புள்ளி|பாயிண்ட்|point|dot)\s*(\d{1,2})', caseSensitive: false),
      (m) => '${m.group(1)}.${m.group(2)}',
    );

    // 7. Spoken BP slash ("120 பை 80" / "120க்கு 80" -> "120/80")
    out = out.replaceAllMapped(
      RegExp(r'(\b\d{2,3})\s*(?:பை|பய்|ஓவர்|க்கு|over|by)\s*(\d{2,3}\b)', caseSensitive: false),
      (m) => '${m.group(1)}/${m.group(2)}',
    );

    return out;
  }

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
            _onResult?.call(normalizeSpokenNumbers(combined));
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

      final gen = ++_sessionGeneration;
      final started = startWebSpeechRecognition(
        onResult: (text) {
          if (gen != _sessionGeneration || !_userWantsListening) return;
          onResult(normalizeSpokenNumbers(text));
        },
        onStatus: (status) {
          if (gen != _sessionGeneration) return;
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
          if (gen != _sessionGeneration) return;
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

  Future<void> clearTranscript() async {
    _accumulatedFinal = '';
    _sessionText = '';
    _lastResultAt = null;

    if (!_userWantsListening || _onResult == null) {
      return;
    }

    final savedOnResult = _onResult!;
    final savedOnStatus = _onStatus;
    final savedOnError = _onError;
    final savedOnSoundLevel = _onSoundLevel;
    final savedLang = _activeLang;

    if (kIsWeb) {
      // Advance generation so callbacks from the stopped recognizer are ignored
      final gen = ++_sessionGeneration;
      _isListening = true;
      stopWebSpeechRecognition();
      await Future.delayed(const Duration(milliseconds: 80));
      if (gen != _sessionGeneration || !_userWantsListening) return;

      startWebSpeechRecognition(
        onResult: (text) {
          if (gen != _sessionGeneration || !_userWantsListening) return;
          savedOnResult(normalizeSpokenNumbers(text));
        },
        onStatus: (status) {
          if (gen != _sessionGeneration || !_userWantsListening) return;
          if (status == 'notListening' || status == 'done') {
            _isListening = false;
            _userWantsListening = false;
            _webSoundSimulationTimer?.cancel();
          } else if (status == 'listening') {
            _isListening = true;
          }
          savedOnStatus?.call(status);
        },
        onError: (err) {
          if (gen != _sessionGeneration || !_userWantsListening) return;
          _isListening = false;
          _userWantsListening = false;
          _webSoundSimulationTimer?.cancel();
          abort();
          savedOnError?.call(err);
        },
        lang: savedLang,
      );
      _onSoundLevel = savedOnSoundLevel;
      return;
    }

    // Native: cancel current utterance buffer and restart immediately while keeping listening active
    try {
      await _speech.cancel();
    } catch (_) {}
    _accumulatedFinal = '';
    _sessionText = '';
    if (_userWantsListening) {
      await Future.delayed(const Duration(milliseconds: 80));
      if (_userWantsListening) {
        await _startNativeListenSession();
      }
    }
  }

  Future<void> stopListening() async {
    _sessionGeneration++;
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
