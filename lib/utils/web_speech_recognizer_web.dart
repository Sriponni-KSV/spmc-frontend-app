// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:js' as js;

void _ensureJsSpeechRecognizer() {
  try {
    if (js.context.hasProperty('speechRecognizer') &&
        js.context['speechRecognizer'] != null &&
        js.context['speechRecognizer']['_isV7'] == true) {
      return;
    }
  } catch (_) {}

  try {
    final jsCode = '''
    (function() {
      if (window.speechRecognizer && window.speechRecognizer._isV7) {
        return;
      }

      // Clean up previous instance if reloading
      if (window.speechRecognizer && window.speechRecognizer.recognition) {
        try {
          window.speechRecognizer.recognition.onstart = null;
          window.speechRecognizer.recognition.onresult = null;
          window.speechRecognizer.recognition.onerror = null;
          window.speechRecognizer.recognition.onend = null;
          window.speechRecognizer.recognition.abort();
        } catch(e) {}
      }

      window.speechRecognizer = {
        _isV7: true,
        recognition: null,
        isUserListening: false,
        isReady: true,
        onResultCallback: null,
        onStatusCallback: null,
        onErrorCallback: null,
        accumulatedFinal: '',
        sessionFinal: '',
        sessionInterim: '',
        targetLang: 'ta-IN',
        _restartTimer: null,
        _retryTimer: null,
        _watchdogTimer: null,
        _keepAliveTimer: null,
        _sessionStartedAt: 0,
        _lastResultAt: 0,
        _lastError: null,
        _networkErrorCount: 0,
        _triedMicUnlock: false,

        isSupported: function() {
          return !!(window.SpeechRecognition || window.webkitSpeechRecognition);
        },

        start: function(onResult, onStatus, onError, lang) {
          const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
          if (!SpeechRecognition) {
            if (onError) onError("Web Speech API is not supported in this browser. Please use Google Chrome or Microsoft Edge.");
            return false;
          }

          if (this._restartTimer) {
            clearTimeout(this._restartTimer);
            this._restartTimer = null;
          }
          if (this._retryTimer) {
            clearTimeout(this._retryTimer);
            this._retryTimer = null;
          }

          this.onResultCallback = onResult;
          this.onStatusCallback = onStatus;
          this.onErrorCallback = onError;
          this.isUserListening = true;
          this.accumulatedFinal = '';
          this.sessionFinal = '';
          this.sessionInterim = '';
          this.targetLang = (lang && lang.trim()) ? lang.trim() : 'ta-IN';
          this._triedMicUnlock = false;
          this._lastError = null;
          this._networkErrorCount = 0;
          this._lastResultAt = Date.now();
          this._sessionStartedAt = Date.now();
          this._clearTimers();

          this._stopCurrentRecognition();
          this._startKeepAlive();
          this._safeStart(0);
          return true;
        },

        _clearTimers: function() {
          if (this._restartTimer) { clearTimeout(this._restartTimer); this._restartTimer = null; }
          if (this._retryTimer) { clearTimeout(this._retryTimer); this._retryTimer = null; }
          if (this._watchdogTimer) { clearTimeout(this._watchdogTimer); this._watchdogTimer = null; }
        },

        _startKeepAlive: function() {
          if (this._keepAliveTimer) {
            clearInterval(this._keepAliveTimer);
          }
          this._keepAliveTimer = setInterval(() => {
            if (!this.isUserListening) {
              clearInterval(this._keepAliveTimer);
              this._keepAliveTimer = null;
              return;
            }
            const now = Date.now();
            const idleMs = now - (this._lastResultAt || this._sessionStartedAt || now);
            const sessionAgeMs = now - (this._sessionStartedAt || now);
            if (!this.recognition && !this._restartTimer && !this._retryTimer) {
              this._safeStart(0);
            } else if (this.recognition && ((sessionAgeMs >= 35000 && idleMs >= 6000) || idleMs >= 15000)) {
              const chunk = [this.sessionFinal, this.sessionInterim].filter(Boolean).join(' ').trim();
              if (chunk) {
                this.accumulatedFinal = (this.accumulatedFinal ? this.accumulatedFinal + ' ' : '') + chunk;
                this.sessionFinal = '';
                this.sessionInterim = '';
              }
              this._lastResultAt = now;
              this._stopCurrentRecognition();
              clearTimeout(this._restartTimer);
              this._restartTimer = setTimeout(() => {
                this._restartTimer = null;
                if (this.isUserListening) this._safeStart(0);
              }, 180);
            }
          }, 3000);
        },

        _stopCurrentRecognition: function() {
          if (this.recognition) {
            const oldRec = this.recognition;
            this.recognition = null;
            oldRec.onstart = null;
            oldRec.onresult = null;
            oldRec.onerror = null;
            oldRec.onend = null;
            try {
              oldRec.abort();
            } catch(e) {}
          }
        },

        _safeStart: function(attempt) {
          if (!this.isUserListening) return;

          const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
          if (!SpeechRecognition) return;

          this._stopCurrentRecognition();

          try {
            const rec = new SpeechRecognition();
            this.recognition = rec;
            rec.continuous = true;
            rec.interimResults = true;
            rec.maxAlternatives = 1;
            rec.lang = this.targetLang || 'en-IN';

            rec.onstart = () => {
              if (this._watchdogTimer) {
                clearTimeout(this._watchdogTimer);
                this._watchdogTimer = null;
              }
              this._sessionStartedAt = Date.now();
              if (this.isUserListening && this.onStatusCallback) {
                this.onStatusCallback('listening');
              }
            };

            rec.onresult = (event) => {
              if (!this.isUserListening) return;
              this._lastResultAt = Date.now();
              this._networkErrorCount = 0;
              this._lastError = null;
              let finalChunk = '';
              let interimChunk = '';

              for (let i = 0; i < event.results.length; ++i) {
                const item = event.results[i];
                if (item && item[0] && item[0].transcript) {
                  const text = item[0].transcript.trim();
                  if (item.isFinal) {
                    finalChunk += (finalChunk ? ' ' : '') + text;
                  } else {
                    interimChunk += (interimChunk ? ' ' : '') + text;
                  }
                }
              }

              this.sessionFinal = finalChunk;
              this.sessionInterim = interimChunk;
              const livePart = [finalChunk, interimChunk].filter(Boolean).join(' ');
              let full = this.accumulatedFinal;
              if (livePart) {
                full = (full ? full + ' ' : '') + livePart;
              }

              if (this.onResultCallback && full.trim().length > 0) {
                this.onResultCallback(full.trim());
              }
            };

            rec.onerror = (event) => {
              if (!this.isUserListening) return;
              const err = event.error;

              if (err === 'no-speech' || err === 'aborted') {
                this._lastError = err;
                return;
              }

              if (err === 'network') {
                this._lastError = 'network';
                this._networkErrorCount = (this._networkErrorCount || 0) + 1;
                return;
              }

              if (err === 'not-allowed' && !this._triedMicUnlock && navigator.mediaDevices && navigator.mediaDevices.getUserMedia) {
                this._triedMicUnlock = true;
                this._stopCurrentRecognition();
                navigator.mediaDevices.getUserMedia({ audio: true })
                  .then((stream) => {
                    try { stream.getTracks().forEach((t) => t.stop()); } catch(_) {}
                    if (this.isUserListening) {
                      clearTimeout(this._retryTimer);
                      this._retryTimer = setTimeout(() => {
                        if (this.isUserListening) {
                          this._safeStart(0);
                        }
                      }, 120);
                    }
                  })
                  .catch((gumErr) => {
                    this.isUserListening = false;
                    this._stopCurrentRecognition();
                    const errName = (gumErr && gumErr.name) ? gumErr.name : '';
                    let msg = "Microphone access is blocked (not-allowed). Please allow microphone access in Chrome address bar and Windows Settings > Privacy & security > Microphone > 'Let desktop apps access your microphone'.";
                    if (errName === 'NotFoundError' || errName === 'DevicesNotFoundError') {
                      msg = "No working microphone found. Check Windows Sound input settings.";
                    } else if (errName === 'NotReadableError' || errName === 'TrackStartError') {
                      msg = "Microphone is busy or locked by another app.";
                    }
                    if (this.onErrorCallback) this.onErrorCallback(msg);
                    if (this.onStatusCallback) this.onStatusCallback('notListening');
                  });
                return;
              }

              this.isUserListening = false;
              this._stopCurrentRecognition();

              if (err === 'service-not-allowed') {
                if (this.onErrorCallback) this.onErrorCallback("Browser speech service is blocked (service-not-allowed). Please use Google Chrome with internet access enabled, or type/paste notes.");
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              } else if (err === 'not-allowed') {
                const msg = this._triedMicUnlock
                    ? "Browser microphone works, but Chrome blocked Speech Recognition (not-allowed). Reload the tab (Ctrl+Shift+R) or verify Chrome & Windows Microphone privacy settings."
                    : "Microphone access was blocked (not-allowed). Check Chrome address bar permissions and Windows Settings > Privacy & security > Microphone.";
                if (this.onErrorCallback) this.onErrorCallback(msg);
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              } else if (err === 'audio-capture') {
                if (this.onErrorCallback) this.onErrorCallback("No microphone found or microphone is in use by another application.");
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              } else if (err === 'network') {
                if (this.onErrorCallback) this.onErrorCallback("Network error during speech recognition. Please check your internet connection.");
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              } else {
                console.warn("Speech error:", err);
                if (this.onErrorCallback) this.onErrorCallback("Speech recognition error: " + err);
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              }
            };

            rec.onend = () => {
              if (this.recognition !== rec) return;
              if (this._watchdogTimer) {
                clearTimeout(this._watchdogTimer);
                this._watchdogTimer = null;
              }
              this.recognition = null;

              if (this.isUserListening) {
                const chunk = [this.sessionFinal, this.sessionInterim].filter(Boolean).join(' ').trim();
                if (chunk) {
                  this.accumulatedFinal = (this.accumulatedFinal ? this.accumulatedFinal + ' ' : '') + chunk;
                  this.sessionFinal = '';
                  this.sessionInterim = '';
                }
                clearTimeout(this._restartTimer);
                const restartDelay = this._lastError === 'network'
                  ? Math.min(800 + (this._networkErrorCount * 250), 3000)
                  : (this._lastError === 'no-speech' || this._lastError === 'aborted' ? 150 : 180);
                this._lastError = null;
                this._restartTimer = setTimeout(() => {
                  this._restartTimer = null;
                  if (this.isUserListening) {
                    this._safeStart(0);
                  }
                }, restartDelay);
              } else {
                if (this.onStatusCallback) this.onStatusCallback('notListening');
              }
            };

            rec.start();
            clearTimeout(this._watchdogTimer);
            this._watchdogTimer = setTimeout(() => {
              if (this.isUserListening && this.recognition === rec) {
                try { rec.abort(); } catch (_) {}
                this._safeStart(Math.min(attempt + 1, 3));
              }
            }, 3500);
          } catch(err) {
            const errStr = (err && err.message) ? err.message : String(err);
            console.warn("Speech start exception (attempt " + attempt + "):", errStr);

            if (attempt < 5 && this.isUserListening && (
              errStr.includes('already started') ||
              errStr.includes('InvalidStateError') ||
              errStr.includes('busy') ||
              errStr.includes('failed')
            )) {
              clearTimeout(this._retryTimer);
              this._retryTimer = setTimeout(() => {
                if (this.isUserListening) {
                  this._safeStart(attempt + 1);
                }
              }, 120 + (attempt * 80));
              return;
            }

            this.isUserListening = false;
            this._stopCurrentRecognition();
            if (this.onErrorCallback) this.onErrorCallback(errStr);
            if (this.onStatusCallback) this.onStatusCallback('notListening');
          }
        },

        stop: function() {
          this.isUserListening = false;
          if (this._keepAliveTimer) {
            clearInterval(this._keepAliveTimer);
            this._keepAliveTimer = null;
          }
          this._clearTimers();
          const chunk = (this.sessionFinal || this.sessionInterim || '').trim();
          if (chunk) {
            this.accumulatedFinal = (this.accumulatedFinal ? this.accumulatedFinal + ' ' : '') + chunk;
            this.sessionFinal = '';
            this.sessionInterim = '';
          }
          this._stopCurrentRecognition();
          if (this.onStatusCallback) {
            try { this.onStatusCallback('notListening'); } catch(e) {}
          }
        },

        abort: function() {
          this.isUserListening = false;
          if (this._keepAliveTimer) {
            clearInterval(this._keepAliveTimer);
            this._keepAliveTimer = null;
          }
          this._clearTimers();
          this.accumulatedFinal = '';
          this.sessionFinal = '';
          this.sessionInterim = '';
          this._stopCurrentRecognition();
          if (this.onStatusCallback) {
            try { this.onStatusCallback('notListening'); } catch(e) {}
          }
        }
      };
    })();
    ''';
    js.context.callMethod('eval', [jsCode]);
  } catch (_) {}
}

