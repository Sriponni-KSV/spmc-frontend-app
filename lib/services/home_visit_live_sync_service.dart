import 'dart:async';
import '../config/api_config.dart';
import 'bed_sse_client_stub.dart'
    if (dart.library.html) 'bed_sse_client_web.dart';

/// Reuses the existing SSE client wrapper (bed_sse_client_*) to subscribe to
/// real-time Home Visit updates for Nurse, Doctor, Admin, and Supervisor views.
class HomeVisitLiveSyncService {
  BedSseConnection? _sseConnection;
  Timer? _fallbackTimer;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  void start({
    int? visitId,
    required void Function() onUpdate,
    void Function(bool connected)? onConnectionChanged,
  }) {
    stop();
    final base = '${ApiEndpoints.baseUrl}/home-visits/stream';
    final url = visitId != null ? '$base?visitId=$visitId' : base;

    _sseConnection = BedSseConnection(
      streamUrl: url,
      eventName: 'home_visit_update',
      onBedEvent: onUpdate,
      onConnectionChanged: (connected) {
        _isConnected = connected;
        onConnectionChanged?.call(connected);
      },
    )..start();

    // Lightweight fallback poll in case SSE drops on mobile networks
    _fallbackTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!_isConnected) {
        onUpdate();
      }
    });
  }

  void stop() {
    _sseConnection?.dispose();
    _sseConnection = null;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _isConnected = false;
  }
}
