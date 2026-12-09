// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

/// Web (Chrome/Browser) Server-Sent Events listener using native EventSource
/// for immediate cross-session bed availability updates.
class BedSseConnection {
  final String streamUrl;
  final void Function() onBedEvent;
  final void Function(bool connected) onConnectionChanged;

  html.EventSource? _eventSource;
  StreamSubscription<html.Event>? _updateSub;
  StreamSubscription<html.Event>? _openSub;
  StreamSubscription<html.Event>? _errSub;
  Timer? _reconnectTimer;
  bool _disposed = false;

  BedSseConnection({
    required this.streamUrl,
    required this.onBedEvent,
    required this.onConnectionChanged,
  });

  void start() {
    if (_disposed) return;
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    _cleanupSource();
    try {
      final source = html.EventSource(streamUrl);
      _eventSource = source;

      _openSub = source.onOpen.listen((_) {
        if (!_disposed) onConnectionChanged(true);
      });

      _updateSub = source.on['beds_updated'].listen((_) {
        if (!_disposed) onBedEvent();
      });

      _errSub = source.onError.listen((_) {
        if (_disposed) return;
        onConnectionChanged(false);
        if (source.readyState == html.EventSource.CLOSED) {
          _scheduleReconnect();
        }
      });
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

  void _cleanupSource() {
    _updateSub?.cancel();
    _updateSub = null;
    _openSub?.cancel();
    _openSub = null;
    _errSub?.cancel();
    _errSub = null;
    _eventSource?.close();
    _eventSource = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupSource();
  }
}
