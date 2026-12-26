// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

/// Web (Chrome/Browser) Server-Sent Events listener using native EventSource
/// for immediate cross-session bed availability updates.
class BedSseConnection {
  /// Ensures at most one active EventSource per stream path within the current
  /// Dart isolate (paired with window.EventSource deduplication in web/index.html
  /// for hot restarts).
  static final Map<String, html.EventSource> _activeByPath = {};

  final String streamUrl;
  final String eventName;
  final void Function() onBedEvent;
  final void Function(bool connected) onConnectionChanged;

  html.EventSource? _eventSource;
  StreamSubscription<html.Event>? _updateSub;
  StreamSubscription<html.Event>? _openSub;
  StreamSubscription<html.Event>? _errSub;
  Timer? _reconnectTimer;
  bool _disposed = false;

  String get _pathKey => streamUrl.split('?').first;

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

  void _connect() {
    if (_disposed) return;
    _cleanupSource();
    try {
      final previous = _activeByPath.remove(_pathKey);
      previous?.close();

      final source = html.EventSource(streamUrl);
      _eventSource = source;
      _activeByPath[_pathKey] = source;

      _openSub = source.onOpen.listen((_) {
        if (!_disposed) onConnectionChanged(true);
      });

      _updateSub = source.on[eventName].listen((_) {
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
    if (_activeByPath[_pathKey] == _eventSource) {
      _activeByPath.remove(_pathKey);
    }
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
