import '../config/api_config.dart';
import 'api_service.dart';

/// Service wrapping the additive Voice-First Home Care endpoints on spmc-backend.
class HomeVisitWorkspaceService {
  String get _base => '${ApiEndpoints.baseUrl}/home-visits';

  Future<Map<String, dynamic>> fetchWorkspace(int visitId) async {
    final res = await ApiService.get('$_base/$visitId/workspace');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to load home visit workspace');
  }

  Future<List<Map<String, dynamic>>> fetchShifts() async {
    final res = await ApiService.get('$_base/shifts');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return List<Map<String, dynamic>>.from(body['data'] ?? []);
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchAvailableNurses() async {
    final res = await ApiService.get('$_base/nurses');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return List<Map<String, dynamic>>.from(body['data'] ?? []);
    }
    return [];
  }

  Future<Map<String, dynamic>> parseAndSaveVoiceDraft(
    int visitId, {
    required String transcript,
    required String language,
    required bool consentConfirmed,
    String? activityAt,
    String? clientEventId,
  }) async {
    final res = await ApiService.post('$_base/$visitId/voice-parse', {
      'transcript': transcript,
      'language': language,
      'consent_confirmed': consentConfirmed,
      if (activityAt != null) 'activity_at': activityAt,
      if (clientEventId != null) 'client_event_id': clientEventId,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body);
    }
    throw Exception(body['message'] ?? 'Failed to analyze voice recording');
  }

  Future<Map<String, dynamic>> confirmVoiceDraft(
    int visitId, {
    int? draftId,
    required Map<String, dynamic> verifiedData,
    String? activityAt,
  }) async {
    final res = await ApiService.post('$_base/$visitId/voice-confirm', {
      if (draftId != null) 'draft_id': draftId,
      'verified_data': verifiedData,
      if (activityAt != null) 'activity_at': activityAt,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to confirm voice entries');
  }

  Future<Map<String, dynamic>> logMedicationSlot(
    int visitId, {
    required int medicineId,
    required String medicineName,
    String? dosage,
    required String slotLabel,
    required String status,
    String? reason,
    String? administeredDate,
    String? activityAt,
    String source = 'manual',
    String? clientEventId,
  }) async {
    final res = await ApiService.post('$_base/$visitId/medication-schedule/log', {
      'medicine_id': medicineId,
      'medicine_name': medicineName,
      'dosage': dosage ?? '',
      'slot_label': slotLabel,
      'status': status,
      if (reason != null) 'reason': reason,
      if (administeredDate != null) 'administered_date': administeredDate,
      if (activityAt != null) 'activity_at': activityAt,
      'source': source,
      if (clientEventId != null) 'client_event_id': clientEventId,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body);
    }
    throw Exception(body['message'] ?? 'Failed to update medication slot');
  }

  Future<Map<String, dynamic>> recordEnhancedVitals(
    int visitId,
    Map<String, dynamic> payload,
  ) async {
    final res = await ApiService.post('$_base/$visitId/vitals-enhanced', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body);
    }
    throw Exception(body['message'] ?? 'Failed to record vitals');
  }

  Future<Map<String, dynamic>> recordQuickKitsAndConsumables(
    int visitId, {
    required List<Map<String, dynamic>> kits,
    required List<Map<String, dynamic>> consumables,
    String? activityAt,
    String source = 'manual',
    String? clientEventId,
  }) async {
    final res = await ApiService.post('$_base/$visitId/quick-consumables-kits', {
      'kits': kits,
      'consumables': consumables,
      if (activityAt != null) 'activity_at': activityAt,
      'source': source,
      if (clientEventId != null) 'client_event_id': clientEventId,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to save kits and consumables');
  }

  Future<Map<String, dynamic>> recordObservations(
    int visitId,
    Map<String, dynamic> payload,
  ) async {
    final res = await ApiService.post('$_base/$visitId/observations', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to save observations');
  }

  Future<Map<String, dynamic>> startVisit(int visitId, {String? nurseName}) async {
    final res = await ApiService.post('$_base/$visitId/start', {
      if (nurseName != null) 'nurse_name': nurseName,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to start visit');
  }

  Future<Map<String, dynamic>> endVisit(
    int visitId, {
    String? completionNotes,
    String? followUpNotes,
    String? activityAt,
  }) async {
    final res = await ApiService.post('$_base/$visitId/end-visit', {
      if (completionNotes != null) 'completion_notes': completionNotes,
      if (followUpNotes != null) 'follow_up_notes': followUpNotes,
      if (activityAt != null) 'activity_at': activityAt,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to end visit');
  }

  Future<Map<String, dynamic>> createHandover(
    int visitId,
    Map<String, dynamic> payload,
  ) async {
    final res = await ApiService.post('$_base/$visitId/handover', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to submit shift handover');
  }

  Future<Map<String, dynamic>> acceptHandover(int visitId, int handoverId) async {
    final res = await ApiService.put('$_base/$visitId/handovers/$handoverId/accept', {});
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to accept handover');
  }
}
