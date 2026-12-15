import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import 'api_service.dart';
import 'bed_sse_client_stub.dart'
    if (dart.library.html) 'bed_sse_client_web.dart';

/// Singleton service that keeps IPD & ICU bed availability synchronized in real time
/// across all active user sessions using Server-Sent Events (SSE) + lightweight fallback polling.
class BedSyncService {
  BedSyncService._();
  static final BedSyncService instance = BedSyncService._();

  final ValueNotifier<List<Map<String, dynamic>>> bedsNotifier =
      ValueNotifier<List<Map<String, dynamic>>>(const []);

  List<Map<String, dynamic>> get beds => bedsNotifier.value;

  int _refCount = 0;
  int _lastKnownVersion = -1;
  bool _sseConnected = false;
  bool _refreshInFlight = false;
  BedSseConnection? _sseConnection;
  Timer? _fallbackTimer;

  String get _baseUrl => ApiEndpoints.baseUrl;

  /// Call in initState() of screens that display or allocate beds.
  void acquire() {
    _refCount++;
    if (_refCount == 1) {
      _startSync();
    }
  }

  /// Call in dispose() of screens that called acquire().
  void release() {
    if (_refCount > 0) {
      _refCount--;
    }
    if (_refCount == 0) {
      _stopSync();
    }
  }

  void _startSync() {
    _sseConnection?.dispose();
    _sseConnection = BedSseConnection(
      streamUrl: '$_baseUrl/ipd/beds/stream',
      onBedEvent: () {
        refreshNow();
      },
      onConnectionChanged: (connected) {
        _sseConnected = connected;
      },
    )..start();

    _fallbackTimer?.cancel();
    _fallbackTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _checkVersionAndSync();
    });
  }

  void _stopSync() {
    _sseConnection?.dispose();
    _sseConnection = null;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _sseConnected = false;
  }

  void updateBeds(List<Map<String, dynamic>> freshBeds, {int? version}) {
    if (version != null && version > _lastKnownVersion) {
      _lastKnownVersion = version;
    }
    bedsNotifier.value = List<Map<String, dynamic>>.unmodifiable(
      freshBeds.map((e) => Map<String, dynamic>.from(e)),
    );
  }

  Future<void> _checkVersionAndSync() async {
    if (_refCount <= 0 || _refreshInFlight) return;
    // When SSE is healthy, check version less aggressively; still acts as safety net
    if (_sseConnected && _lastKnownVersion > 0) {
      // Lightweight version ping ensures no missed events even after brief network blips
    }
    try {
      final response = await ApiService.get('$_baseUrl/ipd/beds/version');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map && body['success'] == true) {
          final int serverVersion = (body['version'] as num?)?.toInt() ?? 0;
          if (_lastKnownVersion < 0 || serverVersion != _lastKnownVersion) {
            await refreshNow();
          }
        }
      }
    } catch (_) {}
  }

  /// Fetches the latest beds list from backend and updates [bedsNotifier].
  Future<List<Map<String, dynamic>>> refreshNow() async {
    if (_refreshInFlight) return bedsNotifier.value;
    _refreshInFlight = true;
    try {
      final response = await ApiService.get('$_baseUrl/ipd/beds');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body is Map && body['success'] == true) {
        final List raw = body['data'] ?? [];
        final parsed = raw.map((e) => Map<String, dynamic>.from(e)).toList();
        final int? ver = (body['version'] as num?)?.toInt();
        updateBeds(parsed, version: ver);
        return bedsNotifier.value;
      }
    } catch (_) {
    } finally {
      _refreshInFlight = false;
    }
    return bedsNotifier.value;
  }
}
