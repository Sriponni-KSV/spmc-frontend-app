import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_visit_workspace_service.dart';

enum SyncState { saved, draft, pendingSync, syncFailed }

/// Local draft auto-save + idempotent offline synchronization queue for Home Care.
/// Uses SharedPreferences and client_event_id deduplication so unfinished visits
/// survive connectivity loss or shift changes without losing or duplicating records.
class HomeVisitSyncQueueService extends ChangeNotifier {
  HomeVisitSyncQueueService._();
  static final HomeVisitSyncQueueService instance = HomeVisitSyncQueueService._();

  static const String _queueKey = 'spmc_hv_sync_queue_v1';
  static const String _draftPrefix = 'spmc_hv_draft_v1_';

  final HomeVisitWorkspaceService _api = HomeVisitWorkspaceService();

  SyncState _state = SyncState.saved;
  int _pendingCount = 0;
  String? _lastError;
  bool _isSyncing = false;

  SyncState get state => _state;
  int get pendingCount => _pendingCount;
  String? get lastError => _lastError;
  bool get isSyncing => _isSyncing;

  String generateEventId(int visitId, String type) {
    return 'hv_${visitId}_${type}_${DateTime.now().microsecondsSinceEpoch}';
  }

  Future<void> init() async {
    final queue = await _readQueue();
    _pendingCount = queue.length;
    if (_pendingCount > 0) {
      _state = SyncState.pendingSync;
    }
    notifyListeners();
  }

  Future<void> saveDraft(int visitId, Map<String, dynamic> draft) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_draftPrefix$visitId', jsonEncode({
        ...draft,
        'saved_at': DateTime.now().toIso8601String(),
      }));
      if (_pendingCount == 0) {
        _state = SyncState.draft;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> loadDraft(int visitId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_draftPrefix$visitId');
      if (raw == null || raw.isEmpty) return null;
      return Map<String, dynamic>.from(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> clearDraft(int visitId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_draftPrefix$visitId');
      if (_pendingCount == 0) {
        _state = SyncState.saved;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> enqueueAction({
    required int visitId,
    required String actionType, // vitals, med_slot, kits_cons, observations, voice_parse
    required Map<String, dynamic> payload,
  }) async {
    final queue = await _readQueue();
    final eventId = (payload['client_event_id'] ?? generateEventId(visitId, actionType)).toString();
    payload['client_event_id'] = eventId;

    // Prevent exact duplicate event enqueue
    if (!queue.any((q) => q['event_id'] == eventId)) {
      queue.add({
        'event_id': eventId,
        'visit_id': visitId,
        'action_type': actionType,
        'payload': payload,
        'queued_at': DateTime.now().toIso8601String(),
      });
      await _writeQueue(queue);
    }
    _pendingCount = queue.length;
    _state = SyncState.pendingSync;
    _lastError = null;
    notifyListeners();
  }

  Future<int> flushQueue({VoidCallback? onSynced}) async {
    if (_isSyncing) return 0;
    final queue = await _readQueue();
    if (queue.isEmpty) {
      _pendingCount = 0;
      _state = SyncState.saved;
      notifyListeners();
      return 0;
    }

    _isSyncing = true;
    notifyListeners();

    final remaining = <Map<String, dynamic>>[];
    int syncedCount = 0;
    String? error;

    for (final item in queue) {
      try {
        final visitId = item['visit_id'] as int;
        final type = item['action_type'] as String;
        final payload = Map<String, dynamic>.from(item['payload'] as Map);

        switch (type) {
          case 'vitals':
            await _api.recordEnhancedVitals(visitId, payload);
            break;
          case 'med_slot':
            await _api.logMedicationSlot(
              visitId,
              medicineId: payload['medicine_id'],
              medicineName: payload['medicine_name'] ?? '',
              dosage: payload['dosage'],
              slotLabel: payload['slot_label'],
              status: payload['status'],
              reason: payload['reason'],
              administeredDate: payload['administered_date'],
              activityAt: payload['activity_at'],
              source: payload['source'] ?? 'manual',
              clientEventId: payload['client_event_id'],
            );
            break;
          case 'kits_cons':
            await _api.recordQuickKitsAndConsumables(
              visitId,
              kits: List<Map<String, dynamic>>.from(payload['kits'] ?? []),
              consumables: List<Map<String, dynamic>>.from(payload['consumables'] ?? []),
              activityAt: payload['activity_at'],
              source: payload['source'] ?? 'manual',
              clientEventId: payload['client_event_id'],
            );
            break;
          case 'observations':
            await _api.recordObservations(visitId, payload);
            break;
        }
        syncedCount++;
      } catch (e) {
        error = e.toString().replaceFirst('Exception: ', '');
        remaining.add(item);
      }
    }

    await _writeQueue(remaining);
    _pendingCount = remaining.length;
    _lastError = error;
    _state = remaining.isEmpty
        ? SyncState.saved
        : (error != null ? SyncState.syncFailed : SyncState.pendingSync);
    _isSyncing = false;
    notifyListeners();

    if (syncedCount > 0) {
      onSynced?.call();
    }
    return syncedCount;
  }

  void markSaved() {
    if (_pendingCount == 0) {
      _state = SyncState.saved;
      _lastError = null;
      notifyListeners();
    }
  }

  void markFailed(String message) {
    _state = SyncState.syncFailed;
    _lastError = message;
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> _readQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_queueKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeQueue(List<Map<String, dynamic>> queue) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_queueKey, jsonEncode(queue));
    } catch (_) {}
  }
}