bool isWebSpeechAvailable() {
  _ensureJsSpeechRecognizer();
  try {
    final recognizer = js.context['speechRecognizer'];
    if (recognizer != null) {
      return recognizer.callMethod('isSupported') == true;
    }
    return js.context['SpeechRecognition'] != null || js.context['webkitSpeechRecognition'] != null;
  } catch (_) {
    return false;
  }
}

bool startWebSpeechRecognition({
  required void Function(String liveText) onResult,
  void Function(String status)? onStatus,
  void Function(String error)? onError,
  String lang = 'en-US',
}) {
  _ensureJsSpeechRecognizer();
  try {
    final recognizer = js.context['speechRecognizer'];
    if (recognizer == null) {
      onError?.call("Speech recognition service could not be initialized.");
      return false;
    }

    final onResultJs = js.JsFunction.withThis((_, dynamic text) {
      onResult(text?.toString() ?? '');
    });

    final onStatusJs = js.JsFunction.withThis((_, dynamic status) {
      onStatus?.call(status?.toString() ?? '');
    });

    final onErrorJs = js.JsFunction.withThis((_, dynamic err) {
      onError?.call(err?.toString() ?? '');
    });

    final result = recognizer.callMethod('start', [onResultJs, onStatusJs, onErrorJs, lang]);
    return result == true;
  } catch (e) {
    onError?.call(e.toString());
    return false;
  }
}

void stopWebSpeechRecognition() {
  try {
    final recognizer = js.context['speechRecognizer'];
    if (recognizer != null) {
      recognizer.callMethod('stop');
    }
  } catch (_) {}
}

void abortWebSpeechRecognition() {
  try {
    final recognizer = js.context['speechRecognizer'];
    if (recognizer != null) {
      recognizer.callMethod('abort');
    }
  } catch (_) {}
}
