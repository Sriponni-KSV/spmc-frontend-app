import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Native / IO Server-Sent Events listener for real-time bed updates.
class BedSseConnection {
  final String streamUrl;
  final String eventName;
  final void Function() onBedEvent;
  final void Function(bool connected) onConnectionChanged;

  http.Client? _client;
  StreamSubscription<String>? _sub;
  Timer? _reconnectTimer;
  bool _disposed = false;

  BedSseConnection({
    required this.streamUrl,
    this.eventName = 'beds_updated',
    required this.onBedEvent,
    required this.onConnectionChanged,
  });

  void start() {
    if (_disposed) return;
    _connect();
  }

  Future<void> _connect() async {
    if (_disposed) return;
    _cleanupStream();
    try {
      _client = http.Client();
      final req = http.Request('GET', Uri.parse(streamUrl));
      req.headers['Accept'] = 'text/event-stream';
      req.headers['Cache-Control'] = 'no-cache';

      final response = await _client!.send(req).timeout(const Duration(seconds: 10));
      if (_disposed) return;
      if (response.statusCode == 200) {
        onConnectionChanged(true);
        String? currentEvent;
        _sub = response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (_disposed) return;
            if (line.startsWith('event:')) {
              currentEvent = line.substring(6).trim();
            } else if (line.isEmpty) {
              if (currentEvent == eventName) {
                onBedEvent();
              }
              currentEvent = null;
            }
          },
          onError: (_) {
            onConnectionChanged(false);
            _scheduleReconnect();
          },
          onDone: () {
            onConnectionChanged(false);
            _scheduleReconnect();
          },
          cancelOnError: true,
        );
      } else {
        onConnectionChanged(false);
        _scheduleReconnect();
      }
    } catch (_) {
      onConnectionChanged(false);
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
  }

  void _cleanupStream() {
    _sub?.cancel();
    _sub = null;
    _client?.close();
    _client = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupStream();
  }
}
